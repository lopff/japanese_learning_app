import 'package:google_mlkit_translation/google_mlkit_translation.dart';

class TranslationService {
  TranslationService._internal();
  static final TranslationService _instance = TranslationService._internal();
  factory TranslationService() => _instance;

  final Map<String, String> _cache = {};
  OnDeviceTranslator? _translator;
  bool _modelsReady = false;

  Future<String?> translateJaToEn(String text) async {
    if (text.trim().isEmpty) return '';
    if (_cache.containsKey(text)) return _cache[text];
    try {
      await _ensureModels();
      final res = await _translator!.translateText(text);
    _cache[text] = res;
      return res;
    } catch (e) {
      // Log and fail soft; caller can fall back
      return null;
    }
  }

  Future<void> _ensureModels() async {
    if (_modelsReady && _translator != null) return;
    final manager = OnDeviceTranslatorModelManager();
    await manager.downloadModel(TranslateLanguage.japanese.bcpCode);
    await manager.downloadModel(TranslateLanguage.english.bcpCode);
    _translator ??= OnDeviceTranslator(
      sourceLanguage: TranslateLanguage.japanese,
      targetLanguage: TranslateLanguage.english,
    );
    _modelsReady = true;
  }

  Future<void> dispose() async {
    await _translator?.close();
    _translator = null;
    _modelsReady = false;
  }
}
