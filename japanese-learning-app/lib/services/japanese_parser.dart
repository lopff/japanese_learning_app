import '../models/japanese_word.dart';

class JapaneseParser {
  List<JapaneseWord> parseText(String text) {
    final words = <JapaneseWord>[];
    int i = 0;
    final length = text.length;
    while (i < length) {
      final char = text[i];
      if (_isJapanese(char)) {
        final start = i;
        final buffer = StringBuffer()..write(char);
        while (i + 1 < length && _isJapanese(text[i + 1])) {
          i++;
          buffer.write(text[i]);
        }
        final word = buffer.toString();
        words.add(JapaneseWord(word: word, startIndex: start, endIndex: i + 1));
      }
      i++;
    }
    return words;
  }

  bool _isJapanese(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    return (code >= 0x3040 && code <= 0x309F) ||
           (code >= 0x30A0 && code <= 0x30FF) ||
           (code >= 0x4E00 && code <= 0x9FFF);
  }
}