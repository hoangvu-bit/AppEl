import 'dart:convert';
import 'dart:math';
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
  static const String _prefMasteredWordsKey = 'mastered_vocab_words';
  static const String _prefDeckMasteredCountsKey = 'vocab_deck_mastered_counts';
  static const String _prefLastTrackIdKey = 'vocab_last_opened_track';

  final Map<String, WordDefinition> _localVocabMap = {};
  final List<WordDefinition> _vocabBankWords = [];
  final List<VocabDeckMeta> _deckIndex = [];
  final Map<String, List<WordDefinition>> _deckWordsCache = {};
  final Map<String, int> _deckMasteredCounts = {};
  final Set<String> _masteredWords = {};
  String _lastOpenedTrackId = 'news_core';
  bool _isInitialized = false;
  bool _deckIndexLoaded = false;

  final List<WordDefinition> _savedWords = [];
  List<WordDefinition> get savedWords => List.unmodifiable(_savedWords);
  List<WordDefinition> get vocabBankWords => List.unmodifiable(_vocabBankWords);
  List<VocabDeckMeta> get deckIndex => List.unmodifiable(_deckIndex);
  Set<String> get masteredWords => Set<String>.unmodifiable(_masteredWords);
  int get masteredWordCount => _masteredWords.length;
  String get lastOpenedTrackId => _lastOpenedTrackId;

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
      final rawBank = <WordDefinition>[];
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final def = WordDefinition.fromJson(item);
          final lowerWord = def.word.trim().toLowerCase();
          _localVocabMap[lowerWord] = def;
          if (def.lemma.isNotEmpty && def.lemma.toLowerCase() != lowerWord) {
            _localVocabMap[def.lemma.toLowerCase()] = def;
          }
          rawBank.add(def);
        }
      }
      _vocabBankWords
        ..clear()
        ..addAll(sanitizeQuizWords(rawBank));
    } catch (_) {}

    // 2. Nạp danh mục 18 bộ từ vựng có cấu trúc (decks_index.json)
    await _loadDeckIndexInternal();

    // 3. Nạp từ vựng đã lưu & danh sách từ đã thuộc từ SharedPreferences (kèm di trú tương thích ngược)
    try {
      final prefs = await SharedPreferences.getInstance();
      final masteredList = prefs.getStringList(_prefMasteredWordsKey) ?? [];
      _masteredWords
        ..clear()
        ..addAll(masteredList.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty));

      final savedJsonList = prefs.getStringList(_prefSavedWordsKey) ?? [];
      _savedWords.clear();
      bool needsSavedMigration = false;
      for (final s in savedJsonList) {
        final rawDef = WordDefinition.fromJson(jsonDecode(s) as Map<String, dynamic>);
        final lower = rawDef.word.trim().toLowerCase();
        if (rawDef.isMastered && lower.isNotEmpty) {
          _masteredWords.add(lower);
        }
        final syncedMastered = rawDef.isMastered || (lower.isNotEmpty && _masteredWords.contains(lower));
        if (syncedMastered != rawDef.isMastered) {
          needsSavedMigration = true;
        }
        _savedWords.add(rawDef.copyWith(isSaved: true, isMastered: syncedMastered));
      }

      if (needsSavedMigration && _savedWords.isNotEmpty) {
        await prefs.setStringList(
          _prefSavedWordsKey,
          _savedWords.map((w) => jsonEncode(w.toJson())).toList(),
        );
      }

      final countsRaw = prefs.getString(_prefDeckMasteredCountsKey);
      _deckMasteredCounts.clear();
      if (countsRaw != null && countsRaw.isNotEmpty) {
        final decodedCounts = jsonDecode(countsRaw);
        if (decodedCounts is Map<String, dynamic>) {
          decodedCounts.forEach((key, value) {
            if (value is num) {
              _deckMasteredCounts[key] = value.toInt();
            }
          });
        }
      }

      final storedTrack = prefs.getString(_prefLastTrackIdKey);
      if (storedTrack != null && storedTrack.isNotEmpty) {
        _lastOpenedTrackId = normalizeTrackCategory(storedTrack);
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

  /// Dịch nghĩa trực tiếp cho từ, câu hoặc đoạn văn qua Google Translate GTX API
  /// Hỗ trợ đa chiều (en -> vi, vi -> en, hoặc auto -> target)
  Future<String?> translateText({
    required String text,
    String sl = 'auto',
    String tl = 'vi',
  }) async {
    if (text.trim().isEmpty) return null;
    final trimmed = text.trim();
    final cacheKey = '$sl->$tl:$trimmed';
    if (_sentenceTranslationCache.containsKey(cacheKey)) {
      return _sentenceTranslationCache[cacheKey];
    }

    // 1. Thử qua Google Translate GTX endpoint (chuẩn nhất, trả về đầy đủ từng câu)
    try {
      final url = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(trimmed)}',
      );
      final res = await http
          .get(url, headers: ArticleService.browserHeaders)
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
          final sb = StringBuffer();
          for (final segment in decoded[0]) {
            if (segment is List && segment.isNotEmpty && segment[0] is String) {
              sb.write(segment[0]);
            }
          }
          final translated = sb.toString().trim();
          if (translated.isNotEmpty) {
            _sentenceTranslationCache[cacheKey] = translated;
            return translated;
          }
        }
      }
    } catch (_) {}

    // 2. Dự phòng qua clients5 Google Chrome extension endpoint
    try {
      final url = Uri.parse(
        'https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=$sl&tl=$tl&q=${Uri.encodeComponent(trimmed)}',
      );
      final res = await http
          .get(url, headers: ArticleService.browserHeaders)
          .timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        String? translated;
        if (decoded is List && decoded.isNotEmpty) {
          if (decoded.first is String) {
            translated = decoded.first as String;
          } else if (decoded.first is List) {
            final sb = StringBuffer();
            for (final item in decoded) {
              if (item is List && item.isNotEmpty && item[0] is String) {
                sb.write(item[0]);
              } else if (item is String) {
                sb.write(item);
              }
            }
            translated = sb.toString().trim();
          }
        }
        if (translated != null && translated.isNotEmpty) {
          _sentenceTranslationCache[cacheKey] = translated;
          return translated;
        }
      }
    } catch (_) {}

    return null;
  }

  /// Dịch nghĩa tiếng Việt trực tiếp cho từ, câu hoặc đoạn văn qua Google Translate GTX API
  /// Đảm bảo nối trọn vẹn 100% tất cả các câu trong văn bản, không bị cắt xén
  Future<String?> translateSentenceToVietnamese(String text) async {
    return translateText(text: text, sl: 'en', tl: 'vi');
  }

  /// Dịch toàn bộ nội dung gồm nhiều đoạn văn (\n\n) sang ngôn ngữ đích
  Future<String> translateFullText({
    required String content,
    String sl = 'en',
    String tl = 'vi',
  }) async {
    if (content.trim().isEmpty) return '';
    final paragraphs = content.split(RegExp(r'\n\n+')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (paragraphs.isEmpty) return '';

    final translatedParagraphs = await Future.wait(
      paragraphs.map((p) async {
        final trans = await translateText(text: p, sl: sl, tl: tl);
        return trans ?? p;
      }),
    );
    return translatedParagraphs.join('\n\n');
  }

  /// Dịch toàn bộ nội dung bài báo gồm nhiều đoạn văn (\n\n) sang Tiếng Việt hoàn chỉnh
  Future<String> translateFullTextToVietnamese(String content) async {
    return translateFullText(content: content, sl: 'en', tl: 'vi');
  }

  static const String _prefGeminiKey = 'user_gemini_api_key';

  /// Lấy Gemini API Key mà người dùng đã lưu
  Future<String> getSavedGeminiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_prefGeminiKey) ?? '').trim();
  }

  /// Lưu Gemini API Key vào SharedPreferences
  Future<void> saveGeminiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefGeminiKey, key.trim());
    notifyListeners();
  }

  /// Tra cứu câu ví dụ thực tế chuẩn xác từ các nền tảng từ điển mở hàng đầu thế giới:
  /// 1. Free Dictionary API (Dữ liệu Oxford & Wiktionary)
  /// 2. Wiktionary REST API chính thức từ Wikimedia Foundation
  /// 3. Tatoeba Open Sentence Corpus (Kho ngữ liệu câu ví dụ có kèm dịch thuật chuẩn của con người)
  Future<Map<String, String>?> fetchExampleFromMajorDictionaries(String word, String lemma) async {
    final targets = <String>{word.toLowerCase().trim(), lemma.toLowerCase().trim()};

    // 1. NGUỒN 1: Free Dictionary API (Duyệt toàn bộ entries, meanings và definitions)
    for (final target in targets) {
      if (target.isEmpty) continue;
      try {
        final uri = Uri.parse('https://api.dictionaryapi.dev/api/v2/entries/en/$target');
        final res = await http
            .get(uri, headers: ArticleService.browserHeaders)
            .timeout(const Duration(milliseconds: 2200));
        if (res.statusCode == 200) {
          final List<dynamic> entries = jsonDecode(utf8.decode(res.bodyBytes));
          for (final entry in entries) {
            if (entry is Map && entry['meanings'] is List) {
              for (final meaning in entry['meanings']) {
                if (meaning is Map && meaning['definitions'] is List) {
                  for (final def in meaning['definitions']) {
                    if (def is Map && def['example'] != null) {
                      final ex = def['example'].toString().trim().replaceAll('"', '').replaceAll("'", '');
                      final words = ex.split(RegExp(r'\s+')).length;
                      if (words >= 4 && words <= 20) {
                        final trans = await translateSentenceToVietnamese(ex);
                        return {
                          'example_en': ex,
                          'example_vi': trans ?? '',
                        };
                      }
                    }
                  }
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    // 2. NGUỒN 2: Wiktionary REST API chính thức từ Wikimedia Foundation (Từ điển mở lớn nhất)
    for (final target in targets) {
      if (target.isEmpty) continue;
      try {
        final wikiUri = Uri.parse('https://en.wiktionary.org/api/rest_v1/page/definition/$target');
        final wikiRes = await http
            .get(wikiUri, headers: ArticleService.browserHeaders)
            .timeout(const Duration(milliseconds: 2200));

        if (wikiRes.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(utf8.decode(wikiRes.bodyBytes));
          if (data['en'] is List) {
            for (final item in data['en']) {
              if (item is Map && item['definitions'] is List) {
                for (final def in item['definitions']) {
                  if (def is Map) {
                    // Kiểm tra examples dạng mảng chuỗi
                    if (def['examples'] is List && (def['examples'] as List).isNotEmpty) {
                      for (final exRaw in def['examples']) {
                        final cleanEx = exRaw.toString().replaceAll(RegExp(r'<[^>]*>'), '').trim();
                        final count = cleanEx.split(RegExp(r'\s+')).length;
                        if (count >= 4 && count <= 20 && !cleanEx.startsWith('<!--')) {
                          final trans = await translateSentenceToVietnamese(cleanEx);
                          return {
                            'example_en': cleanEx,
                            'example_vi': trans ?? '',
                          };
                        }
                      }
                    }
                    // Kiểm tra parsedExamples
                    if (def['parsedExamples'] is List && (def['parsedExamples'] as List).isNotEmpty) {
                      for (final pe in def['parsedExamples']) {
                        if (pe is Map && pe['example'] != null) {
                          final cleanEx = pe['example'].toString().replaceAll(RegExp(r'<[^>]*>'), '').trim();
                          final count = cleanEx.split(RegExp(r'\s+')).length;
                          if (count >= 4 && count <= 20 && !cleanEx.startsWith('<!--')) {
                            final trans = await translateSentenceToVietnamese(cleanEx);
                            return {
                              'example_en': cleanEx,
                              'example_vi': trans ?? '',
                            };
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    // 3. NGUỒN 3: Tatoeba Open Sentence Corpus (Kho câu ngữ liệu dịch thuật mở chuẩn quốc tế)
    for (final target in targets) {
      if (target.isEmpty) continue;
      try {
        final tatoebaUri = Uri.parse(
          'https://tatoeba.org/en/api_v0/search?from=eng&query=${Uri.encodeComponent(target)}&limit=3',
        );
        final res = await http
            .get(tatoebaUri, headers: ArticleService.browserHeaders)
            .timeout(const Duration(milliseconds: 2500));

        if (res.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(utf8.decode(res.bodyBytes));
          if (data['results'] is List && (data['results'] as List).isNotEmpty) {
            for (final r in data['results']) {
              if (r is Map && r['text'] != null) {
                final text = r['text'].toString().trim();
                final count = text.split(RegExp(r'\s+')).length;
                if (count >= 4 && count <= 18) {
                  // Nếu Tatoeba có sẵn bản dịch tiếng Việt trực tiếp
                  String directVi = '';
                  if (r['translations'] is List) {
                    for (final group in r['translations']) {
                      if (group is List) {
                        for (final t in group) {
                          if (t is Map && t['lang'] == 'vie' && t['text'] != null) {
                            directVi = t['text'].toString().trim();
                            break;
                          }
                        }
                      }
                      if (directVi.isNotEmpty) break;
                    }
                  }

                  final finalVi = directVi.isNotEmpty
                      ? directVi
                      : ((await translateSentenceToVietnamese(text)) ?? '');

                  return {
                    'example_en': text,
                    'example_vi': finalVi,
                  };
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    return null;
  }

  /// Tạo câu ví dụ thực tế: Ưu tiên 100% câu từ điển lớn và câu từ bài báo thật
  /// HOÀN TOÀN KHÔNG DÙNG BẤT KỲ CÂU TEMPLATE TĨNH NÀO
  Future<Map<String, String>> generateDynamicExample({
    required String word,
    required String lemma,
    required String partOfSpeech,
    String? apiExample,
    String? sentence,
    String? category,
  }) async {
    final cleanWord = word.trim().toLowerCase();
    final cleanLemma = lemma.isNotEmpty ? lemma.toLowerCase() : cleanWord;

    // 1. Ưu tiên câu ví dụ chuẩn từ điển Free Dictionary API đã tìm được
    if (apiExample != null && apiExample.trim().isNotEmpty) {
      final trimmed = apiExample.trim().replaceAll('"', '').replaceAll("'", '');
      final wordCount = trimmed.split(RegExp(r'\s+')).length;
      if (wordCount >= 4 && wordCount <= 20) {
        final trans = await translateSentenceToVietnamese(trimmed);
        return {
          'example_en': trimmed,
          'example_vi': trans ?? '',
        };
      }
    }

    // 2. Tra cứu trực tiếp từ các nền tảng từ điển lớn (Wiktionary, Tatoeba Corpus)
    final onlineDictExample = await fetchExampleFromMajorDictionaries(cleanWord, cleanLemma);
    if (onlineDictExample != null && onlineDictExample['example_en'] != null && onlineDictExample['example_en']!.isNotEmpty) {
      return onlineDictExample;
    }

    // 3. Trích xuất mệnh đề/câu thực tế từ chính bài báo người dùng đang đọc (100% ngữ cảnh báo chí thực tế)
    if (sentence != null && sentence.trim().isNotEmpty) {
      final cleanS = sentence.trim();
      final clauses = cleanS.split(RegExp(r'(?<=[,;.!?])\s+|\n+'));
      for (final clause in clauses) {
        final trimmed = clause.trim().replaceAll(RegExp(r'^[^a-zA-Z0-9]+|[^a-zA-Z0-9]+$'), '');
        final words = trimmed.toLowerCase().split(RegExp(r'[^a-z0-9]+'));
        if (words.contains(cleanWord) || words.contains(cleanLemma)) {
          final wCount = trimmed.split(RegExp(r'\s+')).length;
          if (wCount >= 4 && wCount <= 18) {
            final formatted = trimmed.endsWith('.') ? trimmed : '$trimmed.';
            final trans = await translateSentenceToVietnamese(formatted);
            return {
              'example_en': formatted,
              'example_vi': trans ?? '',
            };
          }
        }
      }

      final fullCount = cleanS.split(RegExp(r'\s+')).length;
      if (fullCount >= 4 && fullCount <= 22) {
        final trans = await translateSentenceToVietnamese(cleanS);
        return {
          'example_en': cleanS,
          'example_vi': trans ?? '',
        };
      }

      // Cắt lấy cụm từ ngữ cảnh tự nhiên xung quanh từ khóa trong bài báo
      final allWords = cleanS.split(RegExp(r'\s+'));
      int targetIdx = -1;
      for (int i = 0; i < allWords.length; i++) {
        final w = allWords[i].toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (w == cleanWord || w == cleanLemma) {
          targetIdx = i;
          break;
        }
      }
      if (targetIdx != -1) {
        final start = (targetIdx - 4).clamp(0, allWords.length);
        final end = (targetIdx + 6).clamp(0, allWords.length);
        final snippet = allWords.sublist(start, end).join(' ');
        final formatted = snippet.endsWith('.') ? snippet : '$snippet.';
        final trans = await translateSentenceToVietnamese(formatted);
        return {
          'example_en': formatted,
          'example_vi': trans ?? '',
        };
      }
    }

    return {
      'example_en': '',
      'example_vi': '',
    };
  }

  /// Tra cứu từ vựng (Tự động tạo câu ví dụ động theo chủ đề qua Gemini AI hoặc ngữ cảnh thực tế)
  Future<WordDefinition> lookupWord(
    String rawWord, {
    String? sentence,
    String? articleId,
    String? category,
  }) async {
    await init();

    final cleaned = cleanWord(rawWord);
    final lower = cleaned.toLowerCase();
    final lemma = lemmatize(cleaned);

    // 1. Tìm trong local dictionary map nếu có sẵn
    WordDefinition? match = _localVocabMap[lower] ?? _localVocabMap[lemma];

    // 2. Tra cứu phát âm, từ loại và ví dụ từ Free Dictionary API
    String phonetic = match?.phonetic.isNotEmpty == true ? match!.phonetic : '/$cleaned/';
    String partOfSpeech = match?.partOfSpeech.isNotEmpty == true ? match!.partOfSpeech : 'word';
    String? apiExample;

    try {
      final dictUri = Uri.parse('https://api.dictionaryapi.dev/api/v2/entries/en/$cleaned');
      final dictRes = await http
          .get(dictUri, headers: ArticleService.browserHeaders)
          .timeout(const Duration(milliseconds: 1800));

      if (dictRes.statusCode == 200) {
        final List<dynamic> entries = jsonDecode(utf8.decode(dictRes.bodyBytes));
        for (final entryObj in entries) {
          if (entryObj is! Map<String, dynamic>) continue;
          if (phonetic == '/$cleaned/') {
            final p = entryObj['phonetic'] as String? ??
                (entryObj['phonetics'] is List && (entryObj['phonetics'] as List).isNotEmpty
                    ? (entryObj['phonetics'] as List).first['text'] as String? ?? ''
                    : '');
            if (p.isNotEmpty) phonetic = p;
          }

          if (entryObj['meanings'] is List) {
            for (final m in entryObj['meanings']) {
              if (m is! Map<String, dynamic>) continue;
              if (partOfSpeech == 'word' && m['partOfSpeech'] != null) {
                partOfSpeech = m['partOfSpeech'].toString();
              }
              if (m['definitions'] is List) {
                for (final d in m['definitions']) {
                  if (d is Map && d['example'] != null) {
                    final ex = d['example'].toString().trim().replaceAll('"', '').replaceAll("'", '');
                    final count = ex.split(RegExp(r'\s+')).length;
                    if (count >= 4 && count <= 20 && apiExample == null) {
                      apiExample = ex;
                    }
                  }
                }
              }
            }
          }
        }
      }
    } catch (_) {}

    // Multi-tier Resolution: Ưu tiên câu ví dụ động theo chủ đề qua Gemini AI
    String finalExampleEn = '';
    String finalExampleVi = '';

    if (match != null &&
        match.exampleEn.isNotEmpty &&
        match.exampleEn.split(RegExp(r'\s+')).length <= 15 &&
        !match.exampleEn.contains('Example with') &&
        !match.exampleEn.contains('They always') &&
        !match.exampleEn.contains('We must') &&
        match.exampleVi.isNotEmpty) {
      finalExampleEn = match.exampleEn;
      finalExampleVi = match.exampleVi;
    } else {
      final dynamicResult = await generateDynamicExample(
        word: cleaned,
        lemma: lemma,
        partOfSpeech: partOfSpeech,
        apiExample: apiExample,
        sentence: sentence,
        category: category,
      );
      finalExampleEn = dynamicResult['example_en'] ?? '';
      finalExampleVi = dynamicResult['example_vi'] ?? '';
    }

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
      exampleEn: finalExampleEn,
      exampleVi: finalExampleVi,
      contextSentence: finalExampleEn,
      articleId: articleId,
    );

    // Lưu vào bộ nhớ đệm tạm để các lần chạm sau phản hồi tức thì
    _localVocabMap[lower] = match;

    final isSaved = isWordSaved(match.word);
    return match.copyWith(
      isSaved: isSaved,
      isMastered: isWordMastered(match.word),
      articleId: articleId,
      sourceArticleId: articleId,
    );
  }

  bool isWordSaved(String word) {
    final lower = word.toLowerCase();
    return _savedWords.any((w) => w.word.toLowerCase() == lower || w.lemma.toLowerCase() == lower);
  }

  /// Lưu từ vựng kèm ngữ cảnh, thông tin bài báo & trạng thái ghi nhớ vào SharedPreferences
  Future<void> saveWord(WordDefinition def) async {
    final lower = def.word.trim().toLowerCase();
    _savedWords.removeWhere((w) => w.word.trim().toLowerCase() == lower);
    final bool resolvedMastered = def.isMastered || isWordMastered(def.word);
    if (resolvedMastered && lower.isNotEmpty) {
      _masteredWords.add(lower);
      await _persistMasteredWords();
    }
    final savedItem = def.copyWith(
      isSaved: true,
      isMastered: resolvedMastered,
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

  Future<void> _loadDeckIndexInternal() async {
    if (_deckIndexLoaded && _deckIndex.isNotEmpty) return;
    try {
      final indexJson = await rootBundle.loadString('assets/data/decks_index.json');
      final dynamic decoded = jsonDecode(indexJson);
      if (decoded is Map<String, dynamic>) {
        final rawDecks = decoded['decks'] as List<dynamic>? ?? const [];
        _deckIndex
          ..clear()
          ..addAll(
            rawDecks
                .whereType<Map<String, dynamic>>()
                .map(VocabDeckMeta.fromJson)
                .where((d) => d.id.isNotEmpty && d.assetPath.isNotEmpty),
          );
        _deckIndexLoaded = true;
      }
    } catch (_) {}
  }

  /// Tải và cache danh sách metadata 18 bộ từ vựng từ assets/data/decks_index.json.
  Future<List<VocabDeckMeta>> loadDeckIndex() async {
    await init();
    if (!_deckIndexLoaded) {
      await _loadDeckIndexInternal();
      notifyListeners();
    }
    return deckIndex;
  }

  /// Tải lười (lazy-load) danh sách từ của một bộ từ vựng cụ thể và lưu cache bộ nhớ.
  Future<List<WordDefinition>> loadDeckWords(VocabDeckMeta deck) async {
    await init();
    final cached = _deckWordsCache[deck.id];
    if (cached != null) {
      return List<WordDefinition>.unmodifiable(cached);
    }

    try {
      final jsonStr = await rootBundle.loadString(deck.assetPath);
      final dynamic decoded = jsonDecode(jsonStr);
      List<dynamic> rawWords = const [];
      if (decoded is Map<String, dynamic>) {
        rawWords = decoded['words'] as List<dynamic>? ?? const [];
      } else if (decoded is List<dynamic>) {
        rawWords = decoded;
      }

      final parsed = <WordDefinition>[];
      for (final item in rawWords) {
        if (item is Map<String, dynamic>) {
          var wordDef = WordDefinition.fromJson(item);
          if ((wordDef.deckId == null || wordDef.deckId!.isEmpty) ||
              (wordDef.level == null || wordDef.level!.isEmpty)) {
            wordDef = wordDef.copyWith(
              deckId: (wordDef.deckId == null || wordDef.deckId!.isEmpty)
                  ? deck.id
                  : wordDef.deckId,
              level: (wordDef.level == null || wordDef.level!.isEmpty)
                  ? deck.level
                  : wordDef.level,
            );
          }
          if (wordDef.word.trim().isNotEmpty) {
            parsed.add(wordDef);
            final key = wordDef.word.trim().toLowerCase();
            _localVocabMap.putIfAbsent(key, () => wordDef);
          }
        }
      }

      _deckWordsCache[deck.id] = parsed;
      final computedCount = _countMasteredInList(parsed);
      if (_deckMasteredCounts[deck.id] != computedCount) {
        _deckMasteredCounts[deck.id] = computedCount;
        await _persistDeckMasteredCounts();
      }
      notifyListeners();
      return List<WordDefinition>.unmodifiable(parsed);
    } catch (_) {
      return const [];
    }
  }

  /// Lấy danh sách từ của bộ đã được cache trong bộ nhớ (nếu có).
  List<WordDefinition>? getCachedDeckWords(String deckId) {
    final cached = _deckWordsCache[deckId];
    return cached == null ? null : List<WordDefinition>.unmodifiable(cached);
  }

  /// Tải toàn bộ từ vựng từ tất cả các bộ trong decks_index.json (đã loại trùng).
  Future<List<WordDefinition>> loadAllDeckWords() async {
    final index = await loadDeckIndex();
    final allLists = await Future.wait(index.map(loadDeckWords));
    final merged = <WordDefinition>[];
    for (final list in allLists) {
      merged.addAll(list);
    }
    return sanitizeQuizWords(merged);
  }

  /// Chuẩn hóa mã lộ trình cũ (toeic/basic/career) sang cấu trúc đọc báo mới.
  static String normalizeTrackCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'toeic':
      case 'basic':
      case 'news_core':
        return 'news_core';
      case 'headline':
      case 'headline_english':
        return 'headline_english';
      case 'career':
      case 'news_beats':
        return 'news_beats';
      default:
        return category.trim().toLowerCase();
    }
  }

  /// Trả về danh sách bộ từ thuộc một lộ trình ('news_core', 'headline_english', 'news_beats')
  /// hoặc theo từng chuyên mục tin tức cụ thể ('technology', 'business', 'world', 'science', 'lifestyle').
  List<VocabDeckMeta> getDecksByCategory(String category) {
    final normalized = normalizeTrackCategory(category);
    if (normalized == 'news_beats') {
      return _deckIndex.where((d) => d.isNewsBeat).toList(growable: false);
    }
    return _deckIndex
        .where((d) => d.category.trim().toLowerCase() == normalized)
        .toList(growable: false);
  }

  /// Tổng số từ của cả một lộ trình hoặc chuyên mục (từ mục lục, không ép đọc từng tệp JSON).
  int getTrackTotalWords(String category) {
    int total = 0;
    for (final deck in getDecksByCategory(category)) {
      final cached = _deckWordsCache[deck.id];
      total += (cached != null && cached.isNotEmpty) ? cached.length : deck.wordCount;
    }
    return total;
  }

  /// Số từ đã thuộc của cả một lộ trình hoặc chuyên mục.
  int getTrackMasteredCount(String category) {
    int count = 0;
    for (final deck in getDecksByCategory(category)) {
      count += getDeckMasteredCount(deck.id);
    }
    return count;
  }

  /// Nạp lười toàn bộ từ thuộc một lộ trình hoặc chuyên mục cụ thể.
  Future<List<WordDefinition>> loadTrackWords(String category) async {
    await loadDeckIndex();
    final trackDecks = getDecksByCategory(category);
    final lists = await Future.wait(trackDecks.map(loadDeckWords));
    final merged = <WordDefinition>[];
    for (final list in lists) {
      merged.addAll(list);
    }
    return sanitizeQuizWords(merged);
  }

  /// Ghi nhớ lộ trình học gần nhất của người dùng vào SharedPreferences.
  Future<void> setLastOpenedTrack(String trackId) async {
    if (trackId.isEmpty) return;
    final normalized = normalizeTrackCategory(trackId);
    _lastOpenedTrackId = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLastTrackIdKey, normalized);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _persistMasteredWords() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefMasteredWordsKey, _masteredWords.toList());
      await prefs.setString(
        _prefDeckMasteredCountsKey,
        jsonEncode(_deckMasteredCounts),
      );
    } catch (_) {}
  }

  Future<void> _persistDeckMasteredCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefDeckMasteredCountsKey,
        jsonEncode(_deckMasteredCounts),
      );
    } catch (_) {}
  }

  int _countMasteredInList(List<WordDefinition> words) {
    final seen = <String>{};
    int count = 0;
    for (final w in words) {
      final key = w.word.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      if (_masteredWords.contains(key)) {
        count++;
      }
    }
    return count;
  }

  void _syncCachedDeckMasteredCounts() {
    for (final entry in _deckWordsCache.entries) {
      _deckMasteredCounts[entry.key] = _countMasteredInList(entry.value);
    }
  }

  /// Lấy tập hợp các từ đã thuộc (lowercase) đã lưu trong SharedPreferences.
  Future<Set<String>> getMasteredWords() async {
    await init();
    return Set<String>.unmodifiable(_masteredWords);
  }

  /// Kiểm tra từ đã được đánh dấu "Đã thuộc" hay chưa (không phân biệt hoa/thường).
  bool isWordMastered(String word) {
    final key = word.trim().toLowerCase();
    return key.isNotEmpty && _masteredWords.contains(key);
  }

  Future<void> _syncSavedWordMasteredState(String key, bool mastered) async {
    bool modified = false;
    for (int i = 0; i < _savedWords.length; i++) {
      final item = _savedWords[i];
      if (item.word.trim().toLowerCase() == key || item.lemma.trim().toLowerCase() == key) {
        if (item.isMastered != mastered) {
          _savedWords[i] = item.copyWith(isMastered: mastered);
          modified = true;
        }
      }
    }
    if (modified) {
      await _persistSavedWords();
    }
  }

  /// Bật/tắt trạng thái "Đã thuộc" của một từ vựng và lưu xuống SharedPreferences.
  Future<void> toggleWordMastered(String word) async {
    final key = word.trim().toLowerCase();
    if (key.isEmpty) return;
    final bool nowMastered;
    if (_masteredWords.contains(key)) {
      _masteredWords.remove(key);
      nowMastered = false;
    } else {
      _masteredWords.add(key);
      nowMastered = true;
    }
    _syncCachedDeckMasteredCounts();
    await _syncSavedWordMasteredState(key, nowMastered);
    await _persistMasteredWords();
    notifyListeners();
  }

  /// Alias tiện dụng theo spec: bật/tắt trạng thái "Đã thuộc".
  Future<void> toggleMasteredWord(String word) => toggleWordMastered(word);

  /// Đặt trạng thái "Đã thuộc" tường minh cho một từ vựng.
  Future<void> setWordMastered(String word, bool mastered) async {
    final key = word.trim().toLowerCase();
    if (key.isEmpty) return;
    if (mastered) {
      _masteredWords.add(key);
    } else {
      _masteredWords.remove(key);
    }
    _syncCachedDeckMasteredCounts();
    await _syncSavedWordMasteredState(key, mastered);
    await _persistMasteredWords();
    notifyListeners();
  }

  /// Đếm nhanh số từ đã thuộc trong một bộ (ưu tiên cache từ đang mở, ngược lại đọc map nhẹ).
  int getDeckMasteredCount(String deckId, [List<WordDefinition>? words]) {
    final source = words ?? _deckWordsCache[deckId];
    if (source != null && source.isNotEmpty) {
      final count = _countMasteredInList(source);
      _deckMasteredCounts[deckId] = count;
      return count;
    }
    return _deckMasteredCounts[deckId] ?? 0;
  }

  /// Tổng số từ duy nhất người dùng có thể học (hợp của từ đã lưu và kho từ vựng).
  int get totalTrackableVocabularyCount {
    final unique = <String>{};
    for (final w in _savedWords) {
      final k = w.word.trim().toLowerCase();
      if (k.isNotEmpty) unique.add(k);
    }
    for (final w in _vocabBankWords) {
      final k = w.word.trim().toLowerCase();
      if (k.isNotEmpty) unique.add(k);
    }
    for (final list in _deckWordsCache.values) {
      for (final w in list) {
        final k = w.word.trim().toLowerCase();
        if (k.isNotEmpty) unique.add(k);
      }
    }
    if (unique.isEmpty && _deckIndex.isNotEmpty) {
      return _deckIndex.fold<int>(0, (sum, d) => sum + d.wordCount);
    }
    return unique.length;
  }

  /// Kiểm tra nghĩa tiếng Việt có hợp lệ cho bài kiểm tra ghép từ hay không.
  static bool _isValidQuizMeaning(String meaningVi) {
    final trimmed = meaningVi.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    return !lower.contains('đang cập nhật') && !lower.contains('chưa có bản dịch');
  }

  /// Lọc bỏ từ thiếu nghĩa tiếng Việt và loại trùng lặp từ tiếng Anh (không phân biệt hoa/thường).
  List<WordDefinition> sanitizeQuizWords(Iterable<WordDefinition> words) {
    final seenWords = <String>{};
    final result = <WordDefinition>[];
    for (final w in words) {
      final cleanEn = w.word.trim();
      final lowerEn = cleanEn.toLowerCase();
      if (lowerEn.isEmpty || !_isValidQuizMeaning(w.meaningVi)) continue;
      if (seenWords.add(lowerEn)) {
        result.add(w.copyWith(word: cleanEn, meaningVi: w.meaningVi.trim()));
      }
    }
    return result;
  }

  /// Đảm bảo kho từ vựng từ `assets/data/vocabularies.json` đã được nạp và trả về danh sách sạch.
  Future<List<WordDefinition>> getQuizVocabBankWords() async {
    await init();
    return List<WordDefinition>.unmodifiable(_vocabBankWords);
  }

  /// Trả về danh sách từ đã lưu hợp lệ cho Word Match.
  List<WordDefinition> getSanitizedSavedWords() => sanitizeQuizWords(_savedWords);

  /// Đếm số lượng từ hợp lệ khả dụng theo nguồn chọn.
  int getAvailableWordMatchCount(WordMatchSource source) {
    switch (source) {
      case WordMatchSource.saved:
        return getSanitizedSavedWords().length;
      case WordMatchSource.bank:
        return _vocabBankWords.length;
      case WordMatchSource.combined:
        return sanitizeQuizWords([..._savedWords, ..._vocabBankWords]).length;
    }
  }

  /// Xây dựng danh sách cặp từ đã xáo trộn ngẫu nhiên cho một phiên Word Match.
  /// Nếu truyền [customWords], hệ thống ưu tiên dùng trực tiếp danh sách từ của bộ từ đó.
  Future<List<WordDefinition>> buildWordMatchPool({
    required WordMatchSource source,
    required int pairCount,
    List<WordDefinition>? customWords,
  }) async {
    await init();
    if (pairCount <= 0) return [];

    final random = Random();
    final selected = <WordDefinition>[];
    final usedWords = <String>{};
    final usedMeanings = <String>{};

    void tryAddList(List<WordDefinition> candidates, {required bool preferUniqueMeaning}) {
      for (final item in candidates) {
        if (selected.length >= pairCount) break;
        final lowerEn = item.word.toLowerCase();
        final lowerVi = item.meaningVi.toLowerCase();
        if (usedWords.contains(lowerEn)) continue;
        if (preferUniqueMeaning && usedMeanings.contains(lowerVi)) continue;
        usedWords.add(lowerEn);
        usedMeanings.add(lowerVi);
        selected.add(item);
      }
    }

    if (customWords != null && customWords.isNotEmpty) {
      final customShuffled = sanitizeQuizWords(customWords)..shuffle(random);
      tryAddList(customShuffled, preferUniqueMeaning: true);
      if (selected.length < pairCount) {
        tryAddList(customShuffled, preferUniqueMeaning: false);
      }
      selected.shuffle(random);
      return selected;
    }

    final sanitizedSaved = getSanitizedSavedWords()..shuffle(random);
    final bankShuffled = List<WordDefinition>.from(_vocabBankWords)..shuffle(random);

    switch (source) {
      case WordMatchSource.saved:
        tryAddList(sanitizedSaved, preferUniqueMeaning: true);
        if (selected.length < pairCount) {
          tryAddList(sanitizedSaved, preferUniqueMeaning: false);
        }
        break;
      case WordMatchSource.bank:
        tryAddList(bankShuffled, preferUniqueMeaning: true);
        if (selected.length < pairCount) {
          tryAddList(bankShuffled, preferUniqueMeaning: false);
        }
        break;
      case WordMatchSource.combined:
        // Ưu tiên lấy hết từ đã lưu trước, sau đó tự động bù từ kho từ vựng.
        tryAddList(sanitizedSaved, preferUniqueMeaning: true);
        if (selected.length < pairCount) {
          tryAddList(sanitizedSaved, preferUniqueMeaning: false);
        }
        if (selected.length < pairCount) {
          tryAddList(bankShuffled, preferUniqueMeaning: true);
        }
        if (selected.length < pairCount) {
          tryAddList(bankShuffled, preferUniqueMeaning: false);
        }
        break;
    }

    selected.shuffle(random);
    return selected;
  }

  /// Chia danh sách từ thành các màn chơi tuần tự (tối đa [maxPerRound] cặp mỗi màn)
  /// và tránh xếp hai từ có nghĩa tiếng Việt giống hệt nhau vào cùng một màn.
  List<List<WordDefinition>> partitionWordMatchRounds(
    List<WordDefinition> pool, {
    int maxPerRound = 5,
  }) {
    if (pool.isEmpty) return [];
    final roundCount = (pool.length / maxPerRound).ceil();
    final rounds = List.generate(roundCount, (_) => <WordDefinition>[]);

    // Tính dung lượng đích tuần tự kiểu Duolingo (ví dụ 12 -> [5, 5, 2]).
    final capacities = List.generate(roundCount, (i) {
      final remaining = pool.length - (i * maxPerRound);
      return remaining >= maxPerRound ? maxPerRound : remaining;
    });

    for (final item in pool) {
      final lowerVi = item.meaningVi.trim().toLowerCase();
      int targetIdx = -1;

      // Ưu tiên màn đầu tiên còn chỗ và chưa trùng nghĩa tiếng Việt.
      for (int i = 0; i < roundCount; i++) {
        if (rounds[i].length < capacities[i] &&
            !rounds[i].any((e) => e.meaningVi.trim().toLowerCase() == lowerVi)) {
          targetIdx = i;
          break;
        }
      }

      // Fallback nếu người dùng tự lưu nhiều từ trùng nghĩa hệt nhau.
      if (targetIdx == -1) {
        for (int i = 0; i < roundCount; i++) {
          if (rounds[i].length < capacities[i]) {
            targetIdx = i;
            break;
          }
        }
      }

      if (targetIdx != -1) {
        rounds[targetIdx].add(item);
      }
    }

    return rounds.where((r) => r.isNotEmpty).toList();
  }
}
