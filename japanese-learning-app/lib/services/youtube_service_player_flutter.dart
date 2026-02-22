import 'package:http/http.dart' as http;
import 'dart:convert';

class YouTubeService {
  // Fetch Japanese subtitles for a YouTube video
  Future<String?> fetchSubtitles(String videoId) async {
    try {
      // YouTube's timedtext API for fetching captions
      final url = Uri.parse(
        'https://www.youtube.com/api/timedtext?lang=ja&v=$videoId',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        return response.body;
      }
      return null;
    } catch (e) {
      print('Error fetching subtitles: $e');
      return null;
    }
  }

  // Extract video ID from YouTube URL
  static String? extractVideoId(String url) {
    final regExp = RegExp(
      r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})',
      caseSensitive: false,
    );

    final match = regExp.firstMatch(url);
    return match?.group(1);
  }
}