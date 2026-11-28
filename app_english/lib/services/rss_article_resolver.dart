import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Mô tả một kênh RSS nguồn báo chí đã được cấu hình sẵn cho bộ chọn nhanh & chuyên mục.
@immutable
class RssFeedSource {
  final String id;
  final String label;
  final String sourceName;
  final String rssUrl;
  final String category;
  final String hostHint;
  final List<String> pathKeywords;

  const RssFeedSource({
    required this.id,
    required this.label,
    required this.sourceName,
    required this.rssUrl,
    required this.category,
    required this.hostHint,
    this.pathKeywords = const [],
  });
}

/// Bài báo chi tiết hợp lệ được phân giải từ nguồn RSS hoặc kiểm tra trang danh mục.
@immutable
class RssResolvedArticle {
  final String title;
  final String link;
  final String pubDate;
  final String sourceName;
  final String category;
  final String rssUrl;

  const RssResolvedArticle({
    required this.title,
    required this.link,
    required this.pubDate,
    required this.sourceName,
    required this.category,
    required this.rssUrl,
  });
}

/// Kết quả kiểm tra & tự động phân giải từ bộ bảo vệ Smart URL Safety Guard.
@immutable
class UrlSafetyGuardResult {
  final String originalUrl;
  final String resolvedUrl;
  final String html;
  final String? resolvedTitle;
  final List<String> paragraphs;
  final int wordCount;
  final bool wasAutoResolved;

  const UrlSafetyGuardResult({
    required this.originalUrl,
    required this.resolvedUrl,
    required this.html,
    required this.paragraphs,
    required this.wordCount,
    required this.wasAutoResolved,
    this.resolvedTitle,
  });
}

class _CachedFeedBucket {
  final DateTime fetchedAt;
  final List<RssResolvedArticle> items;

  const _CachedFeedBucket({
    required this.fetchedAt,
    required this.items,
  });
}

/// Dịch vụ phân giải bài báo chi tiết thực sự từ các kênh RSS tiếng Việt uy tín,
/// kèm bộ nhớ đệm theo phiên, loại trùng lặp liên tiếp và Smart URL Safety Guard.
class RssArticleResolver {
  static final RssArticleResolver instance = RssArticleResolver._internal();
  RssArticleResolver._internal();

  /// Thời lượng cache RSS trong bộ nhớ (12 phút — nằm trong ngưỡng chuẩn 10-15 phút).
  static const Duration cacheTtl = Duration(minutes: 12);

  /// Timeout chuẩn khi tải RSS feed (8 giây).
  static const Duration rssTimeout = Duration(seconds: 8);

  /// Timeout khi kiểm tra HTML bài báo trước khi gửi dịch.
  static const Duration pageFetchTimeout = Duration(seconds: 18);

  /// Ngưỡng tối thiểu số từ nội dung bài báo trước khi gửi lên Gemini/AI.
  static const int minArticleWordCount = 150;

