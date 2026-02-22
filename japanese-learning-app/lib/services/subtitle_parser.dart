import '../models/subtitle_line.dart';

class SubtitleParser {
  // Parse YouTube's XML subtitle format
  List<SubtitleLine> parseYouTubeXML(String xmlContent) {
    final lines = <SubtitleLine>[];
    
    // Simple XML parsing using RegExp
    final textRegExp = RegExp(r'<text start="([^"]+)" dur="([^"]+)"[^>]*>([^<]+)</text>');
    final matches = textRegExp.allMatches(xmlContent);

    for (final match in matches) {
      final startSeconds = double.parse(match.group(1)!);
      final durationSeconds = double.parse(match.group(2)!);
      final text = _decodeXmlEntities(match.group(3)!);

      lines.add(SubtitleLine(
        text: text.trim(),
        startTime: Duration(milliseconds: (startSeconds * 1000).round()),
        endTime: Duration(milliseconds: ((startSeconds + durationSeconds) * 1000).round()),
      ));
    }

    return lines;
  }

  // Decode XML entities like &amp; &#39; etc.
  String _decodeXmlEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('\n', ' ');
  }
}