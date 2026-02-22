import 'package:flutter/material.dart';
import '../models/subtitle_line.dart';
import '../models/japanese_word.dart';
import '../services/japanese_parser.dart';

class InteractiveSubtitle extends StatelessWidget {
  final SubtitleLine line;
  final Function(String word, String context) onWordTap;

  const InteractiveSubtitle({
    Key? key,
    required this.line,
    required this.onWordTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final parser = JapaneseParser();
    final words = parser.parseText(line.text);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: words.isEmpty
          ? Text(
              line.text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            )
          : Wrap(
              alignment: WrapAlignment.center,
              children: _buildWordWidgets(words, line.text),
            ),
    );
  }

  List<Widget> _buildWordWidgets(List<JapaneseWord> words, String fullText) {
    final widgets = <Widget>[];
    int lastIndex = 0;

    for (final word in words) {
      // Add any non-Japanese text before this word
      if (word.startIndex > lastIndex) {
        final betweenText = fullText.substring(lastIndex, word.startIndex);
        widgets.add(Text(
          betweenText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
          ),
        ));
      }

      // Add the tappable Japanese word
      widgets.add(
        GestureDetector(
          onTap: () => onWordTap(word.word, fullText),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Colors.blue.withOpacity(0.5),
                  width: 2,
                ),
              ),
            ),
            child: Text(
              word.word,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      );

      lastIndex = word.endIndex;
    }

    // Add any remaining text
    if (lastIndex < fullText.length) {
      widgets.add(Text(
        fullText.substring(lastIndex),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
        ),
      ));
    }

    return widgets;
  }
}