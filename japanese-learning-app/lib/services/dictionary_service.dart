import 'package:jm_dict/jm_dict.dart';
import 'package:kana_kit/kana_kit.dart';
import 'tokenizer_service.dart';

class DictionaryEntry {
  final String word;
  final String reading;
  final String romaji;
  final List<String> meanings;

  DictionaryEntry({
    required this.word,
    required this.reading,
    required this.romaji,
    required this.meanings,
  });
}

class DictionaryService {
  static final DictionaryService _instance = DictionaryService._internal();
  factory DictionaryService() => _instance;
  DictionaryService._internal();

  final _kanaKit = KanaKit();
  bool _isLoaded = false;

  static const Map<String, List<String>> _particleGlossary = {
    // Single-character particles
    'の': [
      "genitive/possessive (of; 's)",
      'links nouns/phrases',
      'nominalizer (turns clause into a noun)',
      'explanatory/softening (esp. in speech)',
    ],
    'に': [
      'to; at; in (time/place)',
      'for (recipient/purpose)',
      'by; with (agent/means)',
    ],
    'は': [
      'topic marker (as for ...)',
      'contrast marker',
    ],
    'が': [
      'subject marker',
      'but; however (in clauses)',
    ],
    'を': [
      'direct object marker',
      'through (a place)',
    ],
    'で': [
      'at; in (location of action)',
      'by; with (means)',
      'because of (cause)',
    ],
    'と': [
      'and (listing)',
      'with (together)',
      'quoting particle',
      'if/when (conditional)',
    ],
    'へ': [
      'to; toward (direction)',
    ],
    'も': [
      'also; too',
      'even (emphasis)',
    ],
    'か': [
      'question marker',
      'or (alternative)',
    ],
    'や': [
      'and (non-exhaustive list)',
      'such as',
    ],
    'ね': [
      'seeking confirmation (right?)',
      'softening/emphasis',
    ],
    'よ': [
      'assertion/emphasis',
      'informing the listener',
    ],
    'な': [
      "prohibition (don't ...)",
      'sentence-ending emphasis (casual)',
    ],
    // Multi-character (<=3) compound particles / common function words often tagged as 助詞
    'から': [
      'from (starting point)',
      'because; since (reason)',
    ],
    'まで': [
      'until; up to (limit)',
      'as far as; even',
    ],
    'より': [
      'than (comparison)',
      'from (starting point; formal)',
    ],
    'ので': [
      'because; since (reason)',
    ],
    'のに': [
      'despite; although',
      'even though',
    ],
    'には': [
      'to/at/in + topic (as for; regarding)',
    ],
    'では': [
      'at/in + topic (as for; in/at ...)',
      'then; if so ("well then")',
    ],
    'でも': [
      'even; also',
      'or something; for example (context dependent)',
    ],
    'だけ': [
      'only; just',
      'as much as',
    ],
    'しか': [
      'only (used with negatives)',
    ],
    'など': [
      'etc.; and so on',
      'for example; such as',
    ],
    'とは': [
      'as for; speaking of',
      '"meaning" (Xとは ...)',
    ],
  };

  static const Map<String, String> _particleRomajiOverrides = {
    // Particle pronunciation overrides
    'は': 'wa',
    'へ': 'e',
    'を': 'o',
  };

  Future<void> loadDictionary() async {
    if (_isLoaded) return;
    try {
      // init JMDict from bundled asset (adjust path if needed)
      
      await JMDict().initFromAsset(assetPath: 'assets/dictionaries/JMdict.gz');
      if (JMDict().isNotEmpty) {
        _isLoaded = true;
        print('✅ JMDict initialized with entries available');
        return;
      }
      throw Exception('JMDict initialized but empty');
    } catch (e) {
      print('❌ Failed to init JMDict from asset: $e');
      // leave _isLoaded false so caller can fallback if desired
    }
  }

  /// Improved lookup that uses Token context (reading, base form, optional MT sentence)
  DictionaryEntry? lookupToken(Token token, {String? mtSentenceEn}) {
    final particleEntry = _lookupParticleGlossary(token);
    if (particleEntry != null) return particleEntry;

    if (!_isLoaded) return null;

    // IMPORTANT: Prefer the surface form first. In practice, some tokens/chunks can
    // carry an unexpected lemma/baseForm; surface-first prevents obvious mismatches
    // like selecting "日本" but searching "における".
    final surface = token.text;
    final base = token.baseForm;
    DictionaryEntry? direct;
    if (surface.isNotEmpty) {
      direct = _lookupTokenOnce(token, keyword: surface, mtSentenceEn: mtSentenceEn);
      if (direct != null) return direct;
    }
    if (base != null && base.isNotEmpty && base != surface) {
      direct = _lookupTokenOnce(token, keyword: base, mtSentenceEn: mtSentenceEn);
      if (direct != null) return direct;
    }

    // Compound particle support (<=3 chars). JMdict often has entries for single particles
    // but not for combinations like "には"/"では".
    if (_isParticleToken(token)) {
      return _lookupCompoundParticleFallback(token, mtSentenceEn: mtSentenceEn);
    }

    return null;
  }

