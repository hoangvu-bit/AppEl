import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import 'article_service.dart';

class DictionaryService extends ChangeNotifier {
  static final DictionaryService instance = DictionaryService._internal();
  DictionaryService._internal();

  static const String _prefSavedWordsKey = 'user_saved_vocabularies';

  final Map<String, WordDefinition> _localVocabMap = {};
  bool _isInitialized = false;

  final List<WordDefinition> _savedWords = [];
  List<WordDefinition> get savedWords => List.unmodifiable(_savedWords);

  // Bảng tra từ bất quy tắc thông dụng
  static final Map<String, String> _irregularForms = {
    'went': 'go', 'gone': 'go', 'goes': 'go', 'going': 'go',
    'saw': 'see', 'seen': 'see', 'sees': 'see', 'seeing': 'see',
    'came': 'come', 'comes': 'come', 'coming': 'come',
    'took': 'take', 'taken': 'take', 'takes': 'take', 'taking': 'take',
    'made': 'make', 'makes': 'make', 'making': 'make',
    'knew': 'know', 'known': 'know', 'knows': 'know', 'knowing': 'know',
    'thought': 'think', 'thinks': 'think', 'thinking': 'think',
    'told': 'tell', 'tells': 'tell', 'telling': 'tell',
    'became': 'become', 'becomes': 'become', 'becoming': 'become',
    'began': 'begin', 'begun': 'begin', 'begins': 'begin', 'beginning': 'begin',
    'felt': 'feel', 'feels': 'feel', 'feeling': 'feel',
    'found': 'find', 'finds': 'find', 'finding': 'find',
    'gave': 'give', 'given': 'give', 'gives': 'give', 'giving': 'give',
    'got': 'get', 'gotten': 'get', 'gets': 'get', 'getting': 'get',
    'kept': 'keep', 'keeps': 'keep', 'keeping': 'keep',
    'let': 'let', 'lets': 'let', 'letting': 'let',
    'lost': 'lose', 'loses': 'lose', 'losing': 'lose',
    'paid': 'pay', 'pays': 'pay', 'paying': 'pay',
    'put': 'put', 'puts': 'put', 'putting': 'put',
    'ran': 'run', 'runs': 'run', 'running': 'run',
    'said': 'say', 'says': 'say', 'saying': 'say',
    'sat': 'sit', 'sits': 'sit', 'sitting': 'sit',
    'spoke': 'speak', 'spoken': 'speak', 'speaks': 'speak', 'speaking': 'speak',
    'spent': 'spend', 'spends': 'spend', 'spending': 'spend',
    'stood': 'stand', 'stands': 'stand', 'standing': 'stand',
    'understood': 'understand', 'understands': 'understand',
    'wrote': 'write', 'written': 'write', 'writes': 'write', 'writing': 'write',
    'eaten': 'eat', 'ate': 'eat', 'eats': 'eat', 'eating': 'eat',
    'drank': 'drink', 'drunk': 'drink', 'drinks': 'drink', 'drinking': 'drink',
    'slept': 'sleep', 'sleeps': 'sleep', 'sleeping': 'sleep',
    'driven': 'drive', 'drove': 'drive', 'drives': 'drive', 'driving': 'drive',
    'flown': 'fly', 'flew': 'fly', 'flies': 'fly', 'flying': 'fly',
    'children': 'child', 'men': 'man', 'women': 'woman', 'people': 'person',
    'feet': 'foot', 'teeth': 'tooth', 'mice': 'mouse', 'geese': 'goose',
  };

