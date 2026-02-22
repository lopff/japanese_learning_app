import 'dart:math';

import '../models/japanese_chunk.dart';
import 'dictionary_service.dart';
import 'tokenizer_service.dart';

class PostProcessChunker {
  PostProcessChunker._({
    this.maxTokensPerChunk = 10,
    this.maxCharsPerChunk = 12,
    this.wChunk = 10,
    this.wLen = 0.6,
    this.lenCap = 10,
    this.wDictHit = 10.0,
    this.wDictMiss = 1.5,
    this.wBreakStrong = 8.0,
    this.wRule = 2.0,
  });

  static final PostProcessChunker _instance = PostProcessChunker._();
  factory PostProcessChunker() => _instance;

  // Tunables (initial recommended defaults)
  final int maxTokensPerChunk;
  final int maxCharsPerChunk;

  final double wChunk;
  final double wLen;
  final int lenCap;
  final double wDictHit;
  final double wDictMiss;
  final double wBreakStrong;
  final double wRule;

  final _dict = DictionaryService();

  final Map<String, bool> _dictHitCache = {};

  /// Chunks tokens into larger, more user-friendly units.
  ///
  /// Strict boundaries: never merge across particles (助詞), symbols (記号), spaces, punctuation, or non-Japanese tokens.
  List<JapaneseChunk> chunkTokens(
    List<Token> tokens, {
    String? mtSentenceEn,
  }) {
    if (tokens.isEmpty) return const [];

    final out = <JapaneseChunk>[];
    final segment = <Token>[];

    void flushSegment() {
      if (segment.isEmpty) return;
      out.addAll(_dpChunkSegment(segment, mtSentenceEn: mtSentenceEn));
      segment.clear();
    }

    int idx = 0;
    while (idx < tokens.length) {
      final t = tokens[idx];

      if (_isParticle(t)) {
        flushSegment();
        final (chunk, nextIdx) = _consumeParticleRun(tokens, idx);
        out.add(chunk);
        idx = nextIdx;
        continue;
      }

      if (_isHardBoundary(t)) {
        flushSegment();
        out.add(_singleTokenChunk(t));
        idx++;
        continue;
      }

      segment.add(t);
      idx++;
    }
    flushSegment();

    return out;
  }

  bool _isParticle(Token t) {
    return t.type == TokenType.japanese && t.pos == '助詞';
  }

  (JapaneseChunk, int) _consumeParticleRun(List<Token> tokens, int startIdx) {
    final runTokens = <Token>[];
    int idx = startIdx;
    int surfaceChars = 0;

    while (idx < tokens.length) {
      final t = tokens[idx];
      if (!_isParticle(t)) break;

      final nextLen = surfaceChars + t.text.length;
      if (runTokens.isNotEmpty && nextLen > 3) break;

      runTokens.add(t);
      surfaceChars = nextLen;
      idx++;
    }

    // Should never be empty because caller checks _isParticle
    final surface = runTokens.map((t) => t.text).join();
    final reading = _guessReadingHiragana(runTokens);

    return (
      JapaneseChunk(
        tokens: runTokens,
        surface: surface,
        start: runTokens.first.start,
        end: runTokens.last.end,
        lemma: surface,
        readingHiragana: reading,
        posHead: '助詞',
      ),
      idx,
    );
  }

  bool _isHardBoundary(Token t) {
    if (t.type != TokenType.japanese) return true;
    final pos = t.pos;
    if (pos == null) return false;
    return pos == '助詞' || pos == '記号';
  }

  JapaneseChunk _singleTokenChunk(Token t) {
    return JapaneseChunk(
      tokens: [t],
      surface: t.text,
      start: t.start,
      end: t.end,
      lemma: t.baseForm,
      readingHiragana: t.reading != null ? _dict.toHiragana(t.reading!) : null,
      posHead: t.pos,
    );
  }

