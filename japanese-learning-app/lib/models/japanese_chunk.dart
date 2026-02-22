import '../services/tokenizer_service.dart';

class JapaneseChunk {
  final List<Token> tokens;
  final String surface;
  final int start;
  final int end;
  final String? lemma;
  final String? readingHiragana;
  final String? posHead;

  JapaneseChunk({
    required this.tokens,
    required this.surface,
    required this.start,
    required this.end,
    this.lemma,
    this.readingHiragana,
    this.posHead,
  });

  bool get isJapanese => tokens.isNotEmpty && tokens.every((t) => t.type == TokenType.japanese);

  bool get isTappable {
    // Don’t make spaces selectable; punctuation is OK but usually not useful.
    if (tokens.isEmpty) return false;
    if (tokens.length == 1 && tokens.first.type == TokenType.space) return false;
    return true;
  }
}
