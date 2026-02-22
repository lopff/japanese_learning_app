import 'package:flutter/material.dart';
import '../models/vocabulary_card.dart';
import '../services/dictionary_service.dart';
import '../services/tokenizer_service.dart';
import '../services/vocabulary_database.dart';
import 'package:kana_kit/kana_kit.dart';

class WordDefinitionPopup extends StatelessWidget {
  final String word;
  final String reading;
  final String exampleSentence;
  final String? sourceInfo;
  final String? lemma;
  final String? pos;

  const WordDefinitionPopup({
    Key? key,
    required this.word,
    required this.reading,
    required this.exampleSentence,
    this.sourceInfo,
    this.lemma,
    this.pos,
  }) : super(key: key);

  @override
  Widget build(BuildContext ctx) {
    final dictionary = DictionaryService();
    final kana = KanaKit();
    final lookupKey = (lemma != null && lemma!.isNotEmpty) ? lemma! : word;
    final isParticle = pos == '助詞' && word.isNotEmpty && word.length <= 3;
    final displayReadingHira = (reading.isNotEmpty)
        ? dictionary.toHiragana(reading)
        : (isParticle ? word : '');
    final displayReadingKata = (displayReadingHira.isNotEmpty)
        ? kana.toKatakana(displayReadingHira)
        : '';

    final entry = dictionary.lookupToken(
      Token(
        text: word,
        type: TokenType.japanese,
        start: 0,
        end: word.length,
        baseForm: lookupKey,
        reading: reading.isNotEmpty ? reading : null,
        pos: pos,
      ),
    );

    final displayRomaji = (isParticle && displayReadingHira.isNotEmpty)
        ? dictionary.toRomaji(displayReadingHira)
        : entry?.romaji;
    final displayReadingLine = (isParticle && displayReadingHira.isNotEmpty)
        ? displayReadingHira
        : entry?.reading;

    return Dialog(
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SelectionArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Word with furigana
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry != null) ...[
                        // Furigana (reading)
                        SelectableText(
                          displayReadingLine ?? entry.reading,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      if (isParticle && displayReadingKata.isNotEmpty) ...[
                        SelectableText(
                          displayReadingKata,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      // Kanji/Main word
                      SelectableText(
                        word,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (entry != null) ...[
                        const SizedBox(height: 4),
                        // Romaji
                        SelectableText(
                          displayRomaji ?? entry.romaji,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.blue,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 30),
              
              // Meaning
              const Text(
                'Meaning',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                entry?.meanings.join('; ') ?? 'Definition not found',
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 20),
              
              // Example sentence
              const Text(
                'Example',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                exampleSentence,
                style: const TextStyle(fontSize: 16),
              ),
              
              if (sourceInfo != null) ...[
                const SizedBox(height: 15),
                SelectableText(
                  'Source: $sourceInfo',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              
              const SizedBox(height: 20),
              
              // Save button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _saveWord(ctx, entry),
                    icon: const Icon(Icons.add),
                    label: const Text('Save to Vocabulary'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveWord(BuildContext ctx, DictionaryEntry? entry) async {
    final card = VocabularyCard(
      word: word,
      meaning: entry?.meanings.join('; '),
      exampleSentence: exampleSentence,
      sourceInfo: sourceInfo,
    );

    await VocabularyDatabase.instance.saveWord(card);

    if (ctx.mounted && Navigator.canPop(ctx)) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('Saved "$word" to vocabulary'),
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.pop(ctx);
    }
  }
}