import 'package:flutter/material.dart';
import '../models/japanese_chunk.dart';
import '../services/postprocess_chunker.dart';
import '../services/tokenizer_service.dart';

typedef SelectionCallback = void Function(List<JapaneseChunk> selectedChunks);
typedef TokenTapCallback = void Function(JapaneseChunk chunk);
typedef AsyncTokenizer = Future<List<Token>> Function(String text);

class SelectableSubtitle extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final SelectionCallback? onSelectionChanged;
  final TokenTapCallback? onTokenTap;

  /// Optional async tokenizer (e.g. MeCab). If null, will use TokenizerService.tokenizeWithRegex.
  final AsyncTokenizer? asyncTokenizer;

  const SelectableSubtitle({
    Key? key,
    required this.text,
    this.style,
    this.onSelectionChanged,
    this.onTokenTap,
    this.asyncTokenizer,
  }) : super(key: key);

  @override
  State<SelectableSubtitle> createState() => _SelectableSubtitleState();
}

class _SelectableSubtitleState extends State<SelectableSubtitle> {
  final _tokenizer = TokenizerService();
  final _chunker = PostProcessChunker();
  late List<JapaneseChunk> _chunks;
  bool _loading = false;
  int? _rangeAnchor; // index of first token tapped for range selection
  final Set<int> _selected = {};

  @override
  void initState() {
    super.initState();
    _loadTokens();
  }

  Future<void> _loadTokens() async {
    setState(() => _loading = true);
    try {
      late final List<Token> tokens;
      if (widget.asyncTokenizer != null) {
        tokens = await widget.asyncTokenizer!(widget.text);
      } else {
        tokens = await _tokenizer.tokenizeWithMecab(widget.text);
      }
      _chunks = _chunker.chunkTokens(tokens);
    } catch (_) {
      final tokens = _tokenizer.tokenizeWithRegex(widget.text);
      _chunks = _chunker.chunkTokens(tokens);
    } finally {
      setState(() => _loading = false);
    }
  }

  void _toggleToken(int idx) {
    setState(() {
      if (_selected.contains(idx)) _selected.remove(idx);
      else _selected.add(idx);
      _rangeAnchor = null;
    });
    _emitSelection();
  }

  void _rangeSelect(int idx) {
    setState(() {
      if (_rangeAnchor == null) {
        _rangeAnchor = idx;
        _selected
          ..clear()
          ..add(idx);
      } else {
        final a = _rangeAnchor!;
        final s = a < idx ? a : idx;
        final e = a < idx ? idx : a;
        _selected
          ..clear()
          ..addAll(List.generate(e - s + 1, (i) => s + i));
        _rangeAnchor = null;
      }
    });
    _emitSelection();
  }

  void _emitSelection() {
    if (widget.onSelectionChanged != null) {
      final sel = _selected.toList()..sort();
      final selectedChunks = sel.map((i) => _chunks[i]).toList();
      widget.onSelectionChanged!(selectedChunks);
    }
  }

  @override
  void didUpdateWidget(covariant SelectableSubtitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.asyncTokenizer != widget.asyncTokenizer) {
      _selected.clear();
      _rangeAnchor = null;
      _loadTokens();
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? const TextStyle(fontSize: 18);
    if (_loading) {
      return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
    }

    return Wrap(
      children: List.generate(_chunks.length, (i) {
        final c = _chunks[i];
        final selected = _selected.contains(i);
        final bg = selected ? Colors.yellow.withOpacity(0.5) : Colors.transparent;
        return GestureDetector(
          onTap: () {
            if (!c.isTappable) return;
            _toggleToken(i);
            widget.onTokenTap?.call(c);
          },
          onLongPress: () => _rangeSelect(i),
          child: Container(
            color: bg,
            padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
            child: Text(
              c.surface,
              style: style.copyWith(
                color: (c.isJapanese) ? Colors.black : style.color,
              ),
            ),
          ),
        );
      }),
    );
  }
}