  List<JapaneseChunk> _dpChunkSegment(
    List<Token> segment, {
    String? mtSentenceEn,
  }) {
    final n = segment.length;
    if (n == 0) return const [];

    final dp = List<double>.filled(n + 1, double.negativeInfinity);
    final nextIdx = List<int>.filled(n + 1, -1);

    dp[n] = 0;

    for (int i = n - 1; i >= 0; i--) {
      double best = double.negativeInfinity;
      int bestNext = i + 1;

      for (int j = i; j < n && (j - i + 1) <= maxTokensPerChunk; j++) {
        final surface = _concatSurface(segment, i, j);
        if (surface.isEmpty) break;
        if (surface.length > maxCharsPerChunk) break;

        final tokenCount = j - i + 1;
        if (tokenCount > 1 && !_isAllowedMerge(segment, i, j)) {
          // Only allow multi-token chunks when they match allowed merge patterns
          continue;
        }

        // Guard: mixed Kanji+Katakana chunks are only allowed if we have a dictionary hit.
        // This keeps chunks like "新サービス" only when the combined form exists in the dictionary.
        if (tokenCount > 1 && _isMixedKanjiKatakana(surface)) {
          final toks = segment.sublist(i, j + 1);
          final hit = _dictHitForChunk(toks, surface, mtSentenceEn: mtSentenceEn);
          if (!hit) continue;
        }

        final score = _scoreChunk(segment, i, j, mtSentenceEn: mtSentenceEn);
        final total = score + dp[j + 1];
        if (total > best) {
          best = total;
          bestNext = j + 1;
        }
      }

      dp[i] = best;
      nextIdx[i] = bestNext;
    }

    // Reconstruct
    final out = <JapaneseChunk>[];
    int i = 0;
    while (i < n) {
      int jNext = nextIdx[i];
      if (jNext <= i || jNext > n) {
        jNext = i + 1;
      }
      final j = jNext - 1;
      out.add(_buildChunk(segment, i, j));
      i = jNext;
    }

    return out;
  }

  bool _isMixedKanjiKatakana(String s) {
    bool hasKanji = false;
    bool hasKatakana = false;
    for (final r in s.runes) {
      if (!hasKanji && _isKanjiRune(r)) hasKanji = true;
      if (!hasKatakana && _isKatakanaLetterRune(r)) hasKatakana = true;
      if (hasKanji && hasKatakana) return true;
    }
    return false;
  }

  bool _isKanjiRune(int r) {
    return (r >= 0x4E00 && r <= 0x9FFF) ||
        (r >= 0x3400 && r <= 0x4DBF) ||
        (r >= 0xF900 && r <= 0xFAFF);
  }

  bool _isKatakanaLetterRune(int r) {
    // Fullwidth Katakana letters (exclude prolonged sound mark and middle dot)
    if ((r >= 0x30A1 && r <= 0x30FA) || (r >= 0x30FD && r <= 0x30FF)) return true;
    // Halfwidth Katakana
    if (r >= 0xFF66 && r <= 0xFF9D) return true;
    return false;
  }

  JapaneseChunk _buildChunk(List<Token> seg, int i, int j) {
    final chunkTokens = seg.sublist(i, j + 1);
    final surface = _concatSurface(seg, i, j);
    final start = chunkTokens.first.start;
    final end = chunkTokens.last.end;
    final lemma = _guessLemma(chunkTokens);
    final reading = _guessReadingHiragana(chunkTokens);
    final posHead = chunkTokens.first.pos;

    return JapaneseChunk(
      tokens: chunkTokens,
      surface: surface,
      start: start,
      end: end,
      lemma: lemma,
      readingHiragana: reading,
      posHead: posHead,
    );
  }

  String _concatSurface(List<Token> seg, int i, int j) {
    final sb = StringBuffer();
    for (int k = i; k <= j; k++) {
      sb.write(seg[k].text);
    }
    return sb.toString();
  }

  bool _isAllowedMerge(List<Token> seg, int i, int j) {
    final toks = seg.sublist(i, j + 1);

    // Guard: no particles/symbols inside (should not happen in segment)
    for (final t in toks) {
      if (t.pos == '助詞' || t.pos == '記号') return false;
      if (t.type != TokenType.japanese) return false;
    }

    // Noun compounds (名詞 + 名詞...), optionally starting with 接頭詞
    if (_isNounCompound(toks)) return true;

    // Verb + auxiliary chain (動詞 + 助動詞...)
    if (_isVerbAuxChain(toks)) return true;

    // Noun + する (+ aux)
    if (_isSuruVerb(toks)) return true;

    // Adjective + auxiliary chain
    if (_isAdjAuxChain(toks)) return true;

    return false;
  }

  bool _isNounCompound(List<Token> toks) {
    if (toks.length < 2) return false;
    for (int idx = 0; idx < toks.length; idx++) {
      final pos = toks[idx].pos;
      if (idx == 0 && pos == '接頭詞') continue;
      if (pos != '名詞') return false;
    }
    return true;
  }