  DictionaryEntry? _lookupParticleGlossary(Token token) {
    if (token.pos != '助詞') return null;
    if (token.text.isEmpty || token.text.length > 3) return null;

    final keyHira = _safeToHiragana(token.text);
    final meanings = _particleGlossary[keyHira];
    if (meanings == null) return null;

    final romaji = _particleRomaji(keyHira);
    return DictionaryEntry(
      word: token.text,
      reading: keyHira,
      romaji: romaji,
      meanings: meanings,
    );
  }

  String _particleRomaji(String hira) {
    // Convert per-character so we can override particle readings like は/へ/を.
    final sb = StringBuffer();
    for (int i = 0; i < hira.length; i++) {
      final ch = hira[i];
      final override = _particleRomajiOverrides[ch];
      if (override != null) {
        sb.write(override);
        continue;
      }
      sb.write(_safeRomaji(ch));
    }
    return sb.toString();
  }

  DictionaryEntry? _lookupTokenOnce(
    Token token, {
    required String keyword,
    String? mtSentenceEn,
  }) {
    final searchTerm = keyword;

    try {
      // jm_dict search is substring/contains based. For short strings (especially particles
      // like "の"), the exact entry may not be included in the first limited page.
      final isParticle = token.pos == '助詞' && searchTerm.isNotEmpty && searchTerm.length <= 3;

      List<JMDictEntry> pool;
      if (isParticle || searchTerm.length == 1) {
        final exact = _searchExactMatchesPaged(searchTerm, token);
        if (exact.isEmpty) return null;
        pool = exact;
      } else {
        final results = JMDict().search(keyword: searchTerm, limit: 50);
        if (results == null || results.isEmpty) return null;

        // Filter down to entries that exactly match the requested surface/keyword.
        // This prevents broad matches from returning unrelated entries (e.g., の -> あの).
        final filtered = _filterExactMatches(results, keyword: searchTerm, token: token);
        pool = filtered.isNotEmpty ? filtered : results;
      }

      final best = _pickBestSense(token, pool, mtSentenceEn) ?? (pool.isNotEmpty ? (pool.first, null) : null);
      if (best == null) return null;

      return _mapResultToEntry(best.$1, searchTerm, selectedSense: best.$2, token: token);
    } catch (e) {
      print('Error looking up token $searchTerm: $e');
      return null;
    }
  }

  List<JMDictEntry> _searchExactMatchesPaged(String keyword, Token token) {
    const int pageSize = 200;
    const int maxPages = 25; // scan up to ~5000 contains-matches

    for (int page = 0; page < maxPages; page++) {
      final offset = page * pageSize;
      final results = JMDict().search(keyword: keyword, limit: pageSize, offset: offset);
      if (results == null || results.isEmpty) return const [];

      final exact = _filterExactMatches(results, keyword: keyword, token: token);
      if (exact.isNotEmpty) return exact;

      if (results.length < pageSize) return const [];
    }

    return const [];
  }

  bool _isParticleToken(Token token) {
    final text = token.text;
    if (text.isEmpty || text.length > 3) return false;
    return token.pos == '助詞';
  }

  DictionaryEntry? _lookupCompoundParticleFallback(Token token, {String? mtSentenceEn}) {
    final surface = token.baseForm ?? token.text;
    if (surface.isEmpty || surface.length < 2 || surface.length > 3) return null;

    // Try all splits, keep the split that yields the most particle senses.
    DictionaryEntry? best;
    int bestPartsFound = -1;

    for (int split = 1; split < surface.length; split++) {
      final left = surface.substring(0, split);
      final right = surface.substring(split);
      final leftEntry = _lookupTokenOnce(
        Token(
          text: left,
          type: TokenType.japanese,
          start: token.start,
          end: token.start + left.length,
          baseForm: left,
          reading: left,
          pos: '助詞',
        ),
        keyword: left,
        mtSentenceEn: mtSentenceEn,
      );
      final rightEntry = _lookupTokenOnce(
        Token(
          text: right,
          type: TokenType.japanese,
          start: token.start + left.length,
          end: token.end,
          baseForm: right,
          reading: right,
          pos: '助詞',
        ),
        keyword: right,
        mtSentenceEn: mtSentenceEn,
      );

      final partsFound = (leftEntry != null ? 1 : 0) + (rightEntry != null ? 1 : 0);
      if (partsFound <= 0) continue;

      final meanings = <String>[];
      if (leftEntry != null) meanings.add('${left}: ${leftEntry.meanings.join("; ")}');
      if (rightEntry != null) meanings.add('${right}: ${rightEntry.meanings.join("; ")}');

      final reading = surface;
      final combined = DictionaryEntry(
        word: surface,
        reading: reading,
        romaji: _safeRomaji(reading),
        meanings: meanings,
      );

      if (partsFound > bestPartsFound) {
        bestPartsFound = partsFound;
        best = combined;
      }
    }

    return best;
  }