  /// Khởi tạo dữ liệu từ điển và nạp từ đã lưu từ SharedPreferences
  Future<void> init() async {
    if (_isInitialized) return;

    // 1. Nạp từ điển local nếu có
    try {
      final jsonString = await rootBundle.loadString('assets/data/vocabularies.json');
      final List<dynamic> list = jsonDecode(jsonString);
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final def = WordDefinition.fromJson(item);
          _localVocabMap[def.word.toLowerCase()] = def;
          if (def.lemma.isNotEmpty && def.lemma.toLowerCase() != def.word.toLowerCase()) {
            _localVocabMap[def.lemma.toLowerCase()] = def;
          }
        }
      }
    } catch (_) {}

    // 2. Nạp từ vựng đã lưu từ SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedJsonList = prefs.getStringList(_prefSavedWordsKey) ?? [];
      _savedWords.clear();
      for (final s in savedJsonList) {
        _savedWords.add(WordDefinition.fromJson(jsonDecode(s) as Map<String, dynamic>));
      }
    } catch (_) {}

    _isInitialized = true;
    notifyListeners();
  }

  /// Làm sạch từ (loại bỏ dấu câu, dấu nháy)
  String cleanWord(String raw) {
    if (raw.isEmpty) return '';
    var cleaned = raw.trim();
    cleaned = cleaned.replaceAll(RegExp(r"^[^a-zA-Z0-9]+|[^a-zA-Z0-9]+$"), "");
    if (cleaned.toLowerCase().endsWith("'s")) {
      cleaned = cleaned.substring(0, cleaned.length - 2);
    }
    return cleaned;
  }

  /// Lemmatization đưa từ về nguyên mẫu
  String lemmatize(String word) {
    final lower = word.toLowerCase();

    if (_irregularForms.containsKey(lower)) {
      return _irregularForms[lower]!;
    }

    if (lower.endsWith('ies') && lower.length > 4) {
      return '${lower.substring(0, lower.length - 3)}y';
    }

    if (lower.endsWith('es') && lower.length > 3) {
      if (lower.endsWith('shes') || lower.endsWith('ches') || lower.endsWith('sses') || lower.endsWith('xes')) {
        return lower.substring(0, lower.length - 2);
      }
    }

    if (lower.endsWith('s') && !lower.endsWith('ss') && lower.length > 3) {
      return lower.substring(0, lower.length - 1);
    }

    if (lower.endsWith('ing') && lower.length > 4) {
      final stem = lower.substring(0, lower.length - 3);
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        return stem.substring(0, stem.length - 1);
      }
      return stem;
    }

    if (lower.endsWith('ed') && lower.length > 3) {
      final stem = lower.substring(0, lower.length - 2);
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        return stem.substring(0, stem.length - 1);
      }
      return stem;
    }

    return lower;
  }

  final Map<String, String> _sentenceTranslationCache = {};

  /// Dịch nghĩa tiếng Việt trực tiếp cho từ hoặc câu qua Google API
  Future<String?> translateSentenceToVietnamese(String text) async {
    if (text.trim().isEmpty) return null;
    final trimmed = text.trim();
    if (_sentenceTranslationCache.containsKey(trimmed)) {
      return _sentenceTranslationCache[trimmed];
    }

    try {
      final url = Uri.parse(
        'https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=en&tl=vi&q=${Uri.encodeComponent(trimmed)}',
      );
      final res = await http.get(url, headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      }).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        String? translated;
        if (decoded is List && decoded.isNotEmpty) {
          if (decoded.first is String) translated = decoded.first as String;
          if (decoded.first is List && (decoded.first as List).isNotEmpty) {
            translated = (decoded.first as List).first?.toString();
          }
        }
        if (translated != null && translated.isNotEmpty) {
          _sentenceTranslationCache[trimmed] = translated;
          return translated;
        }
      }
    } catch (_) {}
    return null;
  }

  String _sanitizeSentence(String? raw, String targetWord) {
    if (raw == null || raw.trim().isEmpty) return '';
    var text = raw.trim();
    if (text.contains('\n') || text.contains('\r') || text.length > 220) {
      final sentences = text.split(RegExp(r'(?<=[.!?])\s+|\n+|\r+'));
      final cleanWord = targetWord.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      for (final s in sentences) {
        final cleanS = s.trim();
        if (cleanS.isEmpty) continue;
        final words = cleanS.toLowerCase().split(RegExp(r'[^a-zA-Z0-9]+'));
        if (words.contains(cleanWord)) {
          text = cleanS;
          break;
        }
      }
      if (text.length > 220) {
        text = '${text.substring(0, 217)}...';
      }
    }
    return text.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Tra cứu từ vựng
  Future<WordDefinition> lookupWord(
    String rawWord, {
    String? sentence,
    String? articleId,
  }) async {
    await init();

    final cleaned = cleanWord(rawWord);
    final lower = cleaned.toLowerCase();
    final lemma = lemmatize(cleaned);
    final cleanSentence = _sanitizeSentence(sentence, cleaned);

    // 1. Tìm trong local dictionary map nếu có sẵn
    WordDefinition? match = _localVocabMap[lower] ?? _localVocabMap[lemma];

    // 2. Tra cứu phát âm và từ loại từ Free Dictionary API
    String phonetic = '/$cleaned/';
    String partOfSpeech = 'word';
    String exampleEn = cleanSentence.isNotEmpty ? cleanSentence : 'Example with $cleaned.';

    try {
      final dictUri = Uri.parse('https://api.dictionaryapi.dev/api/v2/entries/en/$cleaned');
      final dictRes = await http.get(dictUri).timeout(const Duration(milliseconds: 1800));

      if (dictRes.statusCode == 200) {
        final List<dynamic> entries = jsonDecode(dictRes.body);
        if (entries.isNotEmpty) {
          final entry = entries.first as Map<String, dynamic>;
          final p = entry['phonetic'] as String? ??
              (entry['phonetics'] is List && (entry['phonetics'] as List).isNotEmpty
                  ? (entry['phonetics'] as List).first['text'] as String? ?? ''
                  : '');
          if (p.isNotEmpty) phonetic = p;

          if (entry['meanings'] is List && (entry['meanings'] as List).isNotEmpty) {
            final meaning = (entry['meanings'] as List).first as Map<String, dynamic>;
            partOfSpeech = meaning['partOfSpeech'] as String? ?? 'word';
            if (meaning['definitions'] is List && (meaning['definitions'] as List).isNotEmpty) {
              final defObj = (meaning['definitions'] as List).first as Map<String, dynamic>;
              final ex = defObj['example'] as String? ?? '';
              if (ex.isNotEmpty && cleanSentence.isEmpty) exampleEn = ex;
            }
          }
        }
      }
    } catch (_) {}

    // 3. Lấy nghĩa tiếng Việt chuẩn xác bằng AI Dịch thuật
    String? meaningVi = match?.meaningVi;
    if (meaningVi == null || meaningVi.isEmpty || meaningVi.contains('Đang cập nhật')) {
      meaningVi = await translateSentenceToVietnamese(cleaned);
      if (meaningVi == null && lemma != cleaned) {
        meaningVi = await translateSentenceToVietnamese(lemma);
      }
    }

    match = WordDefinition(
      word: cleaned,
      lemma: lemma,
      phonetic: phonetic,
      partOfSpeech: partOfSpeech,
      meaningVi: meaningVi ?? 'Chưa có bản dịch cho từ này',
      exampleEn: exampleEn,
      exampleVi: '',
      contextSentence: cleanSentence,
      articleId: articleId,
    );

    // Lưu vào bộ nhớ đệm tạm để các lần chạm sau phản hồi tức thì
    _localVocabMap[lower] = match;

    final isSaved = isWordSaved(match.word);
    return match.copyWith(
      contextSentence: cleanSentence.isNotEmpty ? cleanSentence : match.contextSentence,
      isSaved: isSaved,
      articleId: articleId,
    );
  }

  bool isWordSaved(String word) {
    final lower = word.toLowerCase();
    return _savedWords.any((w) => w.word.toLowerCase() == lower || w.lemma.toLowerCase() == lower);
  }

  /// Lưu từ vựng kèm ngữ cảnh và ghi nhớ vào SharedPreferences
  Future<void> saveWord(WordDefinition def) async {
    final lower = def.word.toLowerCase();
    _savedWords.removeWhere((w) => w.word.toLowerCase() == lower);
    final savedItem = def.copyWith(
      isSaved: true,
      savedAt: DateTime.now(),
    );
    _savedWords.insert(0, savedItem);
    await _persistSavedWords();
    notifyListeners();

    // Đồng bộ sang backend nếu có kết nối
    try {
      final baseUrl = await ArticleService.instance.getWorkingBaseUrl();
      if (baseUrl != null) {
        final uri = Uri.parse('$baseUrl/saved-words');
        await http.post(
          uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode(savedItem.toJson()),
        ).timeout(const Duration(milliseconds: 1500));
      }
    } catch (_) {}
  }

  /// Xóa từ khỏi sổ tay
  Future<void> removeSavedWord(String word) async {
    final lower = word.toLowerCase();
    _savedWords.removeWhere((w) => w.word.toLowerCase() == lower);
    await _persistSavedWords();
    notifyListeners();

    // Đồng bộ xóa sang backend nếu có kết nối
    try {
      final baseUrl = await ArticleService.instance.getWorkingBaseUrl();
      if (baseUrl != null) {
        final uri = Uri.parse('$baseUrl/saved-words?word=${Uri.encodeQueryComponent(word)}');
        await http.delete(uri).timeout(const Duration(milliseconds: 1500));
      }
    } catch (_) {}
  }

  Future<void> _persistSavedWords() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stringList = _savedWords.map((w) => jsonEncode(w.toJson())).toList();
      await prefs.setStringList(_prefSavedWordsKey, stringList);
    } catch (_) {}
  }
}