  bool _isVerbAuxChain(List<Token> toks) {
    if (toks.length < 2) return false;
    if (toks.first.pos != '動詞') return false;
    for (int idx = 1; idx < toks.length; idx++) {
      if (toks[idx].pos != '助動詞') return false;
    }
    return true;
  }

  bool _isAdjAuxChain(List<Token> toks) {
    if (toks.length < 2) return false;
    if (toks.first.pos != '形容詞') return false;
    for (int idx = 1; idx < toks.length; idx++) {
      if (toks[idx].pos != '助動詞') return false;
    }
    return true;
  }

  bool _isSuruVerb(List<Token> toks) {
    if (toks.length < 2) return false;
    if (toks.first.pos != '名詞') return false;
    final second = toks[1];
    if (second.pos != '動詞') return false;
    if (second.baseForm != 'する') return false;
    // remaining can be auxiliaries
    for (int idx = 2; idx < toks.length; idx++) {
      if (toks[idx].pos != '助動詞') return false;
    }
    return true;
  }

  String? _guessLemma(List<Token> toks) {
    if (toks.isEmpty) return null;
    // noun+する lemma: nounSurface + する
    if (_isSuruVerb(toks)) {
      return '${toks.first.text}する';
    }
    final head = toks.first;
    if (head.pos == '動詞' || head.pos == '形容詞') {
      return head.baseForm ?? head.text;
    }
    // noun compounds: lemma as surface
    if (_isNounCompound(toks)) {
      return toks.map((t) => t.text).join();
    }
    return head.baseForm ?? head.text;
  }

  String? _guessReadingHiragana(List<Token> toks) {
    // Only return reading if all tokens have reading
    if (toks.isEmpty) return null;
    for (final t in toks) {
      if (t.reading == null || t.reading!.isEmpty) return null;
    }
    final sb = StringBuffer();
    for (final t in toks) {
      sb.write(_dict.toHiragana(t.reading!));
    }
    return sb.toString();
  }

  double _scoreChunk(
    List<Token> seg,
    int i,
    int j, {
    String? mtSentenceEn,
  }) {
    final toks = seg.sublist(i, j + 1);
    final surface = _concatSurface(seg, i, j);
    final chars = surface.length;

    double score = 0;

    // Penalize chunk count (encourage fewer chunks)
    score -= wChunk;

    // Length reward (capped)
    score += wLen * min(chars, lenCap);

    // Dictionary hit for chunk
    final chunkHit = _dictHitForChunk(toks, surface, mtSentenceEn: mtSentenceEn);
    score += chunkHit ? wDictHit : -wDictMiss;

    // Bonus for being a known merge pattern (nudges DP)
    if (toks.length > 1) score += wRule;

    // Strong single-token protection: if chunk misses but any token alone hits, penalize
    if (!chunkHit && toks.length > 1) {
      bool anyStrong = false;
      for (final t in toks) {
        if (_dictHitForToken(t)) {
          anyStrong = true;
          break;
        }
      }
      if (anyStrong) score -= wBreakStrong;
    }

    // Small extra reward if verb/adj/aux chain (helps reduce splitting)
    if (_isVerbAuxChain(toks) || _isAdjAuxChain(toks) || _isSuruVerb(toks)) {
      score += 1.0;
    }

    return score;
  }

  bool _dictHitForToken(Token t) {
    final key = 'T|${t.text}|${t.baseForm ?? ''}|${t.reading ?? ''}';
    final cached = _dictHitCache[key];
    if (cached != null) return cached;

    final entry = _dict.lookupToken(t);
    final hit = entry != null;
    _dictHitCache[key] = hit;
    return hit;
  }

  bool _dictHitForChunk(
    List<Token> toks,
    String surface, {
    String? mtSentenceEn,
  }) {
    final lemma = _guessLemma(toks) ?? surface;
    final reading = _guessReadingHiragana(toks);
    final key = 'C|$surface|$lemma|${reading ?? ''}|${mtSentenceEn ?? ''}';
    final cached = _dictHitCache[key];
    if (cached != null) return cached;

    final synth = Token(
      text: surface,
      type: TokenType.japanese,
      start: toks.first.start,
      end: toks.last.end,
      baseForm: lemma,
      reading: reading,
      pos: toks.first.pos,
    );

    final entry = _dict.lookupToken(synth, mtSentenceEn: mtSentenceEn);
    final hit = entry != null;
    _dictHitCache[key] = hit;
    return hit;
  }
}
