import 'dart:async';

import '../models/subtitle_line.dart';
import '../models/vocabulary_card.dart';

class SubtitleStreamService {
  SubtitleLine? currentLine;
  final List<VocabularyCard> vocabularyCards = [];

  Timer? _cleanupTimer;

  // Simulate processing an incoming subtitle chunk (keeps data in memory only)
  Future<void> processSubtitleChunk(String text) async {
    // create a minimal SubtitleLine (start/end not used by tests)
    currentLine = SubtitleLine(
      text: text,
      startTime: Duration.zero,
      endTime: Duration.zero,
    );

    // reset cleanup timer (clear after 5s)
    _cleanupTimer?.cancel();
    _cleanupTimer = Timer(const Duration(seconds: 5), () {
      currentLine = null;
    });
  }

  // Simulate extracting a word from the current subtitle and saving it
  Future<void> extractWord(String word) async {
    final example = currentLine?.text;
    final card = VocabularyCard(
      word: word,
      meaning: null,
      exampleSentence: example,
      sourceInfo: null,
    );

    vocabularyCards.add(card);
  }

  void dispose() {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    currentLine = null;
    // keep vocabularyCards in memory (tests inspect it)
  }
}