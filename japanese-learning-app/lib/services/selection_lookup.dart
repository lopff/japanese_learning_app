import 'package:flutter/material.dart';
import 'dictionary_service.dart';
import '../models/japanese_chunk.dart';
import '../services/tokenizer_service.dart';

class SelectionLookup {
  final DictionaryService _dict = DictionaryService();
  final TokenizerService _tokenizer = TokenizerService();

  Future<List<DictionaryEntry?>> lookupTokens(
    List<Token> tokens, {
    String? mtSentenceEn,
  }) async {
    final results = <DictionaryEntry?>[];
    for (final t in tokens) {
      if (t.type == TokenType.japanese) {
        // prefer baseForm (lemma) then surface
        final lookupKey = (t.baseForm != null && t.baseForm!.isNotEmpty) ? t.baseForm! : t.text;
        results.add(
          _dict.lookupToken(t, mtSentenceEn: mtSentenceEn) ??
          _dict.lookup(lookupKey, mtSentenceEn: mtSentenceEn) ??
          _dict.lookup(t.text, mtSentenceEn: mtSentenceEn),
        );
      } else {
        results.add(null);
      }
    }
    return results;
  }

  Future<void> showSelectionDialog(
    BuildContext ctx,
    List<Token> tokens, {
    String? mtSentenceEn,
  }) async {
    final entries = await lookupTokens(tokens, mtSentenceEn: mtSentenceEn);
    await showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        title: Text('Selection: ${tokens.map((t) => t.text).join()}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(tokens.length, (i) {
              final t = tokens[i];
              final e = entries[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  if (t.baseForm != null) Text('Base: ${t.baseForm}'),
                  if (t.reading != null) Text('Reading: ${t.reading}'),
                  if (e != null) ...[
                    Text('Romaji: ${e.romaji}'),
                    Text('Meaning: ${e.meanings.join("; ")}'),
                  ] else
                    const Text('No dictionary entry'),
                ]),
              );
            }),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  Future<List<DictionaryEntry?>> lookupChunks(
    List<JapaneseChunk> chunks, {
    String? mtSentenceEn,
  }) async {
    final results = <DictionaryEntry?>[];
    for (final c in chunks) {
      if (c.isJapanese) {
        final lemma = (c.lemma != null && c.lemma!.isNotEmpty) ? c.lemma! : c.surface;
        final synth = Token(
          text: c.surface,
          type: TokenType.japanese,
          start: c.start,
          end: c.end,
          baseForm: lemma,
          reading: c.readingHiragana,
          pos: c.posHead,
        );
        results.add(_dict.lookupToken(synth, mtSentenceEn: mtSentenceEn));
      } else {
        results.add(null);
      }
    }
    return results;
  }

  Future<void> showChunkSelectionDialog(
    BuildContext ctx,
    List<JapaneseChunk> chunks, {
    String? mtSentenceEn,
  }) async {
    final entries = await lookupChunks(chunks, mtSentenceEn: mtSentenceEn);
    await showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        title: Text('Selection: ${chunks.map((c) => c.surface).join()}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(chunks.length, (i) {
              final c = chunks[i];
              final e = entries[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.surface, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  if (c.lemma != null) Text('Lemma: ${c.lemma}'),
                  if (c.readingHiragana != null) Text('Reading: ${c.readingHiragana}'),
                  if (e != null) ...[
                    Text('Romaji: ${e.romaji}'),
                    Text('Meaning: ${e.meanings.join("; ")}'),
                  ] else
                    const Text('No dictionary entry'),
                ]),
              );
            }),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }
}