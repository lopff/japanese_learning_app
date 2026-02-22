class JapaneseWord {
  final String word;
  final String? reading;
  final int startIndex;
  final int endIndex;

  JapaneseWord({
    required this.word,
    this.reading,
    required this.startIndex,
    required this.endIndex,
  });
}