  List<JMDictEntry> _filterExactMatches(
    List<JMDictEntry> candidates, {
    required String keyword,
    required Token token,
  }) {
    final kwHira = _safeToHiragana(keyword);
    final tokenReadingHira = (token.reading != null && token.reading!.isNotEmpty)
        ? _safeToHiragana(token.reading!)
        : null;

    bool matchesEntry(JMDictEntry e) {
      // Exact kanji match
      final kanjiEls = e.kanjiElements;
      if (kanjiEls != null && kanjiEls.any((k) => k.element == keyword)) return true;

      // Exact reading match (normalize to hiragana)
      for (final r in e.readingElements) {
        final rHira = _safeToHiragana(r.element);
        if (rHira == kwHira) return true;
        if (tokenReadingHira != null && rHira == tokenReadingHira) return true;
      }

      return false;
    }

    return candidates.where(matchesEntry).toList();
  }

  String _safeToHiragana(String s) {
    try {
      return _kanaKit.toHiragana(s);
    } catch (_) {
      return s;
    }
  }

  // Refactored mapping logic to keep code clean
  DictionaryEntry _mapResultToEntry(
    JMDictEntry entry,
    String originalWord, {
    SenseElement? selectedSense,
    Token? token,
  }) {
      final kanjiEls = entry.kanjiElements;
      final readingEls = entry.readingElements;

      // Filter readings to match the token's actual reading/surface
      final tokenReadingHira = (token?.reading != null && token!.reading!.isNotEmpty)
          ? _safeToHiragana(token.reading!)
          : null;
      final tokenSurfaceHira = token != null ? _safeToHiragana(token.text) : null;
      
      final matchingReadings = readingEls.where((r) {
        final rHira = _safeToHiragana(r.element);
        if (tokenReadingHira != null && rHira == tokenReadingHira) return true;
        if (tokenSurfaceHira != null && rHira == tokenSurfaceHira) return true;
        if (token != null && r.element == token.text) return true;
        return false;
      }).toList();

      final readingsToShow = matchingReadings.isNotEmpty ? matchingReadings : readingEls;

      final displayWord = (kanjiEls != null && kanjiEls.isNotEmpty)
          ? kanjiEls.map((e) => e.element).join(', ')
          : (readingsToShow.isNotEmpty ? readingsToShow.map((e) => e.element).join(', ') : originalWord);

      final reading = (readingsToShow.isNotEmpty) ? readingsToShow.map((e) => e.element).join(', ') : displayWord;

      final meanings = <String>[];
      final senseEls = selectedSense != null ? [selectedSense] : entry.senseElements;
      for (final s in senseEls) {
        final glosses = s.glossaries;
        if (glosses.isEmpty) continue;

        final engGlosses = <String>[];
        for (final g in glosses) {
          String? lang;
          try {
            lang = g.language.name;
          } catch (_) {}

          final isEnglish = (lang == null) ? true : lang.toLowerCase() == 'eng';
          if (!isEnglish) continue;

          String? text;
          try {
            text = g.text;
          } catch (_) {
            try {
              text = g.toString();
            } catch (_) {
              text = null;
            }
          }
          if (text != null) engGlosses.add(text);
        }
        if (engGlosses.isNotEmpty) meanings.add(engGlosses.join(', '));
      }

      return DictionaryEntry(
        word: displayWord,
        reading: reading,
        romaji: _safeRomaji(reading),
        meanings: meanings.isNotEmpty ? meanings : ['No definition found'],
      );
  }
  
  // Keep old lookup for backward compatibility or manual searches
  DictionaryEntry? lookup(String word, {String? reading, String? mtSentenceEn}) {
     return lookupToken(
       Token(
         text: word,
         type: TokenType.other,
         start: 0,
         end: 0,
         baseForm: word,
         reading: reading,
       ),
       mtSentenceEn: mtSentenceEn,
     );
  }

