import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:universal_io/io.dart';
import 'package:kana_kit/kana_kit.dart'; // corrected import if needed
import 'package:mecab_for_flutter/mecab_for_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';


/// Returns the path to mecab dictionary
Future<String> getDictDir(String dictPath, String? package) async {

  // get paht to documents folders and create ipadic folder
  final Directory ipaDicDir = Directory(p.joinAll([
    (await getApplicationDocumentsDirectory()).path, dictPath
  ]));
  if(!ipaDicDir.existsSync()){
    ipaDicDir.createSync(recursive: true);
  }

  // copy assets if they do not already exist
  /// List of file names that are used in a mecab dictionary
  List<String> mecabDictFiles = [
    'char.bin', 'dicrc', 'left-id.def', 'matrix.bin', 'pos-id.def',
    'rewrite.def', 'right-id.def', 'sys.dic', 'unk.dic', 'mecabrc'
  ];
  for (var mecabDictFile in mecabDictFiles) {
    await copyFileFromAssets(
      p.joinAll([dictPath, mecabDictFile]),
      p.joinAll([ipaDicDir.path, mecabDictFile]));
  }

  return ipaDicDir.absolute.path;

}

/// Copies `assetFile` to `destinatioFile` if it does not already
/// exist
Future<void> copyFileFromAssets(String assetFile, String destination) async 
{
  if (FileSystemEntity.typeSync(destination) == FileSystemEntityType.notFound) {
    ByteData data = (await rootBundle.load(assetFile));
    ByteBuffer buffer = data.buffer;
    Uint8List bytes = buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    File(destination).writeAsBytesSync(bytes);
  }
}

Future<void> verifyDictionaryFiles(String localPath) async {
  // Essential MeCab dictionary files
  final essentialFiles = ['sys.dic', 'char.bin', 'matrix.bin', 'dicrc'];
  
  for (var fileName in essentialFiles) {
    final file = File(p.join(localPath, fileName));
    if (await file.exists()) {
      print("Found: $fileName");
    } else {
      print("CRITICAL: Missing $fileName in $localPath");
    }
  }
}

enum TokenType { japanese, latin, number, space, punctuation, other }

class Token {
  final String text;
  final TokenType type;
  final int start;
  final int end;
  final String? baseForm; // dictionary lemma
  final String? reading; // kana reading (furigana)
  final String? pos; // POS major (features[0])
  final String? pos2; // POS sub1 (features[1])
  final String? pos3; // POS sub2 (features[2])
  final String? conjugationType; // features[4]
  final String? conjugationForm; // features[5]

  Token({
    required this.text,
    required this.type,
    required this.start,
    required this.end,
    this.baseForm,
    this.reading,
    this.pos,
    this.pos2,
    this.pos3,
    this.conjugationType,
    this.conjugationForm,
  });
}

class TokenizerService {
  TokenizerService._internal();
  static final TokenizerService _instance = TokenizerService._internal();
  factory TokenizerService() => _instance;

  final _kana = const KanaKit();
  final MethodChannel _chan = const MethodChannel('mecab_for_flutter'); // fallback channel
  Mecab? _tagger;
  bool _mecabInitialized = false;

  /// Initialize MeCab with the supplied dictionary path.
  /// call once on app startup: await TokenizerService().initMecab('/path/to/dic', includeFeatures: true);
  Future<void> initMecab(String dicPath, {bool includeFeatures = true}) async {
    if (_mecabInitialized) return;
    try {
      
      // copy bundled assets to app support dir first
      //String finalDictPath = await prepareDictionary(dicPath);
      String finalDictPath = await getDictDir(dicPath, null);
      // then verify files on the filesystem path
      await verifyDictionaryFiles(finalDictPath);      
      
      _tagger = Mecab();

      await _tagger!.initFlutter(finalDictPath, true);
      _mecabInitialized = true;

      // Test parse to verify initialization
      final surfaces = _tagger!.parse("林檎を食べる").map((e) => e.surface,).toList();
      print(surfaces);

    } catch (e) {
      // ignore, will fall back to method channel or regex
      _mecabInitialized = false;
    }
  }

