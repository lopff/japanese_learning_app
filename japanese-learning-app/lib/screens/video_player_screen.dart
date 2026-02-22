import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../models/subtitle_line.dart';
import '../services/youtube_service_v2.dart';
import '../services/subtitle_parser.dart';
import '../widgets/selectable_subtitle.dart';
import '../services/selection_lookup.dart';
import '../widgets/word_definition_popup.dart';
import '../services/translation_service.dart';
import '../models/japanese_chunk.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String videoUrl;

  const VideoPlayerScreen({Key? key, required this.videoUrl}) : super(key: key);

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  YoutubePlayerController? _controller;
  bool _controllerReady = false;
  List<SubtitleLine> _subtitles = [];
  SubtitleLine? _currentSubtitle;
  bool _isLoadingSubtitles = true;
  String? _videoTitle;
  final _youtubeService = YouTubeServiceV2();
  final _selectionLookup = SelectionLookup();
  final _translationService = TranslationService();
  String? _currentMtEn;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final videoId = YouTubeServiceV2.extractVideoId(widget.videoUrl);
    
    if (videoId == null) {
      setState(() => _isLoadingSubtitles = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid YouTube URL')),
        );
      }
      return;
    }

    _controller = YoutubePlayerController(
      initialVideoId: videoId,
      flags: const YoutubePlayerFlags(
        autoPlay: false,
        mute: false,
      ),
    );
    setState(() => _controllerReady = true);

    // Fetch subtitles
    await _loadSubtitles(videoId);

    // Listen to video position for subtitle sync
    _controller?.addListener(_updateSubtitle);
  }

  Future<void> _loadSubtitles(String videoId) async {
    try {
      final xmlContent = await _youtubeService.fetchSubtitles(videoId);

      if (xmlContent != null) {
        final parser = SubtitleParser();
        setState(() {
          _subtitles = parser.parseYouTubeXML(xmlContent);
          _isLoadingSubtitles = false;
        });
        
        print('Loaded ${_subtitles.length} subtitle lines');
      } else {
        setState(() => _isLoadingSubtitles = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Japanese subtitles unavailable.\n'
                'This video may use auto-generated captions which are not currently supported.\n'
                'Try a video with manual Japanese subtitles.',
                style: TextStyle(fontSize: 13),
              ),
              duration: Duration(seconds: 5),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoadingSubtitles = false);
      print('Error loading subtitles: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading subtitles: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _updateSubtitle() {
    if (_subtitles.isEmpty || _controller == null) return;

    final position = _controller!.value.position;
    final subtitle = _subtitles.firstWhere(
      (line) => line.isActiveAt(position),
      orElse: () => SubtitleLine(
        text: '',
        startTime: Duration.zero,
        endTime: Duration.zero,
      ),
    );

    if (subtitle.text.isNotEmpty && subtitle != _currentSubtitle) {
      setState(() => _currentSubtitle = subtitle);
      _translateCurrentSubtitle(subtitle.text);
    } else if (subtitle.text.isEmpty && _currentSubtitle != null) {
      setState(() {
        _currentSubtitle = null;
        _currentMtEn = null;
      });
    }
  }

  Future<void> _translateCurrentSubtitle(String text) async {
    final key = text;
    final mt = await _translationService.translateJaToEn(text);
    if (!mounted) return;
    // ensure still the same line to avoid races
    if (_currentSubtitle != null && _currentSubtitle!.text == key) {
      setState(() => _currentMtEn = mt);
    }
  }

  void _onChunkTap(JapaneseChunk chunk, String sentence) {
    showDialog(
      context: context,
      builder: (dialogCtx) => WordDefinitionPopup(
        word: chunk.surface,
        reading: chunk.readingHiragana ?? '',
        lemma: chunk.lemma,
        pos: chunk.posHead,
        exampleSentence: sentence,
        sourceInfo: 'YouTube - ${_controller?.metadata.title ?? ''}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Video Player'),
        actions: [
          IconButton(
            icon: const Icon(Icons.list),
            onPressed: () => Navigator.pushNamed(context, '/vocabulary'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Video Player (show only when controller ready)
          if (_controllerReady && _controller != null)
            YoutubePlayer(
              controller: _controller!,
              showVideoProgressIndicator: true,
            )
          else
            const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),

          // Loading indicator
          if (_isLoadingSubtitles)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),

          // Subtitle display
          Expanded(
            child: Center(
              child: _currentSubtitle != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SelectableSubtitle(
                          text: _currentSubtitle!.text,
                          style: const TextStyle(fontSize: 20),
                          onSelectionChanged: (selectedChunks) {
                            _selectionLookup.showChunkSelectionDialog(
                              context,
                              selectedChunks,
                              mtSentenceEn: _currentMtEn,
                            );
                          },
                          onTokenTap: (chunk) {
                            _onChunkTap(chunk, _currentSubtitle!.text);
                          },
                        ),
                        if (_currentMtEn != null && _currentMtEn!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _currentMtEn!,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.blue,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    )
                  : _subtitles.isEmpty && !_isLoadingSubtitles
                      ? const Text(
                          'No subtitles available',
                          style: TextStyle(color: Colors.grey),
                        )
                      : const SizedBox.shrink(),
            ),
          ),

          // Info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Tap on Japanese words to see definitions and save to vocabulary',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    if (_controller != null) {
      _controller!.removeListener(_updateSubtitle);
      _controller!.dispose();
    }
    _youtubeService.dispose();
    super.dispose();
  }
}