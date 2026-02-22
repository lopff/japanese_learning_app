import 'package:flutter_test/flutter_test.dart';
import 'package:japanese_learning_app/services/subtitle_stream_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SubtitleStreamService', () {
    late SubtitleStreamService subtitleStreamService;

    setUp(() {
      subtitleStreamService = SubtitleStreamService();
    });

    test('should process subtitle and extract words', () async {
      // Simulate receiving a subtitle line
      String subtitleText = '私は寿司を食べる。';

      // processSubtitleChunk may be sync or async — await if Future
      await subtitleStreamService.processSubtitleChunk(subtitleText);

      // Simulate user tapping on a word (await if async)
      String wordToExtract = '食べる';
      await subtitleStreamService.extractWord(wordToExtract);

      // Check if the word was extracted correctly
      expect(subtitleStreamService.vocabularyCards.length, 1);
      expect(subtitleStreamService.vocabularyCards.first.word, wordToExtract);
    });

    test('should clear subtitle data after a timeout', () async {
      String subtitleText = '今日はいい天気です。';
      await subtitleStreamService.processSubtitleChunk(subtitleText);

      // Current line should be set immediately
      expect(subtitleStreamService.currentLine != null, true);

      // Wait for cleanup (ensure your service uses ~5s timeout)
      await Future.delayed(const Duration(seconds: 6));

      // Now the currentLine should have been cleared
      expect(subtitleStreamService.currentLine, null);
    });

    tearDown(() {
      subtitleStreamService.dispose();
    });
  });
}