  static const Map<String, String> rssHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
    'Accept':
        'application/rss+xml, application/xml, text/xml, text/html, application/xhtml+xml, */*;q=0.9',
    'Accept-Language': 'vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7',
  };

  /// Danh sách nguồn thử nhanh hiển thị trên màn hình Dịch URL (đồng bộ với 5 chuyên mục).
  static const List<RssFeedSource> quickTrySources = [
    RssFeedSource(
      id: 'vnexpress_science',
      label: 'VnExpress Khoa học',
      sourceName: 'VnExpress',
      rssUrl: 'https://vnexpress.net/rss/khoa-hoc.rss',
      category: 'Science',
      hostHint: 'vnexpress.net',
      pathKeywords: ['khoa-hoc'],
    ),
    RssFeedSource(
      id: 'dantri_world',
      label: 'Dân Trí Thế giới',
      sourceName: 'Dân Trí',
      rssUrl: 'https://dantri.com.vn/rss/the-gioi.rss',
      category: 'World',
      hostHint: 'dantri.com.vn',
      pathKeywords: ['the-gioi'],
    ),
    RssFeedSource(
      id: 'vietnamnet_lifestyle',
      label: 'VietnamNet Đời sống',
      sourceName: 'VietnamNet',
      rssUrl: 'https://vietnamnet.vn/rss/doi-song.rss',
      category: 'Lifestyle',
      hostHint: 'vietnamnet.vn',
      pathKeywords: ['doi-song'],
    ),
    RssFeedSource(
      id: 'tuoitre_tech',
      label: 'Tuổi Trẻ Công nghệ',
      sourceName: 'Tuổi Trẻ',
      rssUrl: 'https://tuoitre.vn/rss/cong-nghe.rss',
      category: 'Technology',
      hostHint: 'tuoitre.vn',
      pathKeywords: ['cong-nghe', 'nhip-song-so'],
    ),
    RssFeedSource(
      id: 'vnexpress_business',
      label: 'VnExpress Kinh doanh',
      sourceName: 'VnExpress',
      rssUrl: 'https://vnexpress.net/rss/kinh-doanh.rss',
      category: 'Business',
      hostHint: 'vnexpress.net',
      pathKeywords: ['kinh-doanh'],
    ),
  ];

  final Map<String, _CachedFeedBucket> _feedCache = {};
  final Set<String> _shownSessionUrls = <String>{};
  final Map<String, String> _lastPickedUrlByFeed = {};
  final math.Random _random = math.Random();

  /// Hook cho phép mock HTTP request và thời gian trong unit/widget test.
  @visibleForTesting
  Future<http.Response> Function(Uri uri, Map<String, String> headers)?
      httpGetOverride;

  @visibleForTesting
  DateTime Function()? nowOverride;

  @visibleForTesting
  void resetForTest({bool clearOverrides = false}) {
    _feedCache.clear();
    _shownSessionUrls.clear();
    _lastPickedUrlByFeed.clear();
    if (clearOverrides) {
      httpGetOverride = null;
      nowOverride = null;
    }
  }

  DateTime get _now => nowOverride != null ? nowOverride!() : DateTime.now();

  /// Ánh xạ chuyên mục -> kênh RSS mặc định tương ứng.
  static RssFeedSource sourceForCategory(String category) {
    final norm = category.trim().toLowerCase();
    for (final s in quickTrySources) {
      if (s.category.toLowerCase() == norm) return s;
    }
    return quickTrySources.first;
  }

  /// Tìm nguồn RSS phù hợp với URL trang chủ hoặc trang danh mục người dùng dán vào.
  static RssFeedSource? findMatchingSourceForUrl(
    String rawUrl, {
    String? fallbackCategory,
  }) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.host.isEmpty) return null;

    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    final path = uri.path.toLowerCase();

    // Ưu tiên khớp chính xác cả host và từ khóa chuyên mục trong đường dẫn
    for (final source in quickTrySources) {
      if (host.endsWith(source.hostHint)) {
        for (final kw in source.pathKeywords) {
          if (path.contains(kw)) return source;
        }
      }
    }

    // Nếu khớp host báo lớn nhưng đường dẫn là trang chủ hoặc chuyên mục khác
    final hostMatches =
        quickTrySources.where((s) => host.endsWith(s.hostHint)).toList();
    if (hostMatches.isNotEmpty) {
      if (fallbackCategory != null) {
        for (final s in hostMatches) {
          if (s.category.toLowerCase() == fallbackCategory.trim().toLowerCase()) {
            return s;
          }
        }
      }
      return hostMatches.first;
    }

    // Fallback theo từ khóa chuyên mục phổ biến
    if (path.contains('the-gioi') || path.contains('world')) {
      return sourceForCategory('World');
    }
    if (path.contains('doi-song') || path.contains('lifestyle')) {
      return sourceForCategory('Lifestyle');
    }
    if (path.contains('cong-nghe') || path.contains('tech')) {
      return sourceForCategory('Technology');
    }
    if (path.contains('kinh-doanh') || path.contains('business')) {
      return sourceForCategory('Business');
    }
    if (path.contains('khoa-hoc') || path.contains('science')) {
      return sourceForCategory('Science');
    }

    return null;
  }

  Future<http.Response> _performGet(
    Uri uri, {
    required Duration timeout,
  }) async {
    if (httpGetOverride != null) {
      return await httpGetOverride!(uri, rssHeaders).timeout(timeout);
    }
    return await http.get(uri, headers: rssHeaders).timeout(timeout);
  }

  /// Giải mã các thực thể HTML phổ biến & ký tự số trong RSS XML/HTML.
  static String unescapeHtml(String input) {
    if (input.isEmpty) return '';
    var text = input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—')
        .replaceAll('&lsquo;', '‘')
        .replaceAll('&rsquo;', '’')
        .replaceAll('&ldquo;', '“')
        .replaceAll('&rdquo;', '”')
        .replaceAll('&hellip;', '...');

    text = text.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    return text;
  }

  static const Set<String> _nonArticleExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.svg',
    '.mp4',
    '.mp3',
    '.wav',
    '.m4a',
    '.avi',
    '.mov',
    '.pdf',
    '.zip',
    '.rss',
    '.xml',
    '.css',
    '.js',
  };

  static const List<String> _blockedPathSegments = [
    'video',
    'videos',
    'podcast',
    'podcasts',
    'audio',
    'radio',
    'emagazine',
    'infographic',
    'infographics',
    'anh',
    'photo',
    'photos',
    'clip',
    'tv',
    'live',
    'tag',
    'tags',
    'topic',
    'topics',
    'tac-gia',
    'author',
    'tim-kiem',
    'search',
    'rss',
    'category',
  ];

  static const List<String> _blockedDomains = [
    'youtube.com',
    'youtu.be',
    'vimeo.com',
    'tiktok.com',
    'facebook.com',
    'fb.com',
    'instagram.com',
    'twitter.com',
    'x.com',
    'open.spotify.com',
  ];

  /// Kiểm tra một URL có phải trang chủ hoặc trang chuyên mục nông hay không.
  static bool isLikelyCategoryOrIndexUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return true;

    final segments = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
    if (segments.isEmpty) return true; // Trang chủ root '/'

    final lastRaw = segments.last.toLowerCase();
    final hasArticleExt = lastRaw.endsWith('.html') ||
        lastRaw.endsWith('.htm') ||
        lastRaw.endsWith('.chn');

    final slugWithoutExt = hasArticleExt
        ? lastRaw.replaceFirst(RegExp(r'\.(html?|chn)$'), '')
        : lastRaw;

    // Slug chứa dãy số ID (thường gặp trên VnExpress, Dân Trí, Tuổi Trẻ, VietnamNet...)
    final bool hasArticleNumericId = RegExp(r'(?:^|[-_.])\d{4,}(?:$|[-_.])').hasMatch(slugWithoutExt) ||
        RegExp(r'\d{5,}').hasMatch(slugWithoutExt);

    if (hasArticleNumericId && slugWithoutExt.length >= 8) {
      return false;
    }

    final hyphenWords = slugWithoutExt
        .split(RegExp(r'[-_]'))
        .where((w) => w.isNotEmpty)
        .toList();

    // Đường dẫn chỉ có 1 cấp và không có ID số, ít hơn 4 từ -> gần như chắc chắn là trang chuyên mục
    // Ví dụ: /doi-song, /the-gioi.htm, /nhip-song-so.htm, /khoa-hoc
    if (segments.length == 1 && hyphenWords.length <= 3) {
      return true;
    }

    // Đường dẫn 2 cấp không có đuôi bài viết, không ID, slug cuối quá ngắn -> thường là tiểu mục
    if (segments.length == 2 && !hasArticleExt && hyphenWords.length <= 2) {
      return true;
    }

    // Ví dụ dạng /category/tech hoặc /chuyen-muc/doi-song
    if (segments.isNotEmpty &&
        (_blockedPathSegments.contains(segments.first.toLowerCase()) ||
            segments.first.toLowerCase() == 'chuyen-muc')) {
      if (!hasArticleNumericId && !hasArticleExt) return true;
    }

    return false;
  }

  /// Kiểm tra liên kết có phải bài báo chi tiết hợp lệ (loại trang chuyên mục, video, podcast...).
  static bool isValidDetailArticleUrl(String rawUrl, {String? title}) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return false;
    }

    final hostLower = uri.host.toLowerCase();
    final pathLower = uri.path.toLowerCase();

    if (_blockedDomains.any((d) => hostLower == d || hostLower.endsWith('.$d'))) {
      return false;
    }
    if (hostLower.startsWith('video.') ||
        hostLower.startsWith('podcast.') ||
        hostLower.startsWith('tv.') ||
        hostLower.startsWith('media.')) {
      return false;
    }

    for (final ext in _nonArticleExtensions) {
      if (pathLower.endsWith(ext)) return false;
    }

    for (final seg in uri.pathSegments) {
      final normSeg = seg.trim().toLowerCase();
      if (_blockedPathSegments.contains(normSeg)) return false;
    }

    if (title != null && title.trim().isNotEmpty) {
      final tLower = title.trim().toLowerCase();
      if (tLower.startsWith('video:') ||
          tLower.startsWith('[video]') ||
          tLower.startsWith('podcast:') ||
          tLower.startsWith('[podcast]') ||
          tLower.startsWith('infographic:') ||
          tLower.startsWith('[infographic]') ||
          tLower.startsWith('ảnh:') ||
          tLower.startsWith('watch:')) {
        return false;
      }
    }

    return !isLikelyCategoryOrIndexUrl(trimmed);
  }

  /// Phân tích RSS XML (`<item>`) thành danh sách `RssResolvedArticle` chỉ gồm các bài báo chi tiết.
  static List<RssResolvedArticle> parseRssItems(
    String xml, {
    required String sourceName,
    required String category,
    required String rssUrl,
  }) {
    if (xml.trim().isEmpty) return const [];

    final itemMatches = RegExp(
      r'<item(?:\s[^>]*)?>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xml);

    final baseUri = Uri.tryParse(rssUrl);
    final items = <RssResolvedArticle>[];
    final seenLinks = <String>{};

    for (final m in itemMatches) {
      final body = m.group(1) ?? '';

      String rawLink = '';
      final linkMatch = RegExp(
        r'<link[^>]*>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</link>',
        caseSensitive: false,
      ).firstMatch(body);
      if (linkMatch != null) {
        rawLink = unescapeHtml((linkMatch.group(1) ?? '')).trim();
      }
      if (rawLink.isEmpty) {
        final hrefMatch = RegExp(
          r'''<link[^>]+href=["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(body);
        if (hrefMatch != null) {
          rawLink = unescapeHtml((hrefMatch.group(1) ?? '')).trim();
        }
      }
      if (rawLink.isEmpty) continue;

      if (rawLink.startsWith('/') && baseUri != null && baseUri.hasAuthority) {
        rawLink = baseUri.resolve(rawLink).toString();
      }

      // Loại bỏ query tracking rác (utm_*, fbclid) để tránh trùng URL cùng 1 bài
      final parsedLink = Uri.tryParse(rawLink);
      if (parsedLink == null) continue;
      final cleanLink = parsedLink.hasQuery &&
              parsedLink.queryParameters.keys
                  .every((k) => k.startsWith('utm_') || k == 'fbclid')
          ? parsedLink.replace(query: '').toString().replaceFirst(RegExp(r'\?$'), '')
          : rawLink;

      final titleMatch = RegExp(
        r'<title[^>]*>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</title>',
        caseSensitive: false,
      ).firstMatch(body);
      final title = unescapeHtml(
        (titleMatch?.group(1) ?? '').replaceAll(RegExp(r'<[^>]+>'), ' '),
      ).replaceAll(RegExp(r'\s+'), ' ').trim();

      if (title.isEmpty) continue;
      if (!isValidDetailArticleUrl(cleanLink, title: title)) continue;
      if (!seenLinks.add(cleanLink)) continue;

      final pubDateMatch = RegExp(
        r'<(?:pubDate|published|updated)(?:\s[^>]*)?>(?:<!\[CDATA\[)?([\s\S]*?)(?:\]\]>)?</(?:pubDate|published|updated)>',
        caseSensitive: false,
      ).firstMatch(body);
      final pubDate = unescapeHtml(pubDateMatch?.group(1) ?? '').trim();

      items.add(
        RssResolvedArticle(
          title: title,
          link: cleanLink,
          pubDate: pubDate,
          sourceName: sourceName,
          category: category,
          rssUrl: rssUrl,
        ),
      );
    }

    return items;
  }

  /// Tải và cache danh sách bài báo RSS trong 12 phút (timeout 8 giây).
  Future<List<RssResolvedArticle>> getFeedItems(
    RssFeedSource source, {
    bool forceRefresh = false,
  }) async {
    final now = _now;
    final cached = _feedCache[source.rssUrl];
    if (!forceRefresh &&
        cached != null &&
        cached.items.isNotEmpty &&
        now.difference(cached.fetchedAt) < cacheTtl) {
      return cached.items;
    }

    final uri = Uri.parse(source.rssUrl);
    http.Response response;
    try {
      response = await _performGet(uri, timeout: rssTimeout);
    } on TimeoutException catch (_) {
      if (cached != null && cached.items.isNotEmpty) return cached.items;
      throw Exception('Quá thời gian chờ tải RSS từ ${source.sourceName} (8 giây).');
    } on SocketException catch (_) {
      if (cached != null && cached.items.isNotEmpty) return cached.items;
      throw Exception('Không thể kết nối mạng tới kênh RSS ${source.sourceName}.');
    } catch (e) {
      if (cached != null && cached.items.isNotEmpty) return cached.items;
      throw Exception('Lỗi khi tải RSS ${source.sourceName}: $e');
    }

    if (response.statusCode != 200) {
      if (cached != null && cached.items.isNotEmpty) return cached.items;
      throw Exception(
        'Kênh RSS ${source.sourceName} phản hồi mã lỗi ${response.statusCode}.',
      );
    }

    String xml;
    try {
      xml = utf8.decode(response.bodyBytes, allowMalformed: true);
    } catch (_) {
      xml = response.body;
    }

    final parsed = parseRssItems(
      xml,
      sourceName: source.sourceName,
      category: source.category,
      rssUrl: source.rssUrl,
    );

    if (parsed.isEmpty) {
      if (cached != null && cached.items.isNotEmpty) return cached.items;
      throw Exception('Không tìm thấy bài báo chi tiết hợp lệ trong RSS của ${source.sourceName}.');
    }

    _feedCache[source.rssUrl] = _CachedFeedBucket(
      fetchedAt: now,
      items: parsed,
    );
    return parsed;
  }

  /// Chọn một bài báo chưa xuất hiện liên tiếp từ kênh RSS đã cho.
  Future<RssResolvedArticle> pickArticleForSource(
    RssFeedSource source, {
    String? excludeUrl,
    bool preferLatest = false,
  }) async {
    final items = await getFeedItems(source);
    return _pickFromPool(
      items,
      feedKey: source.rssUrl,
      excludeUrl: excludeUrl,
      preferLatest: preferLatest,
    );
  }

  /// Chọn một bài báo từ kênh RSS tương ứng với chuyên mục được chọn.
  Future<RssResolvedArticle> pickArticleForCategory(
    String category, {
    String? excludeUrl,
    bool preferLatest = false,
  }) async {
    final source = sourceForCategory(category);
    return await pickArticleForSource(
      source,
      excludeUrl: excludeUrl,
      preferLatest: preferLatest,
    );
  }

  RssResolvedArticle _pickFromPool(
    List<RssResolvedArticle> items, {
    required String feedKey,
    String? excludeUrl,
    bool preferLatest = false,
  }) {
    if (items.isEmpty) {
      throw Exception('Danh sách bài báo RSS đang trống.');
    }

    final lastUrl = excludeUrl ?? _lastPickedUrlByFeed[feedKey];
    var candidates = items
        .where((item) =>
            item.link != lastUrl && !_shownSessionUrls.contains(item.link))
        .toList();

    // Khi người dùng đã xoay vòng hết pool trong phiên -> reset riêng pool này nhưng vẫn tránh lặp lại ngay bài vừa xem
    if (candidates.isEmpty) {
      final poolLinks = items.map((e) => e.link).toSet();
      _shownSessionUrls.removeAll(poolLinks);
      candidates = items.where((item) => item.link != lastUrl).toList();
    }

    if (candidates.isEmpty) {
      candidates = List<RssResolvedArticle>.from(items);
    }

    final RssResolvedArticle chosen;
    if (preferLatest) {
      chosen = candidates.first;
    } else {
      // Ưu tiên chọn trong top 8 bài mới nhất để luôn tươi mới và đa dạng
      final topWindow = math.min(candidates.length, 8);
      chosen = candidates[_random.nextInt(topWindow)];
    }

    _shownSessionUrls.add(chosen.link);
    _lastPickedUrlByFeed[feedKey] = chosen.link;
    return chosen;
  }

  /// Quét danh sách liên kết `<a href="...">` dẫn đến bài báo chi tiết bên trong trang danh mục HTML.
  static List<String> scanDetailArticleLinksFromHtml(
    String html, {
    required Uri baseUri,
  }) {
    if (html.trim().isEmpty || baseUri.host.isEmpty) return const [];

    final cleaned = html
        .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<nav[^>]*>[\s\S]*?</nav>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<footer[^>]*>[\s\S]*?</footer>', caseSensitive: false), '');

    final anchorRegex = RegExp(
      r'''<a\b[^>]*href\s*=\s*["']([^"'#]+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );

    final baseHostNorm = baseUri.host.toLowerCase().replaceFirst('www.', '');
    final scoredLinks = <MapEntry<String, int>>[];
    final seen = <String>{};

    for (final m in anchorRegex.allMatches(cleaned)) {
      final rawHref = unescapeHtml((m.group(1) ?? '')).trim();
      if (rawHref.isEmpty ||
          rawHref.startsWith('javascript:') ||
          rawHref.startsWith('mailto:') ||
          rawHref.startsWith('tel:')) {
        continue;
      }

      Uri resolved;
      try {
        resolved = baseUri.resolve(rawHref);
      } catch (_) {
        continue;
      }

      final urlStr = resolved.toString();
      if (!isValidDetailArticleUrl(urlStr)) continue;

      final linkHost = resolved.host.toLowerCase().replaceFirst('www.', '');
      // Giữ liên kết cùng báo / cùng domain để không lạc sang quảng cáo ngoài
      if (linkHost != baseHostNorm && !linkHost.endsWith('.$baseHostNorm')) {
        continue;
      }

      final cleanAnchorText = unescapeHtml(
        (m.group(2) ?? '').replaceAll(RegExp(r'<[^>]+>'), ' '),
      ).replaceAll(RegExp(r'\s+'), ' ').trim();

      if (!seen.add(urlStr)) continue;

      int score = 0;
      if (urlStr.endsWith('.html') || urlStr.endsWith('.htm')) score += 20;
      if (RegExp(r'\d{5,}').hasMatch(resolved.path)) score += 20;
      if (cleanAnchorText.length >= 25) score += 15;
      scoredLinks.add(MapEntry(urlStr, score));
    }

    scoredLinks.sort((a, b) => b.value.compareTo(a.value));
    return scoredLinks.map((e) => e.key).toList();
  }

  /// Trích xuất URL RSS từ thẻ `<link rel="alternate" type="application/rss+xml" ...>` nếu trang có khai báo.
  static String? extractAlternateRssUrl(String html, {required Uri baseUri}) {
    final m = RegExp(
      r'''<link[^>]+type=["']application/rss\+xml["'][^>]*href=["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(html) ??
        RegExp(
          r'''<link[^>]+href=["']([^"']+)["'][^>]*type=["']application/rss\+xml["']''',
          caseSensitive: false,
        ).firstMatch(html);
    if (m == null) return null;
    final href = unescapeHtml((m.group(1) ?? '')).trim();
    if (href.isEmpty) return null;
    try {
      return baseUri.resolve(href).toString();
    } catch (_) {
      return null;
    }
  }

  /// Trích xuất tiêu đề bài viết từ HTML (`og:title` / `twitter:title` / `<title>`).
  static String extractPageTitle(String html, {String fallbackHost = ''}) {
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

    String raw = '';
    if (ogTitleMatch != null) {
      raw = ogTitleMatch.group(1) ?? '';
    } else {
      final titleMatch = RegExp(
        r'<title[^>]*>(.*?)</title>',
        caseSensitive: false,
        dotAll: true,
      ).firstMatch(html);
      if (titleMatch != null) {
        raw = titleMatch.group(1) ?? '';
      }
    }
    final clean = unescapeHtml(raw).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isNotEmpty) return clean;
    return fallbackHost.isNotEmpty ? 'Bài báo từ $fallbackHost' : '';
  }

  static String _extractBalancedContainer(
    String html,
    RegExp openTagRegex,
    String tagName,
  ) {
    final openMatch = openTagRegex.firstMatch(html);
    if (openMatch == null) return '';

    final startIdx = openMatch.start;
    final tagRegex = RegExp('</?$tagName\\b[^>]*>', caseSensitive: false);
    int depth = 0;
    for (final m in tagRegex.allMatches(html, startIdx)) {
      final token = m.group(0)!;
      if (token.startsWith('</')) {
        depth--;
        if (depth == 0) {
          return html.substring(startIdx, m.end);
        }
      } else {
        depth++;
      }
    }
    return '';
  }

  /// Trích xuất đoạn văn sạch ưu tiên vùng nội dung báo chí Việt Nam & Quốc tế.
  static List<String> extractCleanBodyParagraphs(String html) {
    if (html.trim().isEmpty) return const [];

    String targetSection = '';

    // 1. Vùng nội dung bài viết đặc trưng của báo Việt Nam & Quốc tế (balanced tag depth)
    final containerSelectors = <MapEntry<RegExp, String>>[
      MapEntry(
        RegExp(
          r'''<article\b[^>]*class\s*=\s*["'][^"']*(?:fck_detail|singular-container|detail-content|article-body|content__article-body)[^"']*["'][^>]*>''',
          caseSensitive: false,
        ),
        'article',
      ),
      MapEntry(
        RegExp(
          r'''<div\b[^>]*class\s*=\s*["'][^"']*(?:fck_detail|singular-content|detail-content|maincontent|article-body|content__article-body|dt-news__content|cms-body)[^"']*["'][^>]*>''',
          caseSensitive: false,
        ),
        'div',
      ),
      MapEntry(
        RegExp(
          r'''<div\b[^>]*id\s*=\s*["'](?:main-detail-body|maincontent|article-body)["'][^>]*>''',
          caseSensitive: false,
        ),
        'div',
      ),
      MapEntry(
        RegExp(
          r'''<article\b[^>]*itemprop\s*=\s*["']articleBody["'][^>]*>''',
          caseSensitive: false,
        ),
        'article',
      ),
      MapEntry(
        RegExp(
          r'''<div\b[^>]*itemprop\s*=\s*["']articleBody["'][^>]*>''',
          caseSensitive: false,
        ),
        'div',
      ),
    ];

    for (final selector in containerSelectors) {
      final chunk = _extractBalancedContainer(html, selector.key, selector.value);
      if (chunk.trim().length > 180) {
        targetSection = chunk;
        break;
      }
    }

    if (targetSection.isEmpty) {
      final mainChunk = _extractBalancedContainer(
        html,
        RegExp(r'<main\b[^>]*>', caseSensitive: false),
        'main',
      );
      if (mainChunk.trim().isNotEmpty) {
        targetSection = mainChunk;
      } else {
        final bodyChunk = _extractBalancedContainer(
          html,
          RegExp(r'<body\b[^>]*>', caseSensitive: false),
          'body',
        );
        targetSection = bodyChunk.isNotEmpty ? bodyChunk : html;
      }
    }

    final cleaned = targetSection
        .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<header[^>]*>[\s\S]*?</header>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<footer[^>]*>[\s\S]*?</footer>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<nav[^>]*>[\s\S]*?</nav>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<aside[^>]*>[\s\S]*?</aside>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<form[^>]*>[\s\S]*?</form>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<figcaption[^>]*>[\s\S]*?</figcaption>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

    final pMatches = RegExp(r'<p[^>]*>([\s\S]*?)</p>', caseSensitive: false)
        .allMatches(cleaned);
    final rawParagraphs = <String>[];
    final seen = <String>{};

    for (final match in pMatches) {
      final inner = match.group(1) ?? '';
      final textOnly = inner.replaceAll(RegExp(r'<[^>]+>'), ' ');
      final unescaped = unescapeHtml(textOnly).replaceAll(RegExp(r'\s+'), ' ').trim();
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

      if (seen.add(lower)) {
        rawParagraphs.add(unescaped);
      }
    }

    return rawParagraphs.take(20).toList();
  }

  static int countWords(Iterable<String> paragraphs) {
    final text = paragraphs.join(' ').trim();
    if (text.isEmpty) return 0;
    return text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }

  Future<String> _fetchHtmlString(Uri uri) async {
    http.Response response;
    try {
      response = await _performGet(uri, timeout: pageFetchTimeout);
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

    try {
      return utf8.decode(response.bodyBytes, allowMalformed: true);
    } catch (_) {
      return response.body;
    }
  }

  /// Smart URL Safety Guard:
  /// - Kiểm tra xem URL có phải trang chủ/chuyên mục hoặc trang có nội dung < 150 từ không.
  /// - Nếu là trang chuyên mục/nông, tự động dò RSS tương ứng hoặc link bài báo trong trang
  ///   để chọn bài chi tiết mới nhất (>= 150 từ) trước khi cho phép gửi AI/Gemini.
  /// - Nếu vẫn không tìm thấy nội dung bài báo hợp lệ, ném lỗi tiếng Việt rõ ràng để hủy sớm.
  Future<UrlSafetyGuardResult> resolveAndGuardArticleUrl({
    required String rawUrl,
    required String category,
  }) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      throw Exception('Đường dẫn URL không hợp lệ: $rawUrl');
    }

    final bool looksLikeIndex = isLikelyCategoryOrIndexUrl(uri.toString());
    String initialHtml = '';
    List<String> initialParagraphs = const [];
    int initialWordCount = 0;

    try {
      initialHtml = await _fetchHtmlString(uri);
      initialParagraphs = extractCleanBodyParagraphs(initialHtml);
      initialWordCount = countWords(initialParagraphs);
    } catch (e) {
      // Nếu bản thân URL là trang chuyên mục và lỗi nhẹ, vẫn thử cứu bằng RSS trước khi fail
      if (!looksLikeIndex) rethrow;
    }

    // Trường hợp 1: URL chi tiết hợp lệ & đủ nội dung thực (>= 150 từ)
    if (!looksLikeIndex && initialWordCount >= minArticleWordCount) {
      return UrlSafetyGuardResult(
        originalUrl: uri.toString(),
        resolvedUrl: uri.toString(),
        html: initialHtml,
        resolvedTitle: extractPageTitle(initialHtml, fallbackHost: uri.host),
        paragraphs: initialParagraphs,
        wordCount: initialWordCount,
        wasAutoResolved: false,
      );
    }

    // Trường hợp 2: URL có vẻ là trang chủ/chuyên mục hoặc bài rút gọn (< 150 từ)
    if (looksLikeIndex || initialWordCount < minArticleWordCount) {
      final candidateEntries = <_ResolutionCandidate>[];

      // 2a. Thử kênh RSS khớp sẵn với domain/đường dẫn
      final matchedSource = findMatchingSourceForUrl(
        uri.toString(),
        fallbackCategory: category,
      );
      if (matchedSource != null) {
        try {
          final rssItems = await getFeedItems(matchedSource);
          for (final item in rssItems.take(4)) {
            candidateEntries.add(
              _ResolutionCandidate(url: item.link, title: item.title),
            );
          }
        } catch (_) {}
      }

      // 2b. Thử thẻ <link rel="alternate" type="application/rss+xml"> trên trang vừa tải
      if (initialHtml.isNotEmpty) {
        final altRssUrl = extractAlternateRssUrl(initialHtml, baseUri: uri);
        if (altRssUrl != null) {
          try {
            final res = await _performGet(Uri.parse(altRssUrl), timeout: rssTimeout);
            if (res.statusCode == 200) {
              final xml = utf8.decode(res.bodyBytes, allowMalformed: true);
              final altItems = parseRssItems(
                xml,
                sourceName: uri.host,
                category: category,
                rssUrl: altRssUrl,
              );
              for (final item in altItems.take(4)) {
                if (!candidateEntries.any((c) => c.url == item.link)) {
                  candidateEntries.add(
                    _ResolutionCandidate(url: item.link, title: item.title),
                  );
                }
              }
            }
          } catch (_) {}
        }

        // 2c. Quét trực tiếp các thẻ <a href="..."> chi tiết trong HTML của trang chuyên mục
        if (looksLikeIndex) {
          final scannedLinks = scanDetailArticleLinksFromHtml(
            initialHtml,
            baseUri: uri,
          );
          for (final link in scannedLinks.take(4)) {
            if (!candidateEntries.any((c) => c.url == link)) {
              candidateEntries.add(_ResolutionCandidate(url: link));
            }
          }
        }
      }

      // Kiểm chứng từng ứng viên xem có đúng bài báo đủ nội dung (>= 150 từ) không
      for (final candidate in candidateEntries) {
        if (candidate.url == uri.toString()) continue;
        try {
          final candidateUri = Uri.parse(candidate.url);
          final candidateHtml = await _fetchHtmlString(candidateUri);
          final paras = extractCleanBodyParagraphs(candidateHtml);
          final words = countWords(paras);
          if (words >= minArticleWordCount && paras.isNotEmpty) {
            final title = candidate.title ??
                extractPageTitle(candidateHtml, fallbackHost: candidateUri.host);
            return UrlSafetyGuardResult(
              originalUrl: uri.toString(),
              resolvedUrl: candidate.url,
              html: candidateHtml,
              resolvedTitle: title,
              paragraphs: paras,
              wordCount: words,
              wasAutoResolved: true,
            );
          }
        } catch (_) {
          continue;
        }
      }
    }

    if (looksLikeIndex) {
      throw Exception(
        'Đường dẫn này là trang chuyên mục hoặc trang chủ và chưa tìm thấy bài báo chi tiết hợp lệ để dịch. Vui lòng chọn một bài từ nút gợi ý hoặc dán link bài viết cụ thể.',
      );
    }

    throw Exception(
      'Nội dung bài báo quá ngắn hoặc bị chặn cào dữ liệu (chỉ trích xuất được $initialWordCount/$minArticleWordCount từ tối thiểu). Hệ thống đã dừng trước khi gọi AI để tránh lãng phí hạn mức.',
    );
  }
}

class _ResolutionCandidate {
  final String url;
  final String? title;

  const _ResolutionCandidate({required this.url, this.title});
}
