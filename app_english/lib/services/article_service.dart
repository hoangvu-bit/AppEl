import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import 'dictionary_service.dart';

/// Top-level helper chạy `extractArticleContentPure` trong Isolate riêng
/// (không capture closure `async` / `Future` để tránh lỗi unsendable `_Future`).
Future<Map<String, dynamic>> _runExtractInIsolate(
  String html,
  String baseUrl,
  String fallbackImageUrl,
) {
  return Isolate.run(
    () => ArticleService.extractArticleContentPure(
      html,
      baseUrl: baseUrl,
      fallbackImageUrl: fallbackImageUrl,
    ),
  );
}

/// Top-level helper chạy `extractBestImageUrl` trong Isolate riêng.
Future<String> _runExtractImageInIsolate(
  String html,
  String baseUrl,
  String fallbackImageUrl,
) {
  return Isolate.run(
    () => ArticleService.extractBestImageUrl(
      html: html,
      baseUrl: baseUrl,
      fallbackImageUrl: fallbackImageUrl,
    ),
  );
}

class ArticleService {
  static final ArticleService instance = ArticleService._internal();
  ArticleService._internal();

  /// Bộ HTTP Headers giả lập trình duyệt di động Android 14 (Pixel 8 / Chrome 124)
  /// gắn cho mọi request gửi ra ngoài để tránh lỗi 403 Forbidden / chặn bot.
  static const Map<String, String> browserHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
    'Accept':
        'application/rss+xml, application/xml, text/xml, text/html, application/xhtml+xml, */*;q=0.9',
    'Accept-Language': 'en-US,en;q=0.9,vi;q=0.8',
  };

  /// Header chuẩn Reddit khuyến nghị để tránh bị chặn 403 / 429 khi đọc JSON công khai.
  static const Map<String, String> redditHeaders = {
    'User-Agent': 'android:com.appel.english:v1.0 (bilingual news reader)',
    'Accept': 'application/json',
  };

  // Danh sách các địa chỉ IP của server (hỗ trợ localhost, USB adb reverse, Android Emulator và Wi-Fi nội bộ)
  static final List<String> _candidateBaseUrls = [
    'http://localhost:3000/api',
    'http://10.0.2.2:3000/api',
    'http://172.16.0.88:3000/api',
  ];
  static const String _prefCustomBackendIpKey = 'user_custom_backend_ip';
  static const String _prefCustomArticlesKey = 'custom_translated_articles';
  static const String _prefDailyArticlesKey = 'cached_daily_articles';
  static const String _prefBookmarkedArticleIdsKey = 'bookmarked_article_ids';
  static const String _prefSavedFavoritesKey = 'user_favorite_articles';
  static const String _prefLastOpenedMapKey = 'article_last_opened_map';
  static const String _prefUnbookmarkedMapKey = 'article_unbookmarked_map';
  static const String _prefLastFetchTimestampKey = 'last_news_fetch_timestamp';
  static const String _prefRejectedUrlsKey = 'rejected_article_urls';

  static const Duration refreshCooldown = Duration(minutes: 30);
  static const int feedWindowDays = 5;
  static const int maxFeedArticles = 50;
  static const int maxCachedArticles = maxFeedArticles;
  static const int minOfflineFloor = 15;
  static const int unbookmarkGraceDays = 3;
  static const int maxTopUpPerRefresh = 15;
  static const Duration rejectedUrlTtl = Duration(hours: 24);
  static const int maxRejectedUrls = 200;

  String? _workingBaseUrl;
  DateTime? _lastFailedBackendCheckAt;
  List<Article> _cachedArticles = [];
  bool lastFetchSkippedByCooldown = false;
  int lastFetchMinutesAgo = 0;
  bool _hideBundledFallback = false;

  /// Cờ trạng thái hiển thị "Đang cập nhật tin mới..." trên giao diện
  final ValueNotifier<bool> isFetchingDaily = ValueNotifier<bool>(false);

  /// Notifier kích hoạt khi có danh sách bài báo mới cập nhật
  final ValueNotifier<int> articlesUpdateNotifier = ValueNotifier<int>(0);

  /// Thiết lập IP backend tùy chỉnh cho người dùng (nếu muốn kết nối máy tính qua Wi-Fi khác)
  Future<void> setCustomBackendIp(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    if (ip.trim().isEmpty) {
      await prefs.remove(_prefCustomBackendIpKey);
    } else {
      await prefs.setString(_prefCustomBackendIpKey, ip.trim());
    }
    _workingBaseUrl = null;
    _lastFailedBackendCheckAt = null;
  }

  /// Lấy IP backend tùy chỉnh đã lưu
  Future<String?> getCustomBackendIp() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_prefCustomBackendIpKey);
    } catch (_) {
      return null;
    }
  }

  /// Tự động dò tìm địa chỉ IP máy chủ đang phản hồi nhanh nhất (tối đa 2 giây, song song)
  /// hoặc trả về null ngay để chuyển sang chế độ Standalone trên thiết bị di động.
  Future<String?> getWorkingBaseUrl({
    Duration checkTimeout = const Duration(seconds: 2),
    bool forceProbe = false,
  }) async {
    if (!forceProbe &&
        _workingBaseUrl == null &&
        _lastFailedBackendCheckAt != null &&
        DateTime.now().difference(_lastFailedBackendCheckAt!) <
            const Duration(seconds: 45)) {
      return null;
    }

    Future<String?> probe(String base) async {
      try {
        final res = await http
            .get(Uri.parse('$base/health'), headers: browserHeaders)
            .timeout(checkTimeout);
        if (res.statusCode == 200) return base;
      } on TimeoutException catch (_) {
        // Bỏ qua ngay khi quá thời gian chờ
      } on SocketException catch (_) {
        // Bỏ qua khi không có mạng LAN / backend không chạy
      } on http.ClientException catch (_) {
        // Bỏ qua lỗi HTTP client
      } catch (_) {}
      return null;
    }

    if (_workingBaseUrl != null) {
      final quickCheck = await probe(_workingBaseUrl!);
      if (quickCheck != null) return quickCheck;
      _workingBaseUrl = null;
    }

    final customIp = await getCustomBackendIp();
    final candidates = <String>[];
    if (customIp != null && customIp.trim().isNotEmpty) {
      final raw = customIp.trim();
      final formatted = raw.startsWith('http') ? raw : 'http://$raw:3000/api';
      candidates.add(formatted);
    }
    candidates.addAll(_candidateBaseUrls);

    final results = await Future.wait(candidates.map(probe));
    for (final found in results) {
      if (found != null) {
        _workingBaseUrl = found;
        _lastFailedBackendCheckAt = null;
        return found;
      }
    }
    _lastFailedBackendCheckAt = DateTime.now();
    return null;
  }

  /// Lấy danh sách ID các bài báo đã được đánh dấu yêu thích
  Future<Set<String>> getBookmarkedArticleIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefBookmarkedArticleIdsKey) ?? [];
      return list.toSet();
    } catch (_) {
      return {};
    }
  }

  /// Lấy bản đồ ghi nhớ thời điểm mở bài báo cuối cùng {articleId: ISOString}
  Future<Map<String, String>> getLastOpenedMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefLastOpenedMapKey);
      if (raw != null && raw.isNotEmpty) {
        return Map<String, String>.from(jsonDecode(raw) as Map);
      }
    } catch (_) {}
    return {};
  }

  /// Lấy danh sách các bài báo yêu thích đã lưu vĩnh viễn
  Future<List<Article>> getSavedFavoriteArticles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefSavedFavoritesKey) ?? [];
      return list.map((s) => Article.fromJson(jsonDecode(s) as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Lấy bản đồ ghi nhớ thời điểm bỏ lưu bài báo {articleId: ISOString}
  Future<Map<String, String>> getUnbookmarkedMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefUnbookmarkedMapKey);
      if (raw != null && raw.isNotEmpty) {
        return Map<String, String>.from(jsonDecode(raw) as Map);
      }
    } catch (_) {}
    return {};
  }

  /// Kiểm tra bài báo có đang nằm trong 3 ngày ân hạn (Grace Period) sau khi bỏ bookmark hay không
  static bool isWithinUnbookmarkGracePeriod(Article art, {DateTime? now}) {
    if (art.isBookmarked) return false;
    if (art.unbookmarkedAt == null) return false;
    return (now ?? DateTime.now()).difference(art.unbookmarkedAt!) <
        const Duration(days: unbookmarkGraceDays);
  }

  /// Bật/Tắt trạng thái Lưu/Yêu thích một bài báo (Bookmark)
  /// - Khi lưu / lưu lại: bài báo được đưa vào Safe-Zone, xóa `unbookmarkedAt = null`, KHÔNG BAO GIỜ bị xóa tự động
  /// - Khi bỏ lưu: giữ nguyên bài báo trong feed kèm `unbookmarkedAt = now` (ân hạn 3 ngày trước khi áp dụng hạn 5 ngày)
  Future<bool> toggleBookmark(
    String articleId, {
    DateTime? nowOverride,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final bookmarkSet = await getBookmarkedArticleIds();
    final favorites = await getSavedFavoriteArticles();
    final dailyRawList = await _readRawDailyArticles(prefs);
    final customList = await getSavedCustomArticles();
    final unbookmarkedMap = await getUnbookmarkedMap();
    final bool willBeBookmarked = !bookmarkSet.contains(articleId);
    final DateTime actionTime = nowOverride ?? DateTime.now();

    Article? findArticle() {
      for (final source in [_cachedArticles, favorites, dailyRawList, customList]) {
        for (final item in source) {
          if (item.id == articleId) return item;
        }
      }
      return null;
    }

    final foundArt = findArticle();

    if (willBeBookmarked) {
      bookmarkSet.add(articleId);
      unbookmarkedMap.remove(articleId);

      if (foundArt != null) {
        final restored = foundArt.copyWith(
          isBookmarked: true,
          clearUnbookmarkedAt: true,
        );
        favorites.removeWhere((f) => f.id == articleId);
        favorites.insert(0, restored);

        final dIdx = dailyRawList.indexWhere((a) => a.id == articleId);
        if (dIdx != -1) {
          dailyRawList[dIdx] = restored;
        }
      }
    } else {
      bookmarkSet.remove(articleId);
      favorites.removeWhere((f) => f.id == articleId);
      unbookmarkedMap[articleId] = actionTime.toIso8601String();

      if (foundArt != null) {
        final unbookmarkedArt = foundArt.copyWith(
          isBookmarked: false,
          unbookmarkedAt: actionTime,
        );
        final dIdx = dailyRawList.indexWhere((a) => a.id == articleId);
        if (dIdx != -1) {
          dailyRawList[dIdx] = unbookmarkedArt;
        } else {
          // Đảm bảo bài vừa bỏ lưu luôn tồn tại trong daily cache suốt 3 ngày ân hạn
          dailyRawList.insert(0, unbookmarkedArt);
        }
      }
    }

    // Cập nhật SharedPreferences đồng bộ
    await prefs.setStringList(_prefBookmarkedArticleIdsKey, bookmarkSet.toList());
    await prefs.setStringList(
      _prefSavedFavoritesKey,
      favorites.map((a) => jsonEncode(a.toJson())).toList(),
    );
    await prefs.setString(_prefUnbookmarkedMapKey, jsonEncode(unbookmarkedMap));
    await prefs.setStringList(
      _prefDailyArticlesKey,
      dailyRawList.map((a) => jsonEncode(a.toJson())).toList(),
    );

    if (customList.any((c) => c.id == articleId)) {
      final updatedCustom = customList.map((c) {
        if (c.id != articleId) return c;
        return willBeBookmarked
            ? c.copyWith(isBookmarked: true, clearUnbookmarkedAt: true)
            : c.copyWith(isBookmarked: false, unbookmarkedAt: actionTime);
      }).toList();
      await prefs.setStringList(
        _prefCustomArticlesKey,
        updatedCustom.map((a) => jsonEncode(a.toJson())).toList(),
      );
    }

    // Cập nhật trạng thái in-memory _cachedArticles
    final idx = _cachedArticles.indexWhere((a) => a.id == articleId);
    if (idx != -1) {
      _cachedArticles[idx] = willBeBookmarked
          ? _cachedArticles[idx].copyWith(isBookmarked: true, clearUnbookmarkedAt: true)
          : _cachedArticles[idx].copyWith(isBookmarked: false, unbookmarkedAt: actionTime);
    } else if (!willBeBookmarked && foundArt != null) {
      _cachedArticles.add(
        foundArt.copyWith(isBookmarked: false, unbookmarkedAt: actionTime),
      );
    }

    articlesUpdateNotifier.value++;
    return willBeBookmarked;
  }

  Future<List<Article>> _readRawDailyArticles(SharedPreferences prefs) async {
    try {
      final stringList = prefs.getStringList(_prefDailyArticlesKey) ?? [];
      return stringList
          .map((s) => Article.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Ghi nhận thời điểm người dùng mở đọc một bài báo
  /// Dùng để reset đồng hồ vòng đời 3-5 ngày (người dùng còn tương tác thì không xóa)
  Future<void> markArticleOpened(String articleId) async {
    try {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      final openedMap = await getLastOpenedMap();
      openedMap[articleId] = now.toIso8601String();
      await prefs.setString(_prefLastOpenedMapKey, jsonEncode(openedMap));

      // Cập nhật in-memory
      final idx = _cachedArticles.indexWhere((a) => a.id == articleId);
      if (idx != -1) {
        _cachedArticles[idx] = _cachedArticles[idx].copyWith(lastOpenedAt: now);
      }

      // Cập nhật bài yêu thích nếu có
      final favorites = await getSavedFavoriteArticles();
      final favIdx = favorites.indexWhere((f) => f.id == articleId);
      if (favIdx != -1) {
        favorites[favIdx] = favorites[favIdx].copyWith(lastOpenedAt: now);
        await prefs.setStringList(
          _prefSavedFavoritesKey,
          favorites.map((a) => jsonEncode(a.toJson())).toList(),
        );
      }
    } catch (_) {}
  }

  /// Kiểm tra bài báo/ứng viên có nằm trong cửa sổ [windowDays] (mặc định 5 ngày) hay không.
  static bool isWithinFeedWindow(
    String? publishedAtRaw, {
    DateTime? now,
    int windowDays = feedWindowDays,
  }) {
    if (publishedAtRaw == null || publishedAtRaw.trim().isEmpty) return true;
    final parsed = Article.parseDateTimeFlexible(publishedAtRaw);
    if (parsed == null) return true;
    final age = (now ?? DateTime.now()).difference(parsed);
    return age <= Duration(days: windowDays);
  }

  static DateTime _resolvePublishedDate(Article art) {
    final pub = art.publicationDateTime;
    if (pub != null) return pub;
    final created = DateTime.tryParse(art.createdAt);
    if (created != null) return created;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Thuật toán dọn dẹp vòng đời 3 tầng (Unified 5-Day Sliding Window + Offline Safety Floor):
  /// - Tầng 1 (Immortal Bookmarks): Bài đang bookmark luôn được giữ, KHÔNG tính vào quota 50 bài.
  /// - Tầng 2 (3-Day Unbookmark Grace Period): Bài mới bỏ lưu trong < 3 ngày được bảo vệ tuyệt đối,
  ///   kể cả khi `publishedAt` đã quá 5 ngày.
  /// - Tầng 3 (Regular Feed 5-Day Expiry + 15-Article Offline Safety Floor):
  ///   + Bài `<= 5 ngày` giữ và cắt tối đa 50 bài (ưu tiên ngày mới nhất -> hotScore).
  ///   + Nếu offline (`!isOnline`) và số bài feed thường < 15, bù bằng bài mới nhất từ nhóm quá hạn
  ///     cho tới khi đạt `minOfflineFloor` (15) để không bao giờ trống màn hình.
  static List<Article> pruneArticlesLifecycle(
    List<Article> allArticles, {
    Set<String>? bookmarkedIds,
    DateTime? now,
    bool isOnline = true,
  }) {
    final currentNow = now ?? DateTime.now();
    final activeBookmarks = bookmarkedIds ?? const <String>{};
    const windowDuration = Duration(days: feedWindowDays);
    const graceDuration = Duration(days: unbookmarkGraceDays);

    final tier1Bookmarks = <Article>[];
    final tier2Grace = <Article>[];
    final validRecent = <Article>[];
    final expired = <Article>[];
    final seenIds = <String>{};

    for (final a in allArticles) {
      if (a.id.isNotEmpty && !seenIds.add(a.id)) continue;

      final isBookmarked = activeBookmarks.contains(a.id) || a.isBookmarked;
      if (isBookmarked) {
        tier1Bookmarks.add(a.copyWith(isBookmarked: true, clearUnbookmarkedAt: true));
        continue;
      }

      if (a.unbookmarkedAt != null &&
          currentNow.difference(a.unbookmarkedAt!) < graceDuration) {
        tier2Grace.add(a.copyWith(isBookmarked: false));
        continue;
      }

      final pubDate = _resolvePublishedDate(a);
      final age = currentNow.difference(pubDate);
      final normalized = a.copyWith(isBookmarked: false);
      if (age <= windowDuration) {
        validRecent.add(normalized);
      } else {
        expired.add(normalized);
      }
    }

    tier1Bookmarks.sort(compareArticlesByDateAndHot);
    tier2Grace.sort(compareArticlesByDateAndHot);
    validRecent.sort(compareArticlesByDateAndHot);

    final regularFeed = <Article>[...tier2Grace];
    if (regularFeed.length < maxFeedArticles) {
      final remainingCap = maxFeedArticles - regularFeed.length;
      regularFeed.addAll(validRecent.take(remainingCap));
    }

    // Offline Safety Floor: không bao giờ để màn hình < 15 bài khi mất mạng hoặc chưa cào được bài mới
    if (!isOnline && regularFeed.length < minOfflineFloor && expired.isNotEmpty) {
      expired.sort(compareArticlesByDateAndHot);
      final needed = minOfflineFloor - regularFeed.length;
      regularFeed.addAll(expired.take(needed));
    }

    regularFeed.sort(compareArticlesByDateAndHot);
    return [...tier1Bookmarks, ...regularFeed];
  }

  /// Alias tương thích ngược cho hàm dọn dẹp 50 bài.
  static List<Article> pruneArticlesForStorage(List<Article> allArticles) =>
      pruneArticlesLifecycle(allArticles);

  List<Article> _pruneArticlesList(
    List<Article> allArticles, {
    Set<String>? bookmarkedIds,
    bool isOnline = false,
  }) =>
      pruneArticlesLifecycle(
        allArticles,
        bookmarkedIds: bookmarkedIds,
        isOnline: isOnline,
      );

  /// Đọc danh sách URL từng bị Quality Gatekeeper từ chối trong vòng 24 giờ qua.
  Future<Map<String, int>> getActiveRejectedUrls({DateTime? nowOverride}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefRejectedUrlsKey);
      if (raw == null || raw.trim().isEmpty) return {};

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};

      final nowMs = (nowOverride ?? DateTime.now()).millisecondsSinceEpoch;
      final ttlMs = rejectedUrlTtl.inMilliseconds;
      final active = <String, int>{};
      bool changed = false;

      decoded.forEach((key, value) {
        final ts = (value as num?)?.toInt();
        if (ts != null && (nowMs - ts) < ttlMs) {
          active[key.toString()] = ts;
        } else {
          changed = true;
        }
      });

      if (changed) {
        await prefs.setString(_prefRejectedUrlsKey, jsonEncode(active));
      }
      return active;
    } catch (_) {
      return {};
    }
  }

  /// Ghi nhận các URL vừa bị từ chối vào cache 24h (giới hạn tối đa 200 URL gần nhất).
  Future<void> recordRejectedUrls(
    Iterable<String> rawUrls, {
    DateTime? nowOverride,
  }) async {
    final list = rawUrls.where((u) => u.trim().isNotEmpty).toList();
    if (list.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final active = await getActiveRejectedUrls(nowOverride: nowOverride);
      final nowMs = (nowOverride ?? DateTime.now()).millisecondsSinceEpoch;

      for (final rawUrl in list) {
        active[normalizeArticleUrl(rawUrl)] = nowMs;
      }

      if (active.length > maxRejectedUrls) {
        final sortedEntries = active.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final capped = Map<String, int>.fromEntries(sortedEntries.take(maxRejectedUrls));
        await prefs.setString(_prefRejectedUrlsKey, jsonEncode(capped));
      } else {
        await prefs.setString(_prefRejectedUrlsKey, jsonEncode(active));
      }
    } catch (_) {}
  }

  /// Lấy danh sách toàn bộ bài báo (Bao gồm bài tĩnh, bài daily cache, bài đã dịch và bài yêu thích)
  Future<List<Article>> getArticles({String? category, String? query}) async {
    List<Article> remoteArticles = [];

    // 1. Thử tải từ REST API server.js nếu có
    final baseUrl = await getWorkingBaseUrl();
    if (baseUrl != null) {
      try {
        final queryParams = <String, String>{};
        if (category != null && category != 'All' && category != 'Đã lưu' && category != 'Saved') {
          queryParams['category'] = category;
        }
        final uri = Uri.parse('$baseUrl/articles').replace(queryParameters: queryParams);
        final response = await http
            .get(uri, headers: browserHeaders)
            .timeout(const Duration(seconds: 4));

        if (response.statusCode == 200) {
          final List<dynamic> jsonList = jsonDecode(utf8.decode(response.bodyBytes));
          remoteArticles = jsonList.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
    }

    // 2. Lấy dữ liệu Daily Cache, Custom Articles và Danh mục bài yêu thích (Favorites)
    final dailyArticles = await getSavedDailyArticles();
    final customArticles = await getSavedCustomArticles();
    final favoriteArticles = await getSavedFavoriteArticles();
    final bookmarkIds = await getBookmarkedArticleIds();
    final lastOpenedMap = await getLastOpenedMap();
    final unbookmarkedMap = await getUnbookmarkedMap();

    // 3. Fallback ngoại tuyến (First Install / Cold Start): chỉ đọc từ `assets/data/articles.json` khi CHƯA có bài cào mới nào
    // (hoặc chưa bị ẩn trong lúc người dùng bấm "Tải lại")
    final bool isBundledSeedOnly =
        remoteArticles.isEmpty && dailyArticles.isEmpty && !_hideBundledFallback;
    if (isBundledSeedOnly) {
      try {
        final assetString = await rootBundle.loadString('assets/data/articles.json');
        final List<dynamic> jsonList = jsonDecode(assetString);
        remoteArticles = jsonList.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
      } catch (_) {
        remoteArticles = [];
      }
    }

    final allArticlesMap = <String, Article>{};

    for (final art in remoteArticles) {
      allArticlesMap[art.id] = art;
    }
    for (final art in dailyArticles) {
      allArticlesMap[art.id] = art;
    }
    for (final art in customArticles) {
      allArticlesMap[art.id] = art;
    }
    for (final art in favoriteArticles) {
      allArticlesMap[art.id] = art;
    }

    // Gắn thông tin Bookmark, LastOpened và UnbookmarkedAt vào từng bài báo
    final enrichedArticles = allArticlesMap.values.map((art) {
      final isB = bookmarkIds.contains(art.id) || art.isBookmarked;
      DateTime? opened = art.lastOpenedAt;
      if (lastOpenedMap.containsKey(art.id)) {
        opened = DateTime.tryParse(lastOpenedMap[art.id]!) ?? opened;
      }
      DateTime? unbookmarked = art.unbookmarkedAt;
      if (!isB && unbookmarkedMap.containsKey(art.id)) {
        unbookmarked = DateTime.tryParse(unbookmarkedMap[art.id]!) ?? unbookmarked;
      }
      return art.copyWith(
        isBookmarked: isB,
        lastOpenedAt: opened,
        unbookmarkedAt: isB ? null : unbookmarked,
        clearUnbookmarkedAt: isB,
      );
    }).toList();

    // 4. Áp dụng vòng đời 3 tầng:
    // - Nếu là lần đầu mở app chưa từng cào (dùng gói mồi articles.json): giữ tối đa 50 bài mồi + bookmarks
    // - Khi đã có bài cào daily: áp dụng đầy đủ cửa sổ 5 ngày + sàn an toàn offline 15 bài
    if (isBundledSeedOnly) {
      final bookmarked = enrichedArticles.where((a) => a.isBookmarked).toList()
        ..sort(compareArticlesByDateAndHot);
      final feed = enrichedArticles.where((a) => !a.isBookmarked).toList()
        ..sort(compareArticlesByDateAndHot);
      _cachedArticles = [...bookmarked, ...feed.take(maxFeedArticles)];
    } else {
      _cachedArticles = _pruneArticlesList(
        enrichedArticles,
        bookmarkedIds: bookmarkIds,
        isOnline: false,
      );
    }

    // Sắp xếp ưu tiên ngày mới nhất -> hotScore giảm dần
    _cachedArticles.sort(compareArticlesByDateAndHot);

    return _filterArticles(_cachedArticles, category, query);
  }

  /// Giải mã an toàn các ký tự mã hóa HTML thông dụng
  static String _unescapeHtml(String text) {
    if (text.isEmpty) return '';
    var result = text
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#8216;', "'")
        .replaceAll('&#8217;', "'")
        .replaceAll('&#8220;', '"')
        .replaceAll('&#8221;', '"')
        .replaceAll('&#8211;', '-')
        .replaceAll('&#8212;', '—')
        .replaceAll('&mdash;', '—')
        .replaceAll('&ndash;', '-')
        .replaceAll('&hellip;', '...');

    result = result.replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
      final code = int.tryParse(match.group(1) ?? '');
      if (code != null && code > 0) {
        return String.fromCharCode(code);
      }
      return match.group(0) ?? '';
    });

    return result;
  }

  /// Cào và cập nhật bài báo mới nhất trong ngày (Lazy + Cooldown 30 phút + Progressive Streaming)
  /// - Nếu mới cập nhật trong vòng 30 phút và [forceRefresh] == false (và cache không rỗng):
  ///   Bỏ qua cào mạng, trả về ngay danh sách cache và bật [lastFetchSkippedByCooldown] = true.
  Future<List<Article>> fetchDailyArticles({
    bool force = false,
    bool forceRefresh = false,
    void Function(List<Article> partialArticles, {required bool isFinal})? onBatchReady,
    Future<List<Article>> Function()? liveFetcherForTest,
  }) async {
    lastFetchSkippedByCooldown = false;
    lastFetchMinutesAgo = 0;

    final bool bypassCooldown = forceRefresh;
    if (!bypassCooldown) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final lastFetchMs = prefs.getInt(_prefLastFetchTimestampKey);
        final cached = await getSavedDailyArticles();
        if (lastFetchMs != null && cached.isNotEmpty) {
          final elapsed = DateTime.now()
              .difference(DateTime.fromMillisecondsSinceEpoch(lastFetchMs));
          if (elapsed < refreshCooldown) {
            lastFetchSkippedByCooldown = true;
            lastFetchMinutesAgo = elapsed.inMinutes < 0 ? 0 : elapsed.inMinutes;
            onBatchReady?.call(cached, isFinal: true);
            return cached;
          }
        }
      } catch (_) {}
    }

    isFetchingDaily.value = true;
    try {
      List<Article> fetchedArticles = [];

      if (liveFetcherForTest != null) {
        fetchedArticles = await liveFetcherForTest();
      } else {
        // 1. Thử cào qua REST API server.js nếu người dùng đang bật backend trên máy tính
        final baseUrl = await getWorkingBaseUrl(checkTimeout: const Duration(seconds: 2));
        if (baseUrl != null) {
          try {
            final uri = Uri.parse('$baseUrl/daily-articles${(force || forceRefresh) ? '?force=1' : ''}');
            final response = await http
                .get(uri, headers: browserHeaders)
                .timeout(const Duration(seconds: 10));

            if (response.statusCode == 200) {
              final List<dynamic> jsonList = jsonDecode(utf8.decode(response.bodyBytes));
              fetchedArticles = jsonList
                  .map((e) => Article.fromJson(e as Map<String, dynamic>))
                  .toList();
            }
          } on TimeoutException catch (_) {
            // Chuyển ngay sang cào RSS trực tiếp trên thiết bị
          } on SocketException catch (_) {
          } on http.ClientException catch (_) {
          } catch (_) {}
        }

        // 2. Chế độ Standalone Mobile: Tự động cào trực tiếp từ RSS & tin nóng trên thiết bị
        if (fetchedArticles.isEmpty) {
          fetchedArticles = await _fetchDailyArticlesClientSide(
            ignoreExistingCache: force || forceRefresh,
            onBatchReady: (batch, {required isFinal}) async {
              if (!isFinal && batch.isNotEmpty) {
                await saveDailyArticles(
                  batch,
                  replaceNonBookmarked: force || forceRefresh,
                  isOnlineRefresh: true,
                );
                _mergeIntoCachedArticles(batch, replaceNonBookmarked: force || forceRefresh);
                articlesUpdateNotifier.value++;
              }
              onBatchReady?.call(batch, isFinal: isFinal);
            },
          );
        } else {
          onBatchReady?.call(fetchedArticles, isFinal: true);
        }
      }

      if (fetchedArticles.isNotEmpty) {
        await saveDailyArticles(
          fetchedArticles,
          replaceNonBookmarked: force || forceRefresh,
          isOnlineRefresh: true,
        );
        _mergeIntoCachedArticles(fetchedArticles, replaceNonBookmarked: force || forceRefresh);

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt(
            _prefLastFetchTimestampKey,
            DateTime.now().millisecondsSinceEpoch,
          );
        } catch (_) {}

        // Bắn thông báo để UI cập nhật tự động
        articlesUpdateNotifier.value++;
      }
      return fetchedArticles;
    } catch (_) {
      // Im lặng bỏ qua lỗi khi offline
    } finally {
      isFetchingDaily.value = false;
    }
    return [];
  }

  void _mergeIntoCachedArticles(
    List<Article> incoming, {
    required bool replaceNonBookmarked,
  }) {
    final currentMap = <String, Article>{};
    for (final a in _cachedArticles) {
      if (!replaceNonBookmarked ||
          a.isBookmarked ||
          isWithinUnbookmarkGracePeriod(a)) {
        currentMap[a.id] = a;
      }
    }
    for (final a in incoming) {
      currentMap[a.id] = a;
    }
    _cachedArticles = currentMap.values.toList();
    _cachedArticles.sort(compareArticlesByDateAndHot);
  }

  /// Sắp xếp bài báo: luôn ưu tiên ngày xuất bản mới nhất (Hôm nay > Hôm qua > cũ hơn),
  /// sau đó trong cùng một ngày mới xếp theo Hot Score giảm dần và giờ xuất bản chi tiết.
  static int compareArticlesByDateAndHot(Article a, Article b) {
    final aLocal = a.sortDateTime.toLocal();
    final bLocal = b.sortDateTime.toLocal();
    final aDay = DateTime(aLocal.year, aLocal.month, aLocal.day);
    final bDay = DateTime(bLocal.year, bLocal.month, bLocal.day);
    final dayCmp = bDay.compareTo(aDay);
    if (dayCmp != 0) return dayCmp;

    final scoreCmp = b.hotScore.compareTo(a.hotScore);
    if (scoreCmp != 0) return scoreCmp;
    return bLocal.compareTo(aLocal);
  }

  static int _compareArticlesByHotAndDate(Article a, Article b) =>
      compareArticlesByDateAndHot(a, b);

  static const Set<String> _paywalledDomains = {
    'nytimes.com',
    'wsj.com',
    'bloomberg.com',
    'washingtonpost.com',
    'ft.com',
    'economist.com',
    'theathletic.com',
    'businessinsider.com',
    'thetimes.co.uk',
    'telegraph.co.uk',
    'newyorker.com',
    'wired.com',
    'barrons.com',
    'forbes.com',
  };

  static const Set<String> _nonArticleDomains = {
    'reddit.com',
    'redd.it',
    'i.redd.it',
    'v.redd.it',
    'youtube.com',
    'youtu.be',
    'twitter.com',
    'x.com',
    'tiktok.com',
    'instagram.com',
    'imgur.com',
    'github.com',
  };

  static const List<String> _blockedTitleMarkers = [
    'watch:',
    'video:',
    'listen:',
    'podcast:',
    'live updates',
    'live:',
    'in pictures',
    'photo gallery',
    'morning briefing',
    'quiz:',
    'crossword',
  ];

  static const List<String> _boilerplateMarkers = [
    'sign up for our newsletter',
    'all rights reserved',
    'subscribe to continue',
    'read more:',
    'follow us on',
    'cookies',
    'cookie policy',
    'javascript is disabled',
    'advertisement',
    'copyright',
    'terms of service',
  ];

  static final RegExp _hotTopicKeywordsRegex = RegExp(
    r'\b(ai|artificial intelligence|space|nasa|psychology|brain|climate|breakthrough|economy|startup|health|longevity|energy|robot|quantum|ocean|culture|future|study finds|scientists)\b',
    caseSensitive: false,
  );

  /// Kiểm tra URL thuộc tên miền thu phí (paywall), mạng xã hội hoặc tệp media không phải bài báo.
  static bool isPaywalledOrNonArticleUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return true;
    final host = uri.host.toLowerCase();

    bool matchesDomainSet(Set<String> domains) {
      for (final d in domains) {
        if (host == d || host.endsWith('.$d')) return true;
      }
      return false;
    }

    if (matchesDomainSet(_paywalledDomains) || matchesDomainSet(_nonArticleDomains)) {
      return true;
    }

    final lowerPath = uri.path.toLowerCase();
    const blockedExtensions = [
      '.pdf',
      '.jpg',
      '.jpeg',
      '.png',
      '.gif',
      '.webp',
      '.mp4',
      '.mp3',
      '.mov',
    ];
    return blockedExtensions.any(lowerPath.endsWith);
  }

  /// Kiểm tra tiêu đề dạng video, podcast, tường thuật trực tiếp hoặc ảnh phóng sự.
  static bool isLowQualityTitle(String title) {
    final lower = title.trim().toLowerCase();
    if (lower.isEmpty) return true;
    return _blockedTitleMarkers.any(lower.contains);
  }

  /// Chuẩn hóa URL để khử trùng lặp chính xác.
  static String normalizeArticleUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return rawUrl.trim().toLowerCase();
    final filteredParams = Map<String, String>.from(uri.queryParameters)
      ..removeWhere((k, _) {
        final lk = k.toLowerCase();
        return lk.startsWith('utm_') || lk == 'fbclid' || lk == 'gclid' || lk == 'ref';
      });
    final normalizedPath = uri.path.endsWith('/') && uri.path.length > 1
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return Uri(
      scheme: uri.scheme.toLowerCase(),
      host: uri.host.toLowerCase().replaceFirst('www.', ''),
      path: normalizedPath,
      queryParameters: filteredParams.isEmpty ? null : filteredParams,
    ).toString();
  }

  /// Chuẩn hóa tiêu đề để khử trùng lặp giữa nhiều nguồn tin.
  static String normalizeArticleTitle(String rawTitle) {
    return rawTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Tính điểm độ hấp dẫn (Hot Score) kết hợp độ viral, độ dài lý tưởng, chủ đề, ảnh và độ mới.
  static int calculateHotScore({
    required String originType, // 'reddit' | 'hn' | 'rss'
    required int viralScore,
    required int wordCount,
    required String title,
    required bool hasValidImage,
    DateTime? publishedAt,
    bool isTopRssFeatured = false,
  }) {
    int score = 0;

    // 1. Điểm tương tác viral (0 - 55)
    if ((originType == 'reddit' && viralScore >= 2000) ||
        (originType == 'hn' && viralScore >= 300)) {
      score += 55;
    } else if ((originType == 'reddit' && viralScore >= 800) ||
        (originType == 'hn' && viralScore >= 150)) {
      score += 40;
    } else if ((originType == 'reddit' && viralScore >= 300) ||
        (originType == 'hn' && viralScore >= 100)) {
      score += 25;
    } else if (originType == 'rss' && isTopRssFeatured) {
      score += 20;
    }

    // 2. Điểm độ dài lý tưởng cho người học song ngữ (0 - 25)
    if (wordCount >= 450 && wordCount <= 1200) {
      score += 25;
    } else if (wordCount >= 1201 && wordCount <= 2200) {
      score += 15;
    } else if (wordCount >= 250 && wordCount < 450) {
      score += 5;
    }

    // 3. Điểm từ khóa chủ đề hấp dẫn (+15)
    if (_hotTopicKeywordsRegex.hasMatch(title)) {
      score += 15;
    }

    // 4. Điểm ảnh bìa & độ mới (0 - 15; trừ điểm nhẹ nếu thiếu ảnh hợp lệ)
    if (hasValidImage) {
      score += 10;
    } else {
      score -= 10;
    }

    if (publishedAt != null) {
      final age = DateTime.now().difference(publishedAt.toLocal());
      if (age.inHours <= 24) {
        score += 5;
      } else if (age.inHours <= 48) {
        score += 2;
      }
    }

    return score < 0 ? 0 : score;
  }

  static String? _extractMetaContent(String html, List<String> keys) {
    final metaTags = RegExp(r'<meta\b[^>]*>', caseSensitive: false).allMatches(html);
    for (final tagMatch in metaTags) {
      final tag = tagMatch.group(0) ?? '';
      final propMatch = RegExp(
        r'''(?:property|name)\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(tag);
      final propVal = (propMatch?.group(1) ?? '').trim().toLowerCase();
      if (!keys.contains(propVal)) continue;

      final contentMatch = RegExp(
        r'''content\s*=\s*(?:"([^"]*)"|'([^']*)')''',
        caseSensitive: false,
      ).firstMatch(tag);
      final contentVal = (contentMatch?.group(1) ?? contentMatch?.group(2) ?? '').trim();
      if (contentVal.isNotEmpty) return _unescapeHtml(contentVal).trim();
    }
    return null;
  }

  static const List<String> _junkImageTokens = [
    'logo',
    'avatar',
    'icon',
    'favicon',
    'placeholder',
    'default_image',
    'blank.gif',
    'pixel',
    '1x1',
    'spacer',
  ];

  /// Kiểm tra URL ảnh có phải ảnh rác (SVG, ICO, tracking pixel, logo/avatar/favicon...) hay không.
  static bool isJunkImageUrl(String rawUrl) {
    final lower = rawUrl.trim().toLowerCase();
    if (lower.isEmpty) return true;
    if (lower.startsWith('data:image/') || lower.startsWith('data:')) return true;
    if (lower.contains('images.unsplash.com/photo-1585829365295')) return true;

    final uri = Uri.tryParse(lower);
    final pathOnly = uri?.path ?? lower;
    if (pathOnly.endsWith('.svg') || pathOnly.endsWith('.ico')) return true;

    for (final token in _junkImageTokens) {
      if (lower.contains(token)) return true;
    }
    return false;
  }

  /// Chuẩn hóa URL ảnh: giải mã HTML entity, xử lý `//...`, đường dẫn tương đối `/...` và lọc ảnh rác.
  static String? normalizeImageUrl(String? rawUrl, {String? baseUrl}) {
    if (rawUrl == null) return null;
    var cleaned = _unescapeHtml(rawUrl)
        .replaceAll('&#38;', '&')
        .trim();
    if (cleaned.startsWith('"') || cleaned.startsWith("'")) {
      cleaned = cleaned.substring(1);
    }
    if (cleaned.endsWith('"') || cleaned.endsWith("'")) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    cleaned = cleaned.trim();
    if (cleaned.isEmpty || cleaned.startsWith('data:')) return null;

    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    } else if (!cleaned.startsWith('http://') && !cleaned.startsWith('https://')) {
      final baseUri = baseUrl != null ? Uri.tryParse(baseUrl.trim()) : null;
      if (baseUri == null || !baseUri.hasScheme || baseUri.host.isEmpty) {
        return null;
      }
      try {
        cleaned = baseUri.resolve(cleaned).toString();
      } catch (_) {
        return null;
      }
    }

    if (!cleaned.startsWith('http://') && !cleaned.startsWith('https://')) {
      return null;
    }
    if (isJunkImageUrl(cleaned)) return null;
    return cleaned;
  }

  static String? _extractAttr(String tag, String attrName) {
    final match = RegExp(
      '''$attrName\\s*=\\s*(?:"([^"]*)"|'([^']*)')''',
      caseSensitive: false,
    ).firstMatch(tag);
    if (match == null) return null;
    return (match.group(1) ?? match.group(2) ?? '').trim();
  }

  static String? _extractHighestWidthFromSrcset(String? srcset, {String? baseUrl}) {
    if (srcset == null || srcset.trim().isEmpty) return null;
    String? bestUrl;
    int bestWidth = -1;
    for (final part in srcset.split(',')) {
      final tokens = part.trim().split(RegExp(r'\s+'));
      if (tokens.isEmpty || tokens.first.isEmpty) continue;
      final candidate = normalizeImageUrl(tokens.first, baseUrl: baseUrl);
      if (candidate == null) continue;
      int w = 0;
      if (tokens.length > 1) {
        final wMatch = RegExp(r'(\d+)w', caseSensitive: false).firstMatch(tokens[1]);
        if (wMatch != null) {
          w = int.tryParse(wMatch.group(1) ?? '0') ?? 0;
        }
      }
      if (bestUrl == null || w > bestWidth) {
        bestWidth = w;
        bestUrl = candidate;
      }
    }
    return bestUrl;
  }

  static String? _extractImageFromJsonLdNode(dynamic node, {String? baseUrl}) {
    if (node == null) return null;
    if (node is String) {
      return normalizeImageUrl(node, baseUrl: baseUrl);
    }
    if (node is List) {
      for (final item in node) {
        final found = _extractImageFromJsonLdNode(item, baseUrl: baseUrl);
        if (found != null) return found;
      }
      return null;
    }
    if (node is Map) {
      if (node.containsKey('image')) {
        final imgFound = _extractImageFromJsonLdNode(node['image'], baseUrl: baseUrl);
        if (imgFound != null) return imgFound;
      }
      if (node.containsKey('url') && node['@type']?.toString().toLowerCase().contains('image') == true) {
        final urlFound = normalizeImageUrl(node['url']?.toString(), baseUrl: baseUrl);
        if (urlFound != null) return urlFound;
      }
      if (node.containsKey('url') && !node.containsKey('@type')) {
        final urlFound = normalizeImageUrl(node['url']?.toString(), baseUrl: baseUrl);
        if (urlFound != null) return urlFound;
      }
      if (node['@graph'] is List) {
        for (final g in (node['@graph'] as List)) {
          final found = _extractImageFromJsonLdNode(g, baseUrl: baseUrl);
          if (found != null) return found;
        }
      }
    }
    return null;
  }

  /// Trích xuất URL ảnh bìa chất lượng cao theo thứ tự ưu tiên đa tầng:
  /// 1. Reddit JSON `preview.images[0].source.url` (giải mã `&amp;`) & `thumbnail`
  /// 2. RSS/Atom `<media:content>` (chọn `width` lớn nhất), `<media:thumbnail>`, `<enclosure>`, `<img>`
  /// 3. HTML `<meta og:image / og:image:secure_url / twitter:image>`, `<link rel="image_src">`, JSON-LD `"image"`, hero `<img>`
  /// 4. `fallbackImageUrl`
  static String extractBestImageUrl({
    String? html,
    String? rssItemXml,
    Map<String, dynamic>? redditPostData,
    String? baseUrl,
    String? fallbackImageUrl,
  }) {
    // 1. Reddit JSON preview -> thumbnail
    if (redditPostData != null) {
      final preview = redditPostData['preview'];
      if (preview is Map && preview['images'] is List && (preview['images'] as List).isNotEmpty) {
        final firstImg = (preview['images'] as List).first;
        if (firstImg is Map && firstImg['source'] is Map) {
          final rawSource = firstImg['source']['url']?.toString();
          final norm = normalizeImageUrl(rawSource, baseUrl: baseUrl);
          if (norm != null) return norm;
        }
      }
      final rawThumb = (redditPostData['thumbnail'] ?? '').toString().trim();
      final lowerThumb = rawThumb.toLowerCase();
      if (rawThumb.startsWith('http') &&
          lowerThumb != 'self' &&
          lowerThumb != 'default' &&
          lowerThumb != 'nsfw' &&
          lowerThumb != 'spoiler' &&
          lowerThumb != 'image') {
        final normThumb = normalizeImageUrl(rawThumb, baseUrl: baseUrl);
        if (normThumb != null) return normThumb;
      }
    }

    // 2. RSS / Atom Media Tags
    if (rssItemXml != null && rssItemXml.isNotEmpty) {
      // 2a. <media:content ...> - chọn width lớn nhất
      final mediaContents = RegExp(r'<media:content\b[^>]*>', caseSensitive: false).allMatches(rssItemXml);
      String? bestMediaUrl;
      int bestMediaWidth = -1;
      for (final m in mediaContents) {
        final tag = m.group(0) ?? '';
        final rawUrl = _extractAttr(tag, 'url');
        final norm = normalizeImageUrl(rawUrl, baseUrl: baseUrl);
        if (norm == null) continue;
        final w = int.tryParse(_extractAttr(tag, 'width') ?? '') ?? 0;
        if (bestMediaUrl == null || w > bestMediaWidth) {
          bestMediaWidth = w;
          bestMediaUrl = norm;
        }
      }
      if (bestMediaUrl != null) return bestMediaUrl;

      // 2b. <media:thumbnail ...>
      for (final m in RegExp(r'<media:thumbnail\b[^>]*>', caseSensitive: false).allMatches(rssItemXml)) {
        final norm = normalizeImageUrl(_extractAttr(m.group(0) ?? '', 'url'), baseUrl: baseUrl);
        if (norm != null) return norm;
      }

      // 2c. <enclosure ...>
      for (final m in RegExp(r'<enclosure\b[^>]*>', caseSensitive: false).allMatches(rssItemXml)) {
        final tag = m.group(0) ?? '';
        final type = (_extractAttr(tag, 'type') ?? '').toLowerCase();
        final rawUrl = _extractAttr(tag, 'url');
        if (type.isEmpty || type.startsWith('image/')) {
          final norm = normalizeImageUrl(rawUrl, baseUrl: baseUrl);
          if (norm != null) return norm;
        }
      }

      // 2d. <img> bên trong <content:encoded> hoặc <description>
      final unescapedXml = _unescapeHtml(rssItemXml);
      for (final m in RegExp(r'<img\b[^>]*>', caseSensitive: false).allMatches(unescapedXml)) {
        final tag = m.group(0) ?? '';
        final candidate = normalizeImageUrl(
          _extractAttr(tag, 'data-src') ?? _extractAttr(tag, 'src'),
          baseUrl: baseUrl,
        );
        if (candidate != null) return candidate;
      }
    }

    // 3. HTML Meta, Link, JSON-LD & Hero <img>
    if (html != null && html.isNotEmpty) {
      // 3a. Meta tags (ưu tiên og:image, og:image:secure_url, og:image:url, twitter:image, twitter:image:src)
      const metaKeys = [
        'og:image:secure_url',
        'og:image',
        'og:image:url',
        'twitter:image',
        'twitter:image:src',
      ];
      for (final key in metaKeys) {
        final rawMeta = _extractMetaContent(html, [key]);
        final norm = normalizeImageUrl(rawMeta, baseUrl: baseUrl);
        if (norm != null) return norm;
      }

      // 3b. <link rel="image_src" href="...">
      for (final m in RegExp(r'<link\b[^>]*>', caseSensitive: false).allMatches(html)) {
        final tag = m.group(0) ?? '';
        final rel = (_extractAttr(tag, 'rel') ?? '').toLowerCase();
        if (rel == 'image_src') {
          final norm = normalizeImageUrl(_extractAttr(tag, 'href'), baseUrl: baseUrl);
          if (norm != null) return norm;
        }
      }

      // 3c. JSON-LD <script type="application/ld+json">
      final ldMatches = RegExp(
        r'''<script\b[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
        caseSensitive: false,
      ).allMatches(html);
      for (final m in ldMatches) {
        final rawJson = (m.group(1) ?? '').trim();
        if (rawJson.isEmpty) continue;
        try {
          final decoded = jsonDecode(rawJson);
          final found = _extractImageFromJsonLdNode(decoded, baseUrl: baseUrl);
          if (found != null) return found;
        } catch (_) {}
      }

      // 3d. Fallback hero <img> bên trong <article> hoặc <main>
      final heroScope = _selectMainContentContainer(html);
      for (final m in RegExp(r'<img\b[^>]*>', caseSensitive: false).allMatches(heroScope)) {
        final tag = m.group(0) ?? '';
        final candidates = [
          normalizeImageUrl(_extractAttr(tag, 'data-src'), baseUrl: baseUrl),
          normalizeImageUrl(_extractAttr(tag, 'data-lazy-src'), baseUrl: baseUrl),
          normalizeImageUrl(_extractAttr(tag, 'data-original'), baseUrl: baseUrl),
          _extractHighestWidthFromSrcset(_extractAttr(tag, 'srcset'), baseUrl: baseUrl),
          normalizeImageUrl(_extractAttr(tag, 'src'), baseUrl: baseUrl),
        ];
        for (final c in candidates) {
          if (c != null) return c;
        }
      }
    }

    // 4. Fallback URL
    final normFallback = normalizeImageUrl(fallbackImageUrl, baseUrl: baseUrl);
    if (normFallback != null) return normFallback;

    return '';
  }

  static String _extractTagContainer(String html, RegExp startPattern, String tagName) {
    final startMatch = startPattern.firstMatch(html);
    if (startMatch == null) return '';

    final startIdx = startMatch.start;
    final openTagRegex = RegExp('<$tagName\\b[^>]*>', caseSensitive: false);
    final closeTagRegex = RegExp('</$tagName>', caseSensitive: false);
    final tokenRegex = RegExp('</?$tagName\\b[^>]*>', caseSensitive: false);

    int depth = 0;
    for (final m in tokenRegex.allMatches(html, startIdx)) {
      final token = m.group(0) ?? '';
      if (closeTagRegex.hasMatch(token)) {
        depth--;
        if (depth == 0) {
          return html.substring(startIdx, m.end);
        }
      } else if (openTagRegex.hasMatch(token)) {
        depth++;
      }
    }
    return html.substring(startIdx);
  }

  static String _selectMainContentContainer(String html) {
    // 1. <article>
    final articleChunk = _extractTagContainer(
      html,
      RegExp(r'<article\b[^>]*>', caseSensitive: false),
      'article',
    );
    if (articleChunk.isNotEmpty) return articleChunk;

    // 2. [itemprop="articleBody"]
    final itempropMatch = RegExp(
      r'''<([a-z0-9]+)\b[^>]*itemprop\s*=\s*["']articleBody["'][^>]*>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (itempropMatch != null) {
      final tag = itempropMatch.group(1)!.toLowerCase();
      final bodyChunk = _extractTagContainer(
        html,
        RegExp(
          '''<$tag\\b[^>]*itemprop\\s*=\\s*["']articleBody["'][^>]*>''',
          caseSensitive: false,
        ),
        tag,
      );
      if (bodyChunk.isNotEmpty) return bodyChunk;
    }

    // 3. .article-body or .content__article-body
    final classMatch = RegExp(
      r'''<([a-z0-9]+)\b[^>]*class\s*=\s*["'][^"']*(?:article-body|content__article-body)[^"']*["'][^>]*>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (classMatch != null) {
      final tag = classMatch.group(1)!.toLowerCase();
      final chunk = _extractTagContainer(
        html,
        RegExp(
          '''<$tag\\b[^>]*class\\s*=\\s*["'][^"']*(?:article-body|content__article-body)[^"']*["'][^>]*>''',
          caseSensitive: false,
        ),
        tag,
      );
      if (chunk.isNotEmpty) return chunk;
    }

    // 4. <main>
    final mainChunk = _extractTagContainer(
      html,
      RegExp(r'<main\b[^>]*>', caseSensitive: false),
      'main',
    );
    if (mainChunk.isNotEmpty) return mainChunk;

    // 5. Fallback <body> hoặc toàn bộ HTML
    final bodyChunk = _extractTagContainer(
      html,
      RegExp(r'<body\b[^>]*>', caseSensitive: false),
      'body',
    );
    return bodyChunk.isNotEmpty ? bodyChunk : html;
  }

  /// Hàm thuần (pure static) trích xuất nội dung bài báo, ảnh bìa, số từ & số đoạn văn từ HTML.
  /// Có thể chạy trực tiếp trong `Isolate.run(...)` để giữ UI mượt 60fps.
  static Map<String, dynamic> extractArticleContentPure(
    String html, {
    String? baseUrl,
    String? fallbackImageUrl,
  }) {
    if (html.trim().isEmpty) {
      final normFallback = normalizeImageUrl(fallbackImageUrl, baseUrl: baseUrl) ?? '';
      return {
        'contentEn': '',
        'imageUrl': normFallback,
        'hasValidImage': normFallback.isNotEmpty,
        'wordCount': 0,
        'paragraphCount': 0,
      };
    }

    // 1. Trích xuất ảnh bìa đa tầng (og:image, twitter:image, link image_src, JSON-LD, hero img, fallback)
    final imageUrl = extractBestImageUrl(
      html: html,
      baseUrl: baseUrl,
      fallbackImageUrl: fallbackImageUrl,
    );
    final bool hasValidImage = imageUrl.isNotEmpty;

    // 2. Chọn vùng nội dung chính ưu tiên theo ngữ nghĩa
    final container = _selectMainContentContainer(html);

    // 3. Loại bỏ các khối nhiễu trước khi tách <p>
    final cleaned = container
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<nav\b[^>]*>[\s\S]*?</nav>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<header\b[^>]*>[\s\S]*?</header>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<footer\b[^>]*>[\s\S]*?</footer>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<aside\b[^>]*>[\s\S]*?</aside>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<figcaption\b[^>]*>[\s\S]*?</figcaption>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<form\b[^>]*>[\s\S]*?</form>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

    final pMatches = RegExp(r'<p\b[^>]*>([\s\S]*?)</p>', caseSensitive: false).allMatches(cleaned);
    final paragraphs = <String>[];
    final seenParagraphs = <String>{};

    for (final m in pMatches) {
      final rawInner = m.group(1) ?? '';
      final text = _unescapeHtml(rawInner.replaceAll(RegExp(r'<[^>]+>'), ' '))
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (text.length < 40) continue;
      final lower = text.toLowerCase();
      if (_boilerplateMarkers.any(lower.contains)) continue;

      if (seenParagraphs.add(lower)) {
        paragraphs.add(text);
      }
    }

    final selectedParagraphs = paragraphs.take(18).toList();
    final contentEn = selectedParagraphs.join('\n\n');
    final wordCount =
        contentEn.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

    return {
      'contentEn': contentEn,
      'imageUrl': imageUrl,
      'hasValidImage': hasValidImage,
      'wordCount': wordCount,
      'paragraphCount': selectedParagraphs.length,
    };
  }

  /// Trích xuất toàn văn nội dung bài báo, ảnh bìa, số từ & số đoạn văn từ HTML.
  Map<String, dynamic> extractArticleContentFromHtml(
    String html, {
    String? baseUrl,
    String? fallbackImageUrl,
  }) {
    return extractArticleContentPure(
      html,
      baseUrl: baseUrl,
      fallbackImageUrl: fallbackImageUrl,
    );
  }

  /// Tách các đoạn văn sạch từ đoạn HTML nhúng sẵn trong RSS (`<content:encoded>` / `<description>`).
  static Map<String, dynamic> extractCleanParagraphsFromHtmlFragment(String rawHtml) {
    if (rawHtml.trim().isEmpty) {
      return {'contentEn': '', 'wordCount': 0, 'paragraphCount': 0};
    }
    var unescaped = _unescapeHtml(rawHtml);
    unescaped = unescaped
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<figure\b[^>]*>[\s\S]*?</figure>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<figcaption\b[^>]*>[\s\S]*?</figcaption>', caseSensitive: false), '')
        .replaceAll(RegExp(r'</(?:p|div|li|blockquote|h[1-6])>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');

    final rawLines = unescaped.split(RegExp(r'\n\s*\n'));
    final paragraphs = <String>[];
    final seen = <String>{};
    for (final line in rawLines) {
      final clean = line.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.length < 40) continue;
      final lower = clean.toLowerCase();
      if (_boilerplateMarkers.any(lower.contains)) continue;
      if (seen.add(lower)) {
        paragraphs.add(clean);
      }
    }

    final selected = paragraphs.take(18).toList();
    final contentEn = selected.join('\n\n');
    final wordCount = contentEn.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return {
      'contentEn': contentEn,
      'wordCount': wordCount,
      'paragraphCount': selected.length,
    };
  }

  static String _classifyTopicCategory(
    String title, {
    required String defaultCategory,
  }) {
    final titleLower = title.toLowerCase();
    if (RegExp(r'\b(ai|tech|software|apple|google|nvidia|chip|cyber|startup|app|robot|quantum)\b')
        .hasMatch(titleLower)) {
      return 'Technology';
    }
    if (RegExp(r'\b(science|space|nasa|climate|planet|physics|study|scientists|biology|research)\b')
        .hasMatch(titleLower)) {
      return 'Science';
    }
    if (RegExp(r'\b(economy|market|bank|business|trade|finance|stock|inflation)\b')
        .hasMatch(titleLower)) {
      return 'Business';
    }
    if (RegExp(r'\b(health|lifestyle|travel|longevity|culture|psychology|brain|food)\b')
        .hasMatch(titleLower)) {
      return 'Lifestyle';
    }
    return defaultCategory;
  }

  static String _stableRssId(String link) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < link.length; i++) {
      hash ^= link.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return 'rss_$hash';
  }

  /// Phân tích XML từ kênh RSS (`<item>`) hoặc Atom (`<entry>`) thành danh sách bài báo thô.
  List<Article> parseRssFeedXml(
    String xml, {
    required String sourceName,
    required String defaultCategory,
    int maxItems = 5,
  }) {
    if (xml.trim().isEmpty) return const [];

    final rssMatches = RegExp(
      r'<item(?:\s[^>]*)?>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xml).toList();
    final matches = rssMatches.isNotEmpty
        ? rssMatches
        : RegExp(
            r'<entry(?:\s[^>]*)?>([\s\S]*?)</entry>',
            caseSensitive: false,
          ).allMatches(xml).toList();

    final parsed = <Article>[];
    for (final itemMatch in matches) {
      if (parsed.length >= maxItems) break;
      final itemXml = itemMatch.group(1) ?? '';

      // Trích xuất liên kết (<link>text</link> hoặc Atom <link href="..."/>)
      String link = '';
      final linkMatch = RegExp(
        r'<link[^>]*>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</link>',
        caseSensitive: false,
      ).firstMatch(itemXml);
      if (linkMatch != null) {
        link = (linkMatch.group(1) ?? '').trim();
      }
      if (link.isEmpty || !link.startsWith('http')) {
        final atomHrefMatch = RegExp(
          r'''<link[^>]+href=["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(itemXml);
        if (atomHrefMatch != null) {
          link = (atomHrefMatch.group(1) ?? '').trim();
        }
      }
      if (link.isEmpty || !link.startsWith('http')) continue;

      // Trích xuất tiêu đề
      final titleMatch = RegExp(
        r'<title[^>]*>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</title>',
        caseSensitive: false,
      ).firstMatch(itemXml);
      final rawTitle = (titleMatch?.group(1) ?? '').trim();
      final titleEn = _unescapeHtml(rawTitle.replaceAll(RegExp(r'<[^>]+>'), '')).trim();
      if (titleEn.isEmpty) continue;
      final titleLowerCheck = titleEn.toLowerCase();
      if (titleLowerCheck.contains('promo code') ||
          titleLowerCheck.contains('discount code') ||
          titleLowerCheck.contains('coupon code')) {
        continue;
      }

      // Ưu tiên <content:encoded> (full-text RSS) trước <description>/<summary>/<content>
      final contentEncodedMatch = RegExp(
        r'<content:encoded(?:\s[^>]*)?>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</content:encoded>',
        caseSensitive: false,
      ).firstMatch(itemXml);
      final descMatch = RegExp(
        r'<(?:description|summary|content)(?:\s[^>]*)?>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</(?:description|summary|content)>',
        caseSensitive: false,
      ).firstMatch(itemXml);
      final rawEncoded = contentEncodedMatch?.group(1) ?? '';
      final rawDesc = descMatch?.group(1) ?? '';
      final preferredRawBody = rawEncoded.trim().length > rawDesc.trim().length ? rawEncoded : rawDesc;

      // Tìm ảnh đại diện đa tầng từ RSS/Atom tags
      final imgUrl = extractBestImageUrl(rssItemXml: itemXml, baseUrl: link);

      // Tách đoạn văn sạch giữ nguyên phân đoạn (\n\n) để kiểm tra Fast-Path (>= 250 từ & >= 4 đoạn)
      final extractedRss = extractCleanParagraphsFromHtmlFragment(preferredRawBody);
      String contentEn = extractedRss['contentEn'] as String;
      if (contentEn.isEmpty) {
        final unescapedDesc = _unescapeHtml(preferredRawBody);
        final cleanDesc = unescapedDesc
            .replaceAll(RegExp(r'<[^>]+>'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        contentEn = cleanDesc.isNotEmpty ? cleanDesc : titleEn;
      }

      // Trích xuất ngày xuất bản
      final pubDateMatch = RegExp(
        r'<(?:pubDate|published|updated)(?:\s[^>]*)?>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</(?:pubDate|published|updated)>',
        caseSensitive: false,
      ).firstMatch(itemXml);
      final pubDate = (pubDateMatch?.group(1) ?? '').trim();
      final resolvedDate = pubDate.isNotEmpty ? pubDate : DateTime.now().toIso8601String();

      // Phân loại danh mục phù hợp
      final category = _classifyTopicCategory(titleEn, defaultCategory: defaultCategory);

      parsed.add(
        Article(
          id: _stableRssId(link),
          titleEn: titleEn,
          titleVi: '',
          category: category,
          imageUrl: imgUrl,
          sourceUrl: link,
          sourceName: sourceName,
          contentEn: contentEn,
          contentVi: '',
          highlightWords: const [],
          createdAt: DateTime.now().toIso8601String(),
          publishedAt: resolvedDate,
          isNew: true,
        ),
      );
    }
    return parsed;
  }

  Future<List<_NewsCandidate>> _fetchRedditHotCandidates(
    String subreddit,
    String defaultCategory,
    int limit,
  ) async {
    final url = 'https://www.reddit.com/r/$subreddit/hot.json?limit=$limit';
    try {
      final res = await http
          .get(Uri.parse(url), headers: redditHeaders)
          .timeout(const Duration(seconds: 7));
      if (res.statusCode != 200) {
        debugPrint('[Trending] Reddit r/$subreddit trả về mã ${res.statusCode}');
        return const [];
      }

      final decoded = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (decoded is! Map<String, dynamic>) return const [];
      final data = decoded['data'] as Map<String, dynamic>?;
      final children = data?['children'] as List<dynamic>? ?? const [];

      final candidates = <_NewsCandidate>[];
      for (final child in children) {
        if (child is! Map<String, dynamic>) continue;
        final post = child['data'] as Map<String, dynamic>?;
        if (post == null) continue;

        final bool isSelf = post['is_self'] == true;
        final bool stickied = post['stickied'] == true;
        final int score = (post['score'] as num?)?.toInt() ?? 0;
        final int comments = (post['num_comments'] as num?)?.toInt() ?? 0;
        final String postUrl = (post['url_overridden_by_dest'] ?? post['url'] ?? '').toString().trim();
        final String title = _unescapeHtml((post['title'] ?? '').toString()).trim();

        if (isSelf || stickied || score < 300 || postUrl.isEmpty || title.isEmpty) {
          continue;
        }

        final createdUtc = (post['created_utc'] as num?)?.toDouble();
        final publishedIso = createdUtc != null
            ? DateTime.fromMillisecondsSinceEpoch((createdUtc * 1000).round(), isUtc: true)
                .toIso8601String()
            : DateTime.now().toIso8601String();

        final thumb = extractBestImageUrl(redditPostData: post, baseUrl: postUrl);

        final domain = (post['domain'] ?? '').toString().trim();
        candidates.add(
          _NewsCandidate(
            titleEn: title,
            url: postUrl,
            sourceName: domain.isNotEmpty ? domain.replaceFirst('www.', '') : 'Reddit',
            category: _classifyTopicCategory(title, defaultCategory: defaultCategory),
            publishedAt: publishedIso,
            fallbackImageUrl: thumb,
            originType: 'reddit',
            viralScore: score,
            commentCount: comments,
          ),
        );
      }

      candidates.sort((a, b) => b.viralScore.compareTo(a.viralScore));
      return candidates;
    } on TimeoutException catch (_) {
      debugPrint('[Trending] Quá thời gian chờ Reddit r/$subreddit (7s)');
    } on SocketException catch (err) {
      debugPrint('[Trending] Lỗi mạng Reddit r/$subreddit: $err');
    } on http.ClientException catch (err) {
      debugPrint('[Trending] Lỗi HTTP Reddit r/$subreddit: $err');
    } catch (err) {
      debugPrint('[Trending] Lỗi Reddit r/$subreddit: $err');
    }
    return const [];
  }

  /// Phân tích JSON trả về từ Algolia Hacker News API (`/api/v1/search?tags=front_page`).
  static List<Map<String, dynamic>> parseAlgoliaHnHits(Map<String, dynamic> decoded) {
    final hits = decoded['hits'];
    if (hits is! List) return const [];

    final parsed = <Map<String, dynamic>>[];
    for (final raw in hits) {
      if (raw is! Map) continue;
      final title = _unescapeHtml((raw['title'] ?? '').toString()).trim();
      final url = (raw['url'] ?? '').toString().trim();
      final points = (raw['points'] as num?)?.toInt() ?? 0;
      final comments = (raw['num_comments'] as num?)?.toInt() ?? 0;
      final createdAt = (raw['created_at'] ?? '').toString().trim();

      if (title.isEmpty || url.isEmpty || !url.startsWith('http') || points < 80) {
        continue;
      }
      if (isPaywalledOrNonArticleUrl(url)) continue;

      final host = Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? 'Hacker News';
      parsed.add({
        'title': title,
        'url': url,
        'points': points,
        'comments': comments,
        'createdAt': createdAt.isNotEmpty ? createdAt : DateTime.now().toIso8601String(),
        'sourceName': host.isNotEmpty ? host : 'Hacker News',
      });
    }
    return parsed;
  }

  Future<List<_NewsCandidate>> _fetchHackerNewsCandidates() async {
    try {
      final res = await http
          .get(
            Uri.parse('https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=30'),
            headers: browserHeaders,
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        debugPrint('[Trending] Algolia HN API trả về mã ${res.statusCode}');
        return const [];
      }

      final decoded = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (decoded is! Map<String, dynamic>) return const [];
      final hits = parseAlgoliaHnHits(decoded);

      return hits.map((h) {
        final title = h['title'] as String;
        return _NewsCandidate(
          titleEn: title,
          url: h['url'] as String,
          sourceName: h['sourceName'] as String,
          category: _classifyTopicCategory(title, defaultCategory: 'Technology'),
          publishedAt: h['createdAt'] as String,
          originType: 'hn',
          viralScore: h['points'] as int,
          commentCount: h['comments'] as int,
        );
      }).toList();
    } on TimeoutException catch (_) {
      debugPrint('[Trending] Quá thời gian chờ Algolia HN API (6s)');
    } on SocketException catch (err) {
      debugPrint('[Trending] Lỗi mạng Algolia HN API: $err');
    } on http.ClientException catch (err) {
      debugPrint('[Trending] Lỗi HTTP Algolia HN API: $err');
    } catch (err) {
      debugPrint('[Trending] Lỗi Algolia HN API: $err');
    }
    return const [];
  }

  Future<List<_NewsCandidate>> _fetchRssCandidates(
    Map<String, String> feed, {
    int maxItems = 7,
  }) async {
    final feedUrl = feed['url']!;
    final sourceName = feed['sourceName']!;
    final defaultCat = feed['category']!;

    try {
      final res = await http
          .get(Uri.parse(feedUrl), headers: browserHeaders)
          .timeout(const Duration(seconds: 6));

      if (res.statusCode != 200) {
        debugPrint('[Trending] Kênh RSS $sourceName trả về mã ${res.statusCode}');
        return const [];
      }

      final xml = utf8.decode(res.bodyBytes, allowMalformed: true);
      final rawArticles = parseRssFeedXml(
        xml,
        sourceName: sourceName,
        defaultCategory: defaultCat,
        maxItems: maxItems,
      );

      final candidates = <_NewsCandidate>[];
      for (int i = 0; i < rawArticles.length; i++) {
        final a = rawArticles[i];
        final words = a.contentEn.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        final paras = a.contentEn.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;
        final isFastPathText = words >= 250 && paras >= 4;

        candidates.add(
          _NewsCandidate(
            titleEn: a.titleEn,
            url: a.sourceUrl,
            sourceName: a.sourceName,
            category: a.category,
            publishedAt: a.publishedAt,
            fallbackImageUrl: a.imageUrl,
            originType: 'rss',
            viralScore: i < 3 ? 100 : 50,
            isTopRssFeatured: i < 3,
            fastPathContentEn: isFastPathText ? a.contentEn : null,
            fastPathWordCount: words,
            fastPathParagraphCount: paras,
          ),
        );
      }
      return candidates;
    } on TimeoutException catch (_) {
      debugPrint('[Trending] Quá thời gian chờ kênh RSS $sourceName (6s)');
    } on SocketException catch (err) {
      debugPrint('[Trending] Lỗi kết nối mạng khi cào RSS $sourceName: $err');
    } on http.ClientException catch (err) {
      debugPrint('[Trending] Lỗi HTTP Client khi cào RSS $sourceName: $err');
    } catch (err) {
      debugPrint('[Trending] Lỗi khi cào kênh RSS $sourceName: $err');
    }
    return const [];
  }

  static const String batchTitleSeparator = '\n[[[APPEL_SEP]]]\n';

  /// Dịch hàng loạt tiêu đề tiếng Anh trong 1 request Google GTX duy nhất.
  /// Nếu dấu phân tách bị biến dạng khi dịch, tự động fallback dịch từng tiêu đề bị thiếu.
  static Future<List<String>> batchTranslateTitles(
    List<String> titles, {
    Future<String?> Function(String text)? translatorFn,
  }) async {
    if (titles.isEmpty) return const [];

    Future<String?> translateOne(String text) async {
      if (translatorFn != null) return translatorFn(text);
      return DictionaryService.instance
          .translateSentenceToVietnamese(text)
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
    }

    if (titles.length == 1) {
      try {
        final single = await translateOne(titles.first);
        return [single != null && single.trim().isNotEmpty ? single.trim() : titles.first];
      } catch (_) {
        return [titles.first];
      }
    }

    try {
      final joined = titles.join(batchTitleSeparator);
      final translatedBatch = await translateOne(joined);
      if (translatedBatch != null && translatedBatch.trim().isNotEmpty) {
        final parts = translatedBatch
            .split(RegExp(r'\s*\[\[\[?\s*APPEL_SEP\s*\]\]\]\s*', caseSensitive: false))
            .map((e) => e.trim())
            .toList();

        if (parts.length == titles.length) {
          final resolved = <String>[];
          for (int i = 0; i < titles.length; i++) {
            if (parts[i].isNotEmpty) {
              resolved.add(parts[i]);
            } else {
              final single = await translateOne(titles[i]).catchError((_) => null);
              resolved.add(
                single != null && single.trim().isNotEmpty ? single.trim() : titles[i],
              );
            }
          }
          return resolved;
        }
      }
    } catch (_) {}

    // Fallback an toàn: dịch song song từng tiêu đề nếu batch delimiter bị lệch số lượng
    return Future.wait(
      titles.map((t) async {
        try {
          final single = await translateOne(t);
          return single != null && single.trim().isNotEmpty ? single.trim() : t;
        } catch (_) {
          return t;
        }
      }),
    );
  }

  /// Hàng đợi Worker Pool động chạy song song [concurrency] luồng, dừng sớm khi đạt [targetCount].
  static Future<List<R>> runWorkerPool<T, R>({
    required List<T> items,
    required int concurrency,
    required Future<R?> Function(T item) worker,
    required int targetCount,
    void Function(R result, int acceptedCount)? onItemAccepted,
  }) async {
    if (items.isEmpty || targetCount <= 0) return const [];

    final results = <R>[];
    int nextIndex = 0;
    final workerCount = math.min(math.max(1, concurrency), items.length);

    Future<void> runWorker() async {
      while (nextIndex < items.length && results.length < targetCount) {
        final idx = nextIndex++;
        final item = items[idx];
        final res = await worker(item);
        if (res != null && results.length < targetCount) {
          results.add(res);
          onItemAccepted?.call(res, results.length);
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => runWorker()));
    return results;
  }

  /// Kiểm tra bài báo có đạt chuẩn độ dài tối thiểu (>= 250 từ và >= 4 đoạn văn) hay không.
  static bool passesQualityLength(Article a) {
    final content = a.contentEn.trim();
    if (content.isEmpty) return false;
    final words = content.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final paras = content.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;
    return words >= 250 && paras >= 4;
  }

  /// Tổng hợp tin nóng đa nguồn (Reddit Hot, Algolia HN Top, Open Full-Text RSS),
  /// kiểm duyệt chất lượng (Quality Gatekeeper >= 250 từ & >= 4 đoạn), bóc tách trong Isolate,
  /// dịch tiêu đề theo batch và trả kết quả sớm (Progressive Streaming).
  Future<List<Article>> _fetchDailyArticlesClientSide({
    bool ignoreExistingCache = false,
    FutureOr<void> Function(List<Article> partialArticles, {required bool isFinal})? onBatchReady,
  }) async {
    const rssFeeds = [
      {
        'url': 'https://feeds.npr.org/1001/rss.xml',
        'sourceName': 'NPR News',
        'category': 'World',
      },
      {
        'url': 'https://feeds.npr.org/1019/rss.xml',
        'sourceName': 'NPR Technology',
        'category': 'Technology',
      },
      {
        'url': 'https://feeds.npr.org/1007/rss.xml',
        'sourceName': 'NPR Science',
        'category': 'Science',
      },
      {
        'url': 'https://feeds.npr.org/1006/rss.xml',
        'sourceName': 'NPR Business',
        'category': 'Business',
      },
      {
        'url': 'https://feeds.bbci.co.uk/news/world/rss.xml',
        'sourceName': 'BBC News',
        'category': 'World',
      },
      {
        'url': 'https://feeds.bbci.co.uk/news/technology/rss.xml',
        'sourceName': 'BBC Technology',
        'category': 'Technology',
      },
      {
        'url': 'https://feeds.bbci.co.uk/news/science_and_environment/rss.xml',
        'sourceName': 'BBC Science',
        'category': 'Science',
      },
      {
        'url': 'https://feeds.bbci.co.uk/news/business/rss.xml',
        'sourceName': 'BBC Business',
        'category': 'Business',
      },
      {
        'url': 'https://e.vnexpress.net/rss/news.rss',
        'sourceName': 'VnExpress International',
        'category': 'World',
      },
      {
        'url': 'https://e.vnexpress.net/rss/world.rss',
        'sourceName': 'VnExpress World',
        'category': 'World',
      },
      {
        'url': 'https://e.vnexpress.net/rss/business.rss',
        'sourceName': 'VnExpress Business',
        'category': 'Business',
      },
      {
        'url': 'https://e.vnexpress.net/rss/life.rss',
        'sourceName': 'VnExpress Life',
        'category': 'Lifestyle',
      },
      {
        'url': 'https://techcrunch.com/feed/',
        'sourceName': 'TechCrunch',
        'category': 'Technology',
      },
      {
        'url': 'https://www.theguardian.com/world/rss',
        'sourceName': 'The Guardian',
        'category': 'World',
      },
    ];

    // 1. Thu thập ứng viên song song từ 3 hệ nguồn độc lập (Algolia HN chỉ 1 request)
    final rssMaxItems = ignoreExistingCache ? 8 : 6;
    final candidateBatches = await Future.wait([
      _fetchRedditHotCandidates('worldnews', 'World', 15),
      _fetchRedditHotCandidates('technology', 'Technology', 15),
      _fetchRedditHotCandidates('science', 'Science', 12),
      _fetchRedditHotCandidates('UpliftingNews', 'Lifestyle', 10),
      _fetchHackerNewsCandidates(),
      ...rssFeeds.map((f) => _fetchRssCandidates(f, maxItems: rssMaxItems)),
    ]);

    // 2. Tập hợp dữ liệu bài đã có, kiểm đếm slot trống (Top-Up) & lọc URL bị từ chối trong 24h
    final existingUrls = <String>{};
    final existingTitles = <String>{};
    final bookmarkIds = await getBookmarkedArticleIds();
    final unbookmarkedMap = await getUnbookmarkedMap();
    final existingDaily = await getSavedDailyArticles();

    int activeRegularCount = 0;
    if (!ignoreExistingCache) {
      final enrichedDaily = existingDaily.map((a) {
        final isB = bookmarkIds.contains(a.id) || a.isBookmarked;
        DateTime? unb = a.unbookmarkedAt;
        if (!isB && unbookmarkedMap.containsKey(a.id)) {
          unb = DateTime.tryParse(unbookmarkedMap[a.id]!) ?? unb;
        }
        return a.copyWith(isBookmarked: isB, unbookmarkedAt: unb);
      }).toList();
      final onlinePruned = pruneArticlesLifecycle(
        enrichedDaily,
        bookmarkedIds: bookmarkIds,
        isOnline: true,
      );
      activeRegularCount = onlinePruned.where((a) => !a.isBookmarked).length;

      for (final existing in [..._cachedArticles, ...existingDaily]) {
        if (existing.sourceUrl.isNotEmpty) {
          existingUrls.add(normalizeArticleUrl(existing.sourceUrl));
        }
        if (existing.titleEn.isNotEmpty) {
          existingTitles.add(normalizeArticleTitle(existing.titleEn));
        }
      }
    }

    final int missingSlots = (maxFeedArticles - activeRegularCount).clamp(0, maxFeedArticles);
    // - Kéo làm mới bình thường: Top-up 6-15 bài để tiết kiệm pin & RAM
    // - Bấm nút "Tải lại" toàn bộ (ignoreExistingCache): cào tới tối đa 50 bài phủ đủ 5 chuyên mục
    final int targetCount =
        ignoreExistingCache ? maxFeedArticles : missingSlots.clamp(6, maxTopUpPerRefresh);

    final activeRejectedUrls =
        ignoreExistingCache ? <String, int>{} : await getActiveRejectedUrls();
    final newlyRejectedUrls = <String>[];

    final batchSeenUrls = <String>{};
    final batchSeenTitles = <String>{};
    final filteredCandidates = <_NewsCandidate>[];

    for (final batch in candidateBatches) {
      for (final c in batch) {
        // Cửa sổ 5 ngày thống nhất: loại bỏ bài cũ hơn 5 ngày TRƯỚC KHI tải HTML
        if (!isWithinFeedWindow(c.publishedAt)) {
          debugPrint('[Gatekeeper] REJECT age (>5d): ${c.titleEn}');
          continue;
        }
        final normUrl = normalizeArticleUrl(c.url);
        if (activeRejectedUrls.containsKey(normUrl)) {
          continue;
        }
        if (isPaywalledOrNonArticleUrl(c.url)) {
          debugPrint('[Gatekeeper] REJECT domain/media: ${c.url}');
          newlyRejectedUrls.add(c.url);
          continue;
        }
        if (isLowQualityTitle(c.titleEn)) {
          debugPrint('[Gatekeeper] REJECT title format: ${c.titleEn}');
          newlyRejectedUrls.add(c.url);
          continue;
        }
        final normTitle = normalizeArticleTitle(c.titleEn);
        if (batchSeenUrls.contains(normUrl) || batchSeenTitles.contains(normTitle)) {
          continue;
        }
        if (existingUrls.contains(normUrl) || existingTitles.contains(normTitle)) {
          continue;
        }
        batchSeenUrls.add(normUrl);
        batchSeenTitles.add(normTitle);
        filteredCandidates.add(c);
      }
    }

    if (filteredCandidates.isEmpty) {
      if (newlyRejectedUrls.isNotEmpty) {
        await recordRejectedUrls(newlyRejectedUrls);
      }
      return const [];
    }

    // Ưu tiên RSS Full-Text Fast-Path và các ứng viên có viralScore cao lên đầu hàng đợi
    filteredCandidates.sort((a, b) {
      int preRank(_NewsCandidate c) {
        int r = 0;
        if (c.fastPathContentEn != null && c.fallbackImageUrl.isNotEmpty) {
          r += 70; // Lên top để hiển thị tức thì sau 2-3 giây
        } else if (c.originType == 'reddit') {
          r += c.viralScore >= 2000 ? 55 : (c.viralScore >= 800 ? 40 : 25);
        } else if (c.originType == 'hn') {
          r += c.viralScore >= 300 ? 55 : (c.viralScore >= 150 ? 40 : 25);
        } else if (c.isTopRssFeatured) {
          r += 20;
        }
        if (_hotTopicKeywordsRegex.hasMatch(c.titleEn)) r += 15;
        return r;
      }

      return preRank(b).compareTo(preRank(a));
    });

    // Trộn xen kẽ đa chuyên mục (World, Technology, Science, Business, Lifestyle) nhưng vẫn giữ thứ tự ưu tiên cao nhất
    final byCat = <String, List<_NewsCandidate>>{};
    for (final c in filteredCandidates) {
      byCat.putIfAbsent(c.category, () => []).add(c);
    }
    final balancedCandidates = <_NewsCandidate>[];
    final catKeys = byCat.keys.toList();
    int cursor = 0;
    bool addedAny = true;
    while (addedAny) {
      addedAny = false;
      for (final key in catKeys) {
        final list = byCat[key]!;
        if (cursor < list.length) {
          balancedCandidates.add(list[cursor]);
          addedAny = true;
        }
      }
      cursor++;
    }

    // 3. Cào song song qua Worker Pool (8 luồng khi Tải lại toàn bộ, 6 luồng khi Top-up), dừng sớm khi đủ targetCount
    final candidatesToFetch = balancedCandidates
        .take(ignoreExistingCache ? 95 : 40)
        .toList();
    final acceptedArticles = <Article>[];
    final Map<String, String> translatedTitleMap = {};
    final Set<int> emittedMilestones = {};
    Future<void> batchEmitQueue = Future.value();

    Future<Article?> processCandidate(_NewsCandidate candidate) async {
      try {
        // Fast-path: RSS đã có đủ >= 250 từ, >= 4 đoạn văn và ảnh hợp lệ -> không cần tải HTML!
        if (candidate.fastPathContentEn != null && candidate.fallbackImageUrl.isNotEmpty) {
          final tempArticle = Article(
            id: _stableRssId(candidate.url),
            titleEn: candidate.titleEn,
            category: candidate.category,
            imageUrl: candidate.fallbackImageUrl,
            sourceUrl: candidate.url,
            sourceName: candidate.sourceName,
            contentEn: candidate.fastPathContentEn!,
            createdAt: DateTime.now().toIso8601String(),
            publishedAt: candidate.publishedAt,
            isNew: true,
          );
          final hotScore = calculateHotScore(
            originType: candidate.originType,
            viralScore: candidate.viralScore,
            wordCount: candidate.fastPathWordCount,
            title: candidate.titleEn,
            hasValidImage: true,
            publishedAt: tempArticle.publicationDateTime,
            isTopRssFeatured: candidate.isTopRssFeatured,
          );
          debugPrint(
            '[Gatekeeper] FAST-PATH PASS (hot=$hotScore, words=${candidate.fastPathWordCount}, src=${candidate.sourceName}): ${candidate.titleEn}',
          );
          return tempArticle.copyWith(hotScore: hotScore);
        }

        // Tải HTML với timeout nghiêm ngặt 5 giây
        final res = await http
            .get(Uri.parse(candidate.url), headers: browserHeaders)
            .timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) {
          debugPrint('[Gatekeeper] REJECT HTTP ${res.statusCode}: ${candidate.url}');
          newlyRejectedUrls.add(candidate.url);
          return null;
        }
        final html = utf8.decode(res.bodyBytes, allowMalformed: true);

        // Nếu RSS Fast-path đã có sẵn nội dung chuẩn nhưng thiếu ảnh -> chỉ bóc ảnh từ HTML
        if (candidate.fastPathContentEn != null) {
          final bestImg = await _runExtractImageInIsolate(
            html,
            candidate.url,
            candidate.fallbackImageUrl,
          );
          final tempArticle = Article(
            id: _stableRssId(candidate.url),
            titleEn: candidate.titleEn,
            category: candidate.category,
            imageUrl: bestImg,
            sourceUrl: candidate.url,
            sourceName: candidate.sourceName,
            contentEn: candidate.fastPathContentEn!,
            createdAt: DateTime.now().toIso8601String(),
            publishedAt: candidate.publishedAt,
            isNew: true,
          );
          final hotScore = calculateHotScore(
            originType: candidate.originType,
            viralScore: candidate.viralScore,
            wordCount: candidate.fastPathWordCount,
            title: candidate.titleEn,
            hasValidImage: bestImg.isNotEmpty,
            publishedAt: tempArticle.publicationDateTime,
            isTopRssFeatured: candidate.isTopRssFeatured,
          );
          return tempArticle.copyWith(hotScore: hotScore);
        }

        // Bóc tách DOM/Regex nặng trong Isolate riêng để giữ UI mượt 60fps
        final extracted = await _runExtractInIsolate(
          html,
          candidate.url,
          candidate.fallbackImageUrl,
        );

        final contentEn = extracted['contentEn'] as String;
        final wordCount = extracted['wordCount'] as int;
        final paragraphCount = extracted['paragraphCount'] as int;
        final imageUrl = extracted['imageUrl'] as String;
        final hasValidImage = extracted['hasValidImage'] as bool;

        if (wordCount < 250 || paragraphCount < 4) {
          debugPrint(
            '[Gatekeeper] REJECT length (words=$wordCount, paras=$paragraphCount): ${candidate.titleEn}',
          );
          newlyRejectedUrls.add(candidate.url);
          return null;
        }

        final tempArticle = Article(
          id: _stableRssId(candidate.url),
          titleEn: candidate.titleEn,
          category: candidate.category,
          imageUrl: imageUrl,
          sourceUrl: candidate.url,
          sourceName: candidate.sourceName,
          contentEn: contentEn,
          createdAt: DateTime.now().toIso8601String(),
          publishedAt: candidate.publishedAt,
          isNew: true,
        );

        final hotScore = calculateHotScore(
          originType: candidate.originType,
          viralScore: candidate.viralScore,
          wordCount: wordCount,
          title: candidate.titleEn,
          hasValidImage: hasValidImage,
          publishedAt: tempArticle.publicationDateTime,
          isTopRssFeatured: candidate.isTopRssFeatured,
        );

        debugPrint(
          '[Gatekeeper] PASS (hot=$hotScore, words=$wordCount, paras=$paragraphCount, src=${candidate.sourceName}): ${candidate.titleEn}',
        );

        return tempArticle.copyWith(hotScore: hotScore);
      } on TimeoutException catch (_) {
        debugPrint('[Gatekeeper] REJECT timeout (5s): ${candidate.url}');
        newlyRejectedUrls.add(candidate.url);
        return null;
      } catch (err) {
        debugPrint('[Gatekeeper] REJECT error ($err): ${candidate.url}');
        return null;
      }
    }

    final poolResults = await runWorkerPool<_NewsCandidate, Article>(
      items: candidatesToFetch,
      concurrency: ignoreExistingCache ? 8 : 6,
      targetCount: targetCount,
      worker: processCandidate,
      onItemAccepted: (article, acceptedCount) {
        acceptedArticles.add(article);
        final count = acceptedArticles.length;
        final bool shouldEmit = onBatchReady != null &&
            ((count >= 4 && !emittedMilestones.contains(4)) ||
                (targetCount > maxTopUpPerRefresh &&
                    (count == 16 || count == 28 || count == 40) &&
                    !emittedMilestones.contains(count)));
        if (shouldEmit) {
          final milestone = count < 16 ? 4 : count;
          emittedMilestones.add(milestone);
          final snapshot = List<Article>.from(acceptedArticles);
          batchEmitQueue = batchEmitQueue.then((_) async {
            final toTranslate = snapshot
                .where((a) => !translatedTitleMap.containsKey(a.id))
                .toList();
            if (toTranslate.isNotEmpty) {
              final translated =
                  await batchTranslateTitles(toTranslate.map((a) => a.titleEn).toList());
              for (int i = 0; i < toTranslate.length; i++) {
                translatedTitleMap[toTranslate[i].id] =
                    i < translated.length ? translated[i] : toTranslate[i].titleEn;
              }
            }
            final localized = snapshot
                .map((a) => a.copyWith(titleVi: translatedTitleMap[a.id] ?? a.titleEn))
                .toList()
              ..sort(compareArticlesByDateAndHot);
            await onBatchReady(localized, isFinal: false);
          });
        }
      },
    );

    await batchEmitQueue;

    if (newlyRejectedUrls.isNotEmpty) {
      await recordRejectedUrls(newlyRejectedUrls);
    }

    if (poolResults.isEmpty) return const [];

    // 4. Xếp hạng theo Hot Score giảm dần và lấy top 12 bài chất lượng nhất
    final sorted = List<Article>.from(poolResults)..sort(_compareArticlesByHotAndDate);
    final topCurated = sorted.take(targetCount).toList();

    // 5. Dịch tiêu đề theo batch 1 request duy nhất cho những bài chưa dịch ở đợt đầu
    final untranslatedIndices = <int>[];
    final titlesToTranslate = <String>[];
    for (int i = 0; i < topCurated.length; i++) {
      if (!translatedTitleMap.containsKey(topCurated[i].id)) {
        untranslatedIndices.add(i);
        titlesToTranslate.add(topCurated[i].titleEn);
      }
    }

    if (titlesToTranslate.isNotEmpty) {
      final batchTranslated = await batchTranslateTitles(titlesToTranslate);
      for (int j = 0; j < untranslatedIndices.length; j++) {
        final artIdx = untranslatedIndices[j];
        final vi = j < batchTranslated.length
            ? batchTranslated[j]
            : topCurated[artIdx].titleEn;
        translatedTitleMap[topCurated[artIdx].id] = vi;
      }
    }

    final localizedTop = topCurated
        .map((art) => art.copyWith(titleVi: translatedTitleMap[art.id] ?? art.titleEn))
        .toList();

    onBatchReady?.call(localizedTop, isFinal: true);
    return localizedTop;
  }

  /// Lưu các bài báo cào hàng ngày vào SharedPreferences (vòng đời 3 tầng: Bookmark + 3 ngày ân hạn + tối đa 50 bài feed)
  Future<void> saveDailyArticles(
    List<Article> newArticles, {
    bool replaceNonBookmarked = false,
    bool isOnlineRefresh = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentList = await getSavedDailyArticles();
      final bookmarkIds = await getBookmarkedArticleIds();
      final lastOpenedMap = await getLastOpenedMap();
      final unbookmarkedMap = await getUnbookmarkedMap();

      if (replaceNonBookmarked) {
        currentList.removeWhere((a) {
          final isB = bookmarkIds.contains(a.id) || a.isBookmarked;
          if (isB) return false;
          DateTime? unb = a.unbookmarkedAt;
          if (unbookmarkedMap.containsKey(a.id)) {
            unb = DateTime.tryParse(unbookmarkedMap[a.id]!) ?? unb;
          }
          final withUnb = a.copyWith(isBookmarked: false, unbookmarkedAt: unb);
          return !isWithinUnbookmarkGracePeriod(withUnb);
        });
      }

      for (final newArt in newArticles) {
        currentList.removeWhere((a) =>
            a.id == newArt.id ||
            (a.sourceUrl.isNotEmpty && newArt.sourceUrl.isNotEmpty && a.sourceUrl == newArt.sourceUrl));
        currentList.insert(0, newArt);
      }

      // Gắn dữ liệu bookmark, lastOpened và unbookmarkedAt trước khi lọc vòng đời
      final enriched = currentList.map((a) {
        final isB = bookmarkIds.contains(a.id) || a.isBookmarked;
        DateTime? opened = a.lastOpenedAt;
        if (lastOpenedMap.containsKey(a.id)) {
          opened = DateTime.tryParse(lastOpenedMap[a.id]!) ?? opened;
        }
        DateTime? unb = a.unbookmarkedAt;
        if (!isB && unbookmarkedMap.containsKey(a.id)) {
          unb = DateTime.tryParse(unbookmarkedMap[a.id]!) ?? unb;
        }
        return a.copyWith(
          isBookmarked: isB,
          lastOpenedAt: opened,
          unbookmarkedAt: isB ? null : unb,
          clearUnbookmarkedAt: isB,
        );
      }).toList();

      final pruned = pruneArticlesLifecycle(
        enriched,
        bookmarkedIds: bookmarkIds,
        isOnline: isOnlineRefresh,
      );
      final jsonList = pruned.map((a) => jsonEncode(a.toJson())).toList();
      await prefs.setStringList(_prefDailyArticlesKey, jsonList);
    } catch (_) {}
  }

  /// Đọc danh sách bài báo cào hàng ngày đã lưu trong SharedPreferences (tự động gắn unbookmarkedAt & lọc bài < 250 từ cũ)
  Future<List<Article>> getSavedDailyArticles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stringList = prefs.getStringList(_prefDailyArticlesKey) ?? [];
      final bookmarkIds = await getBookmarkedArticleIds();
      final unbookmarkedMap = await getUnbookmarkedMap();
      final parsed = stringList
          .map((s) => Article.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .toList();

      final filtered = <Article>[];
      for (final a in parsed) {
        final isB = bookmarkIds.contains(a.id) || a.isBookmarked;
        DateTime? unb = a.unbookmarkedAt;
        if (!isB && unbookmarkedMap.containsKey(a.id)) {
          unb = DateTime.tryParse(unbookmarkedMap[a.id]!) ?? unb;
        }
        final enriched = a.copyWith(
          isBookmarked: isB,
          unbookmarkedAt: isB ? null : unb,
          clearUnbookmarkedAt: isB,
        );
        if (isB || isWithinUnbookmarkGracePeriod(enriched) || passesQualityLength(enriched)) {
          filtered.add(enriched);
        }
      }

      if (filtered.length != parsed.length) {
        await prefs.setStringList(
          _prefDailyArticlesKey,
          filtered.map((a) => jsonEncode(a.toJson())).toList(),
        );
      }
      return filtered;
    } catch (_) {
      return [];
    }
  }

  /// Xóa sạch bộ nhớ đệm bài báo cào cũ trên thiết bị (vẫn BẢO TỒN 100% bài Bookmark và bài trong 3 ngày ân hạn)
  Future<void> clearCachedArticles({
    bool keepBookmarks = true,
    bool keepGracePeriod = true,
    bool hideBundledFallback = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!keepBookmarks) {
        await prefs.remove(_prefDailyArticlesKey);
        await prefs.remove(_prefBookmarkedArticleIdsKey);
        await prefs.remove(_prefSavedFavoritesKey);
        await prefs.remove(_prefUnbookmarkedMapKey);
      } else {
        final existing = await getSavedDailyArticles();
        final bookmarkIds = await getBookmarkedArticleIds();
        final protectedList = existing.where((a) {
          final isB = bookmarkIds.contains(a.id) || a.isBookmarked;
          if (isB) return true;
          if (keepGracePeriod && isWithinUnbookmarkGracePeriod(a)) return true;
          return false;
        }).toList();
        if (protectedList.isEmpty) {
          await prefs.remove(_prefDailyArticlesKey);
        } else {
          await prefs.setStringList(
            _prefDailyArticlesKey,
            protectedList.map((a) => jsonEncode(a.toJson())).toList(),
          );
        }
      }
      await prefs.remove(_prefLastFetchTimestampKey);
      _hideBundledFallback = hideBundledFallback;
      if (!keepBookmarks) {
        _cachedArticles.clear();
      } else {
        _cachedArticles = _cachedArticles
            .where((a) => a.isBookmarked || (keepGracePeriod && isWithinUnbookmarkGracePeriod(a)))
            .toList();
      }
      articlesUpdateNotifier.value++;
    } catch (_) {}
  }

  /// Xóa sạch cache các URL bị từ chối trong 24h (dùng khi người dùng bấm "Tải lại" toàn bộ)
  Future<void> clearRejectedUrls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefRejectedUrlsKey);
    } catch (_) {}
  }

  /// Dịch bài báo từ URL (Tự động ưu tiên backend nếu có máy tính, hoặc cào & dịch độc lập 100% trên điện thoại)
  Future<Article> translateUrl({
    required String url,
    required String category,
    String? geminiApiKey,
  }) async {
    // 1. Thử gọi API Backend (nếu máy tính đang bật và cùng mạng Wi-Fi)
    final baseUrl = await getWorkingBaseUrl(checkTimeout: const Duration(seconds: 2));
    if (baseUrl != null) {
      try {
        final payloadMap = <String, dynamic>{
          'url': url,
          'category': category,
        };
        if (geminiApiKey != null && geminiApiKey.isNotEmpty) {
          payloadMap['geminiApiKey'] = geminiApiKey;
        }
        final payload = jsonEncode(payloadMap);
        final uri = Uri.parse('$baseUrl/translate-url');
        final response = await http.post(
          uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: payload,
        ).timeout(const Duration(seconds: 35));

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          final newArticle = Article.fromJson(data);
          await saveCustomArticle(newArticle);
          updateCachedArticle(newArticle);
          return newArticle;
        }
      } catch (err) {
        debugPrint('⚠️ Backend không phản hồi ($err), tự động chuyển sang chế độ cào độc lập trên điện thoại.');
      }
    }

    // 2. Chế độ cào & dịch độc lập hoàn toàn trực tiếp trên điện thoại (Standalone Client-Side)
    // Người dùng không cần bật máy tính, không cần chạy 'node server.js'
    return await _translateUrlClientSide(
      url: url,
      category: category,
      geminiApiKey: geminiApiKey,
    );
  }

  /// Tự động cào và dịch trực tiếp bài báo từ URL ngay trên điện thoại (Hoàn toàn độc lập, không cần máy tính)
  Future<Article> _translateUrlClientSide({
    required String url,
    required String category,
    String? geminiApiKey,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) {
      throw Exception('Đường dẫn URL không hợp lệ: $url');
    }

    // 1. Tải mã nguồn HTML của trang báo
    http.Response response;
    try {
      response = await http
          .get(uri, headers: browserHeaders)
          .timeout(const Duration(seconds: 22));
    } on TimeoutException catch (_) {
      throw Exception('Quá thời gian chờ tải trang báo. Vui lòng kiểm tra lại kết nối mạng.');
    } on SocketException catch (e) {
      throw Exception('Không thể kết nối mạng tới trang báo: ${e.message}');
    } on http.ClientException catch (e) {
      throw Exception('Lỗi truy cập trang báo: ${e.message}');
    } catch (e) {
      throw Exception('Không thể truy cập trang báo (vui lòng kiểm tra kết nối mạng): $e');
    }

    if (response.statusCode != 200) {
      throw Exception('Trang báo phản hồi mã lỗi ${response.statusCode}. Không thể tải nội dung.');
    }

    String html;
    try {
      html = utf8.decode(response.bodyBytes);
    } catch (_) {
      html = response.body;
    }

    // 2. Trích xuất Tiêu đề (Title)
    String rawTitle = '';
    final ogTitleMatch = RegExp(
      r'''<meta\s+(?:property|name)=["'](?:og:title|twitter:title)["']\s+content=["'](.*?)["']''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html) ??
    RegExp(
      r'''<meta\s+content=["'](.*?)["']\s+(?:property|name)=["'](?:og:title|twitter:title)["']''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);

    if (ogTitleMatch != null) {
      rawTitle = ogTitleMatch.group(1) ?? '';
    } else {
      final titleTagMatch = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html);
      if (titleTagMatch != null) {
        rawTitle = titleTagMatch.group(1) ?? '';
      }
    }
    rawTitle = _unescapeHtml(rawTitle).trim();
    if (rawTitle.isEmpty) {
      rawTitle = 'Bài báo từ ${uri.host}';
    }

    // 3. Trích xuất Ảnh đại diện (Thumbnail / Og:Image)
    String imageUrl = '';
    final ogImageMatch = RegExp(
      r'''<meta\s+(?:property|name)=["'](?:og:image|twitter:image)["']\s+content=["'](.*?)["']''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html) ??
    RegExp(
      r'''<meta\s+content=["'](.*?)["']\s+(?:property|name)=["'](?:og:image|twitter:image)["']''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);

    if (ogImageMatch != null) {
      imageUrl = (ogImageMatch.group(1) ?? '').trim();
      if (imageUrl.startsWith('//')) {
        imageUrl = 'https:$imageUrl';
      } else if (imageUrl.startsWith('/') && uri.host.isNotEmpty) {
        imageUrl = '${uri.scheme}://${uri.host}$imageUrl';
      }
    }
    if (imageUrl.isEmpty || !imageUrl.startsWith('http')) {
      imageUrl = 'https://images.unsplash.com/photo-1585829365295-ab7cd400c167?w=1000&q=80';
    }

    // 4. Trích xuất Tên nguồn báo (Source Name)
    String sourceName = '';
    final siteNameMatch = RegExp(
      r'''<meta\s+(?:property|name)=["'](?:og:site_name)["']\s+content=["'](.*?)["']''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    if (siteNameMatch != null) {
      sourceName = _unescapeHtml(siteNameMatch.group(1) ?? '').trim();
    }
    if (sourceName.isEmpty) {
      sourceName = uri.host.replaceFirst('www.', '').replaceFirst('m.', '');
    }

    // 5. Làm sạch HTML và trích xuất các đoạn văn bản (Paragraphs)
    final cleanedHtml = html
        .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<header[^>]*>[\s\S]*?</header>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<footer[^>]*>[\s\S]*?</footer>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<nav[^>]*>[\s\S]*?</nav>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<aside[^>]*>[\s\S]*?</aside>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

    final pRegex = RegExp(r'<p[^>]*>([\s\S]*?)</p>', caseSensitive: false);
    final paragraphMatches = pRegex.allMatches(cleanedHtml);
    final rawParagraphs = <String>[];

    for (final match in paragraphMatches) {
      final inner = match.group(1) ?? '';
      final textOnly = inner.replaceAll(RegExp(r'<[^>]+>'), '');
      final unescaped = _unescapeHtml(textOnly).trim();

      if (unescaped.length < 35) continue;
      final lower = unescaped.toLowerCase();
      if (lower.startsWith('advertisement') ||
          lower.startsWith('copyright') ||
          lower.startsWith('all rights reserved') ||
          lower.startsWith('follow us') ||
          lower.startsWith('sign up') ||
          lower.startsWith('subscribe') ||
          lower.contains('cookie policy') ||
          lower.contains('terms of service')) {
        continue;
      }
      rawParagraphs.add(unescaped);
    }

    if (rawParagraphs.length < 2) {
      final descMatch = RegExp(
        r'''<meta\s+(?:property|name)=["'](?:og:description|description)["']\s+content=["'](.*?)["']''',
        caseSensitive: false,
        dotAll: true,
      ).firstMatch(html);
      if (descMatch != null) {
        final d = _unescapeHtml(descMatch.group(1) ?? '').trim();
        if (d.isNotEmpty && !rawParagraphs.contains(d)) {
          rawParagraphs.insert(0, d);
        }
      }
    }

    if (rawParagraphs.isEmpty) {
      throw Exception('Không trích xuất được nội dung bài báo. Trang web có thể yêu cầu đăng nhập hoặc chặn cào tự động.');
    }

    final selectedParagraphs = rawParagraphs.take(20).toList();

    // 6. Nhận diện ngôn ngữ gốc (Tiếng Anh hay Tiếng Việt)
    final combinedSample = '$rawTitle ${selectedParagraphs.take(3).join(' ')}';
    final bool isOriginallyVietnamese = RegExp(
      r'[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]',
      caseSensitive: false,
    ).hasMatch(combinedSample);

    String titleEn;
    String titleVi;
    String contentEn;
    String contentVi;

    if (isOriginallyVietnamese) {
      titleVi = rawTitle;
      contentVi = selectedParagraphs.join('\n\n');

      final results = await Future.wait([
        DictionaryService.instance.translateText(text: titleVi, sl: 'vi', tl: 'en'),
        ...selectedParagraphs.map(
          (p) => DictionaryService.instance.translateText(text: p, sl: 'vi', tl: 'en'),
        ),
      ]);
      titleEn = results.first ?? titleVi;
      final translatedParas = <String>[];
      for (int i = 0; i < selectedParagraphs.length; i++) {
        translatedParas.add(results[i + 1] ?? selectedParagraphs[i]);
      }
      contentEn = translatedParas.join('\n\n');
    } else {
      titleEn = rawTitle;
      contentEn = selectedParagraphs.join('\n\n');

      final results = await Future.wait([
        DictionaryService.instance.translateSentenceToVietnamese(titleEn),
        ...selectedParagraphs.map(
          (p) => DictionaryService.instance.translateSentenceToVietnamese(p),
        ),
      ]);
      titleVi = results.first ?? titleEn;
      final translatedParas = <String>[];
      for (int i = 0; i < selectedParagraphs.length; i++) {
        translatedParas.add(results[i + 1] ?? selectedParagraphs[i]);
      }
      contentVi = translatedParas.join('\n\n');
    }

    // 7. Trích xuất từ vựng nổi bật (Highlight Words)
    final stopWords = {
      'about', 'after', 'again', 'against', 'almost', 'along', 'already', 'also', 'although',
      'always', 'among', 'another', 'around', 'because', 'before', 'being', 'between', 'both',
      'could', 'during', 'every', 'first', 'great', 'however', 'might', 'number', 'other',
      'people', 'place', 'right', 'should', 'since', 'small', 'state', 'still', 'their',
      'there', 'these', 'thing', 'think', 'those', 'three', 'through', 'under', 'water',
      'where', 'which', 'while', 'world', 'would', 'years'
    };

    final wordsInContent = contentEn
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 6 && !stopWords.contains(w))
        .toSet()
        .take(8)
        .toList();

    // 8. Đóng gói bài báo hoàn chỉnh
    final newArticle = Article(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      titleEn: titleEn,
      titleVi: titleVi,
      category: category,
      imageUrl: imageUrl,
      sourceUrl: url,
      sourceName: sourceName,
      contentEn: contentEn,
      contentVi: contentVi,
      highlightWords: wordsInContent,
      createdAt: DateTime.now().toIso8601String(),
      publishedAt: DateTime.now().toIso8601String(),
      isNew: true,
    );

    await saveCustomArticle(newArticle);
    updateCachedArticle(newArticle);
    return newArticle;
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

  /// Cập nhật một bài báo vào bộ nhớ cache và lưu trữ cục bộ
  void updateCachedArticle(Article updated) {
    final idx = _cachedArticles.indexWhere((a) => a.id == updated.id);
    if (idx != -1) {
      _cachedArticles[idx] = updated;
    } else {
      _cachedArticles.add(updated);
    }
    saveCustomArticle(updated);
    articlesUpdateNotifier.value++;
  }

  /// Dịch toàn bộ nội dung bài báo sang Tiếng Việt (Lazy translate) nếu chưa có bản dịch đầy đủ
  Future<Article> translateFullArticle(Article article) async {
    final enTrim = article.contentEn.trim();
    final viTrim = article.contentVi.trim();
    final enParas = enTrim.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;
    final viParas = viTrim.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;

    // Kiểm tra chính xác xem bản dịch Tiếng Việt đã thực sự đầy đủ toàn bài chưa:
    // - Không dùng ngưỡng 150 ký tự cố định vì 1 câu sapo cũng dài 150-250 ký tự!
    // - Phải đối chiếu tỷ lệ độ dài và số đoạn văn tương ứng với bài gốc Tiếng Anh
    final bool isAlreadyComplete = viTrim.isNotEmpty &&
        (enTrim.length < 150 ? viTrim.length >= 20 : viTrim.length >= enTrim.length * 0.5) &&
        (enParas < 2 || viParas >= (enParas * 0.6).floor());

    if (isAlreadyComplete && enParas >= 2) {
      return article;
    }

    Article workingArticle = article;
    // Nếu bài báo mới chỉ có 1 đoạn tóm tắt ngắn từ RSS, thử tải toàn bộ các đoạn văn bài gốc
    if (enParas < 2 && article.sourceUrl.isNotEmpty && article.sourceUrl.startsWith('http')) {
      try {
        final res = await http
            .get(Uri.parse(article.sourceUrl), headers: browserHeaders)
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final html = utf8.decode(res.bodyBytes, allowMalformed: true);
          final extracted = extractArticleContentFromHtml(
            html,
            baseUrl: article.sourceUrl,
            fallbackImageUrl: article.imageUrl,
          );
          final contentEn = (extracted['contentEn'] as String).trim();
          final paraCount = extracted['paragraphCount'] as int;
          if (paraCount >= 2 && contentEn.isNotEmpty) {
            workingArticle = workingArticle.copyWith(contentEn: contentEn);
          }
        }
      } catch (_) {}
    }

    final workingEnTrim = workingArticle.contentEn.trim();

    // 1. Thử gọi API Backend (nếu Node.js server.js đang chạy)
    try {
      final baseUrl = await getWorkingBaseUrl(checkTimeout: const Duration(seconds: 2));
      if (baseUrl != null) {
        final uri = Uri.parse('$baseUrl/articles/translate-full');
        final response = await http.post(
          uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'id': workingArticle.id,
            'title_en': workingArticle.titleEn,
            'content_en': workingArticle.contentEn,
          }),
        ).timeout(const Duration(seconds: 25));

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data['success'] == true && data['article'] != null) {
            final updated = Article.fromJson(data['article'] as Map<String, dynamic>);
            if (updated.contentVi.trim().length >= workingEnTrim.length * 0.4) {
              updateCachedArticle(updated);
              return updated;
            }
          }
        }
      }
    } catch (_) {}

    // 2. Dịch độc lập tại thiết bị người dùng (Client-Side Standalone): Dịch trọn vẹn 100% từng đoạn văn
    try {
      final translatedTitle = workingArticle.titleVi.trim().isNotEmpty
          ? workingArticle.titleVi
          : (await DictionaryService.instance.translateSentenceToVietnamese(workingArticle.titleEn)) ?? workingArticle.titleEn;

      final fullContentVi = await DictionaryService.instance.translateFullTextToVietnamese(workingArticle.contentEn);
      if (fullContentVi.trim().isNotEmpty) {
        final completeArticle = workingArticle.copyWith(
          titleVi: translatedTitle,
          contentVi: fullContentVi,
        );
        updateCachedArticle(completeArticle);
        return completeArticle;
      }
    } catch (_) {}

    return workingArticle;
  }

  /// Lọc bài báo theo chủ đề (bao gồm cả mục "Đã lưu") và từ khóa tìm kiếm
  List<Article> _filterArticles(List<Article> list, String? category, String? query) {
    var result = list;

    if (category != null && category != 'All') {
      if (category == 'Đã lưu' || category.toLowerCase() == 'saved' || category.toLowerCase() == 'bookmarked') {
        result = result.where((a) => a.isBookmarked).toList();
      } else {
        result = result.where((a) => a.category.toLowerCase() == category.toLowerCase()).toList();
      }
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      result = result.where((a) {
        return a.titleEn.toLowerCase().contains(q) ||
            a.titleVi.toLowerCase().contains(q) ||
            a.contentEn.toLowerCase().contains(q);
      }).toList();
    }

    // Đảm bảo kết quả trả về luôn ưu tiên Hot Score giảm dần, sau đó theo ngày xuất bản mới nhất
    result.sort(_compareArticlesByHotAndDate);

    return result;
  }
}

class _NewsCandidate {
  final String titleEn;
  final String url;
  final String sourceName;
  final String category;
  final String publishedAt;
  final String fallbackImageUrl;
  final String originType;
  final int viralScore;
  final int commentCount;
  final bool isTopRssFeatured;
  final String? fastPathContentEn;
  final int fastPathWordCount;
  final int fastPathParagraphCount;

  const _NewsCandidate({
    required this.titleEn,
    required this.url,
    required this.sourceName,
    required this.category,
    required this.publishedAt,
    this.fallbackImageUrl = '',
    required this.originType,
    this.viralScore = 0,
    this.commentCount = 0,
    this.isTopRssFeatured = false,
    this.fastPathContentEn,
    this.fastPathWordCount = 0,
    this.fastPathParagraphCount = 0,
  });
}