  /// Tokenize using MeCab plugin (preferred). Falls back to MethodChannel then regex.
  Future<List<Token>> tokenizeWithMecab(String input) async {
    if (input.isEmpty) return [];
    try {
      if (_mecabInitialized && _tagger != null) {
        // Parse returns List<TokenNode>
        final nodes = _tagger!.parse(input);
        
        final List<Token> tokens = [];
        int cursor = 0;
        
        for (final node in nodes) {
          final surface = node.surface;
          
          // features is already a List<String>
          final features = node.features;

          // Skip empty/BOS-EOS-ish nodes if present
          final pos0 = features.isNotEmpty ? features[0] : '';
          if (surface.isEmpty) continue;
          if (pos0 == 'BOS/EOS') continue;
          
          // IPADIC format usually:
          // 0: POS, 1: Sub-POS1, 2: Sub-POS2, 3: Sub-POS3, 4: Conjugation Type, 5: Conjugation Form, 
          // 6: Base Form (Lemma), 7: Reading (Katakana), 8: Pronunciation
          
          String pos = pos0;
          String pos2 = features.length > 1 ? features[1] : '';
          String pos3 = features.length > 2 ? features[2] : '';
          String conjType = features.length > 4 ? features[4] : '';
          String conjForm = features.length > 5 ? features[5] : '';
          // If base form is '*', use the surface text
          String base = (features.length > 6 && features[6] != '*') ? features[6] : surface;
          // If reading is '*', we might need to convert surface to katakana or leave null
          String? reading = (features.length > 7 && features[7] != '*') ? features[7] : null;

          // Robust monotonic span mapping
          int start;
          if (cursor <= input.length && input.substring(cursor).startsWith(surface)) {
            start = cursor;
          } else {
            start = input.indexOf(surface, cursor);
          }
          if (start < 0) {
            // Can't map this node safely; skip without advancing cursor
            continue;
          }
          final end = start + surface.length;
          if (end < start || end > input.length) continue;
          cursor = end;
          
          tokens.add(Token(
            text: surface,
            type: _detectType(surface),
            start: start >= 0 ? start : 0,
            end: end,
            baseForm: base.isNotEmpty && base != '*' ? base : null,
            reading: reading != null && reading != '*' ? reading : null,
            pos: pos.isNotEmpty && pos != '*' ? pos : null,
            pos2: pos2.isNotEmpty && pos2 != '*' ? pos2 : null,
            pos3: pos3.isNotEmpty && pos3 != '*' ? pos3 : null,
            conjugationType: conjType.isNotEmpty && conjType != '*' ? conjType : null,
            conjugationForm: conjForm.isNotEmpty && conjForm != '*' ? conjForm : null,
          ));
        }
        return tokens;
      } else {
        // fallback to regex if not initialized
        return tokenizeWithRegex(input);
      }
    } catch (e) {
      print("MeCab tokenization error: $e");
      return tokenizeWithRegex(input);
    }
  }

  /// Fallback regex tokenizer
  List<Token> tokenizeWithRegex(String input) {
    final List<Token> out = [];
    if (input.isEmpty) return out;
    final pattern = RegExp(
      r'([\u4E00-\u9FFF\u3040-\u309F\u30A0-\u30FFー]+)|([A-Za-z]+)|([0-9０-９]+)|(\s+)|([^\sA-Za-z0-9\u4E00-\u9FFF\u3040-\u309F\u30A0-\u30FF]+)',
      multiLine: true,
    );
    var index = 0;
    final matches = pattern.allMatches(input);
    for (final m in matches) {
      if (m.start > index) {
        final gap = input.substring(index, m.start);
        out.add(Token(text: gap, type: TokenType.other, start: index, end: m.start));
      }
      final tokenText = m.group(0)!;
      final type = (m.group(1) != null)
          ? TokenType.japanese
          : (m.group(2) != null)
              ? TokenType.latin
              : (m.group(3) != null)
                  ? TokenType.number
                  : (m.group(4) != null)
                      ? TokenType.space
                      : TokenType.punctuation;
      out.add(Token(text: tokenText, type: type, start: m.start, end: m.end));
      index = m.end;
    }
    if (index < input.length) {
      out.add(Token(text: input.substring(index), type: TokenType.other, start: index, end: input.length));
    }
    return out;
  }

  TokenType _detectType(String s) {
    if (s.isEmpty) return TokenType.other;
    final r = RegExp(r'^[\u4E00-\u9FFF\u3040-\u309F\u30A0-\u30FFー]+$');
    if (r.hasMatch(s)) return TokenType.japanese;
    if (RegExp(r'^[A-Za-z]+$').hasMatch(s)) return TokenType.latin;
    if (RegExp(r'^[0-9０-９]+$').hasMatch(s)) return TokenType.number;
    if (RegExp(r'^\s+$').hasMatch(s)) return TokenType.space;
    return TokenType.punctuation;
  }

  String tokenToRomaji(Token t) {
    try {
      if (t.reading != null && t.reading!.isNotEmpty) {
        return _kana.toRomaji(_kana.toHiragana(t.reading!));
      }
      if (t.type == TokenType.japanese) {
        return _kana.toRomaji(_kana.toHiragana(t.text));
      }
      return t.text;
    } catch (_) {
      return t.text;
    }
  }
}