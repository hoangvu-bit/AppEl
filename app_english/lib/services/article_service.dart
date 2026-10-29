import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';

class ArticleService {
  static final ArticleService instance = ArticleService._internal();
  ArticleService._internal();

  // Danh sách các địa chỉ IP của server (hỗ trợ localhost, USB adb reverse và Android Emulator)
  static final List<String> _candidateBaseUrls = [
    'http://localhost:3000/api',
    'http://10.0.2.2:3000/api',
  ];
  static const String _prefCustomArticlesKey = 'custom_translated_articles';

  String? _workingBaseUrl;
  List<Article> _cachedArticles = [];

  /// Tự động dò tìm địa chỉ IP máy chủ đang phản hồi nhanh nhất
  Future<String?> getWorkingBaseUrl({Duration checkTimeout = const Duration(milliseconds: 1800)}) async {
    if (_workingBaseUrl != null) {
      try {
        final res = await http.get(Uri.parse('$_workingBaseUrl/health')).timeout(checkTimeout);
        if (res.statusCode == 200) return _workingBaseUrl;
      } catch (_) {
        _workingBaseUrl = null;
      }
    }

    for (final base in _candidateBaseUrls) {
      try {
        final res = await http.get(Uri.parse('$base/health')).timeout(checkTimeout);
        if (res.statusCode == 200) {
          _workingBaseUrl = base;
          return base;
        }
      } catch (_) {}
    }
    return null;
  }

  /// Lấy danh sách toàn bộ bài báo (Bao gồm bài báo tĩnh + bài báo đã dịch từ URL)
  Future<List<Article>> getArticles({String? category, String? query}) async {
    List<Article> remoteArticles = [];

    // 1. Thử tải từ REST API server.js
    final baseUrl = await getWorkingBaseUrl();
    if (baseUrl != null) {
      try {
        final queryParams = <String, String>{};
        if (category != null && category != 'All') {
          queryParams['category'] = category;
        }
        final uri = Uri.parse('$baseUrl/articles').replace(queryParameters: queryParams);
        final response = await http.get(uri).timeout(const Duration(seconds: 4));

        if (response.statusCode == 200) {
          final List<dynamic> jsonList = jsonDecode(utf8.decode(response.bodyBytes));
          remoteArticles = jsonList.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        }
      } catch (_) {
        // Tiếp tục fallback
      }
    }

    // 2. Fallback nếu không có mạng: đọc từ asset `assets/data/articles.json`
    if (remoteArticles.isEmpty) {
      try {
        final assetString = await rootBundle.loadString('assets/data/articles.json');
        final List<dynamic> jsonList = jsonDecode(assetString);
        remoteArticles = jsonList.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
      } catch (_) {
        remoteArticles = [];
      }
    }

    // 3. Kết hợp với các bài báo người dùng đã dịch từ URL và lưu trong máy (SharedPreferences)
    final customArticles = await getSavedCustomArticles();
    final allArticlesMap = <String, Article>{};

    for (final art in customArticles) {
      allArticlesMap[art.id] = art;
    }
    for (final art in remoteArticles) {
      allArticlesMap[art.id] = art;
    }

    _cachedArticles = allArticlesMap.values.toList();
    _cachedArticles.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return _filterArticles(_cachedArticles, category, query);
  }

  /// Dịch bài báo từ URL bằng AI backend (hỗ trợ cả tiếng Việt sang tiếng Anh và ngược lại)
  Future<Article> translateUrl({
    required String url,
    required String category,
    String? geminiApiKey,
  }) async {
    final payloadMap = <String, dynamic>{
      'url': url,
      'category': category,
    };
    if (geminiApiKey != null && geminiApiKey.isNotEmpty) {
      payloadMap['geminiApiKey'] = geminiApiKey;
    }
    final payload = jsonEncode(payloadMap);

    final baseUrl = await getWorkingBaseUrl(checkTimeout: const Duration(seconds: 2));
    if (baseUrl == null) {
      throw Exception(
        'Không thể kết nối đến máy chủ Backend (Port 3000).\n'
        'Hãy kiểm tra xem "node server.js" đã được chạy trên máy tính chưa.',
      );
    }

    http.Response response;
    try {
      final uri = Uri.parse('$baseUrl/translate-url');
      response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: payload,
      ).timeout(const Duration(seconds: 35));
    } catch (err) {
      throw Exception('Lỗi quá thời gian hoặc gián đoạn kết nối máy chủ AI: $err');
    }

    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final newArticle = Article.fromJson(data);
      // Tự động lưu vào bộ nhớ máy SharedPreferences
      await saveCustomArticle(newArticle);
      return newArticle;
    } else {
      try {
        final errData = jsonDecode(utf8.decode(response.bodyBytes));
        throw Exception(errData['error'] ?? 'Lỗi khi dịch bài báo từ URL');
      } catch (e) {
        if (e is Exception && !e.toString().contains('FormatException')) rethrow;
        throw Exception('Lỗi xử lý từ máy chủ (Mã: ${response.statusCode})');
      }
    }
  }

  /// Lưu bài báo dịch được vào SharedPreferences
  Future<void> saveCustomArticle(Article article) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getSavedCustomArticles();
    list.removeWhere((a) => a.id == article.id);
    list.insert(0, article);

    final jsonList = list.map((a) => jsonEncode(a.toJson())).toList();
    await prefs.setStringList(_prefCustomArticlesKey, jsonList);
  }

  /// Lấy danh sách bài báo người dùng tự dịch từ URL trong bộ nhớ máy
  Future<List<Article>> getSavedCustomArticles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stringList = prefs.getStringList(_prefCustomArticlesKey) ?? [];
      return stringList
          .map((s) => Article.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Xóa bài báo đã lưu
  Future<void> deleteCustomArticle(String articleId) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getSavedCustomArticles();
    list.removeWhere((a) => a.id == articleId);
    final jsonList = list.map((a) => jsonEncode(a.toJson())).toList();
    await prefs.setStringList(_prefCustomArticlesKey, jsonList);
  }

  /// Lọc bài báo theo chủ đề và từ khóa tìm kiếm
  List<Article> _filterArticles(List<Article> list, String? category, String? query) {
    var result = list;

    if (category != null && category != 'All') {
      result = result.where((a) => a.category.toLowerCase() == category.toLowerCase()).toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      result = result.where((a) {
        return a.titleEn.toLowerCase().contains(q) ||
            a.titleVi.toLowerCase().contains(q) ||
            a.contentEn.toLowerCase().contains(q);
      }).toList();
    }

    return result;
  }
}