  String? lookupMeaning(String word) => lookup(word)?.meanings.join('; ');

  bool hasDefinition(String word) => lookup(word) != null;

  String toRomaji(String text) => _safeRomaji(text);

  String toHiragana(String text) {
    try {
      return _kanaKit.toHiragana(text);
    } catch (_) {
      return text;
    }
  }

  String _safeRomaji(String text) {
    try {
      return _kanaKit.toRomaji(text);
    } catch (_) {
      return text;
    }
  }

  /// Picks best (entry, sense) tuple based on reading, POS, MT gloss hit, and kanji/base match.
  (JMDictEntry, SenseElement?)? _pickBestSense(
    Token token,
    List<JMDictEntry> candidates,
    String? mtSentenceEn,
  ) {
    int bestScore = -9999;
    JMDictEntry? bestEntry;
    SenseElement? bestSense;
    final mtLower = mtSentenceEn?.toLowerCase();
    final tokenReading = token.reading != null && token.reading!.isNotEmpty
        ? _kanaKit.toHiragana(token.reading!)
        : null;
    final tokenPos = token.pos?.toLowerCase();
    final isParticle = token.pos == '助詞' && token.text.length <= 3;

    for (final entry in candidates) {
      final entryReadings = _entryReadings(entry);
      final entryKanjis = _entryKanjis(entry);

      final readingMatch = tokenReading != null && entryReadings.any((r) => r == tokenReading);
      final kanjiMatch = entryKanjis.contains(token.text);
      final baseMatch = token.baseForm != null && entryKanjis.contains(token.baseForm!);

      final baseScore = (readingMatch ? 3 : 0) + (kanjiMatch ? 2 : 0) + (baseMatch ? 1 : 0);

      final senses = entry.senseElements;
      if (senses == null || senses.isEmpty) {
        final score = baseScore;
        if (score > bestScore) {
          bestScore = score;
          bestEntry = entry;
          bestSense = null;
        }
        continue;
      }

      for (final sense in senses) {
        int score = baseScore;

        final glosses = _englishGlosses(sense);
        if (mtLower != null && glosses.any((g) => mtLower.contains(g.toLowerCase()))) {
          score += 3;
        }

        if (tokenPos != null) {
          final poss = _sensePosStrings(sense);
          if (poss.any((p) => p.contains(tokenPos))) score += 2;

          // Particle boost: JMdict POS uses abbreviations like "prt".
          if (isParticle && poss.any((p) => p.contains('prt') || p.contains('particle'))) {
            score += 10;
          }
        }

        // Additional particle heuristics: prefer entries without kanji spellings.
        if (isParticle) {
          final hasKanjiSpellings = entry.kanjiElements != null && entry.kanjiElements!.isNotEmpty;
          score += hasKanjiSpellings ? -2 : 2;
        }

        if (score > bestScore) {
          bestScore = score;
          bestEntry = entry;
          bestSense = sense;
        }
      }
    }

    if (bestEntry == null) return null;
    return (bestEntry!, bestSense);
  }

  List<String> _entryReadings(JMDictEntry entry) {
    final out = <String>[];
    for (final r in entry.readingElements) {
      try {
        out.add(_kanaKit.toHiragana(r.element));
      } catch (_) {}
    }
    return out;
  }

  List<String> _entryKanjis(JMDictEntry entry) {
    final out = <String>[];
    final kanjiEls = entry.kanjiElements;
    if (kanjiEls != null) {
      for (final k in kanjiEls) {
        try {
          out.add(k.element);
        } catch (_) {}
      }
    }
    if (out.isEmpty) {
      for (final r in entry.readingElements) {
        try { out.add(r.element); } catch (_) {}
      }
    }
    return out;
  }

  List<String> _englishGlosses(SenseElement sense) {
    final out = <String>[];
    final glosses = sense.glossaries;
    if (glosses == null) return out;
    for (final g in glosses) {
      try {
        final lang = g.language.name.toLowerCase();
        if (lang != 'eng') continue;
      } catch (_) {
        // treat unknown lang as acceptable
      }
      try {
        out.add(g.text);
      } catch (_) {
        try { out.add(g.toString()); } catch (_) {}
      }
    }
    return out;
  }

  List<String> _sensePosStrings(SenseElement sense) {
    final out = <String>[];
    try {
      final poss = sense.partOfSpeeches;
      if (poss != null) {
        for (final p in poss) {
          try { out.add(p.toString().toLowerCase()); } catch (_) {}
        }
      }
    } catch (_) {}
    return out;
  }
}