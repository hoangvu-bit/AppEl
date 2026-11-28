import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/url_translator_screen.dart';
import 'package:app_english/screens/word_match_game_screen.dart';
import 'package:app_english/services/article_service.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/services/rss_article_resolver.dart';
import 'package:app_english/widgets/end_of_article_practice_card.dart';

String _buildLongVietnameseArticleHtml({
  required String title,
  int paragraphWords = 55,
  int paragraphCount = 4,
}) {
  final sampleClause =
      'Nghiên cứu khoa học công nghệ mới tại Việt Nam giúp nâng cao năng suất nông nghiệp bền vững và bảo vệ môi trường xanh sạch đẹp';
  final words = sampleClause.split(' ');
  final buffer = StringBuffer();
  for (int p = 0; p < paragraphCount; p++) {
    buffer.write('<p class="Normal">');
    for (int i = 0; i < paragraphWords; i++) {
      buffer.write(words[(i + p) % words.length]);
      buffer.write(' ');
    }
    buffer.write('</p>');
  }

  return '''
  <html>
    <head>
      <meta property="og:title" content="$title" />
      <title>$title</title>
    </head>
    <body>
      <header><nav><a href="/doi-song">Đời sống</a></nav></header>
      <article class="fck_detail">
        <div class="nested-box"><p>Chú thích ảnh ngắn</p></div>
        ${buffer.toString()}
      </article>
    </body>
  </html>
  ''';
}

const String _sampleVietnamNetRss = '''
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <title>VietnamNet Đời sống</title>
    <item>
      <title><![CDATA[Video: Khoảnh khắc ấn tượng cuối tuần]]></title>
      <link>https://vietnamnet.vn/video/khoanh-khac-an-tuong-2340001.html</link>
      <pubDate>Sat, 28 Nov 2026 09:00:00 +0700</pubDate>
    </item>
    <item>
      <title><![CDATA[Mục Đời sống]]></title>
      <link>https://vietnamnet.vn/doi-song</link>
      <pubDate>Sat, 28 Nov 2026 08:50:00 +0700</pubDate>
    </item>
    <item>
      <title><![CDATA[Bí quyết sống khỏe mỗi sáng giúp tăng sức bền &amp; tinh thần]]></title>
      <link>https://vietnamnet.vn/bi-quyet-song-khoe-moi-sang-2349101.html?utm_source=rss</link>
      <pubDate>Sat, 28 Nov 2026 08:30:00 +0700</pubDate>
    </item>
    <item>
      <title><![CDATA[Xu hướng du lịch chậm đang lan tỏa mạnh tại Đông Nam Á]]></title>
      <link>https://vietnamnet.vn/xu-huong-du-lich-cham-2349102.html</link>
      <pubDate>Sat, 28 Nov 2026 07:45:00 +0700</pubDate>
    </item>
  </channel>
</rss>
''';

const String _sampleTuoiTreTechRss = '''
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title><![CDATA[Thế hệ chip AI tiết kiệm năng lượng chính thức ra mắt]]></title>
      <link>https://tuoitre.vn/the-he-chip-ai-tiet-kiem-nang-luong-20261128091234567.htm</link>
      <pubDate>Sat, 28 Nov 2026 09:15:00 +0700</pubDate>
    </item>
    <item>
      <title><![CDATA[Chuyên mục Nhịp sống số]]></title>
      <link>https://tuoitre.vn/nhip-song-so.htm</link>
      <pubDate>Sat, 28 Nov 2026 08:00:00 +0700</pubDate>
    </item>
  </channel>
</rss>
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RssArticleResolver.instance.resetForTest(clearOverrides: true);
  });

  tearDown(() {
    RssArticleResolver.instance.resetForTest(clearOverrides: true);
  });

  group('RssArticleResolver & Smart URL Safety Guard', () {
    test('parses RSS items, strips UTM query params, and rejects category/video URLs', () {
      final items = RssArticleResolver.parseRssItems(
        _sampleVietnamNetRss,
        sourceName: 'VietnamNet',
        category: 'Lifestyle',
        rssUrl: 'https://vietnamnet.vn/rss/doi-song.rss',
      );

      expect(items.length, 2);
      expect(items[0].link, 'https://vietnamnet.vn/bi-quyet-song-khoe-moi-sang-2349101.html');
      expect(items[0].title, 'Bí quyết sống khỏe mỗi sáng giúp tăng sức bền & tinh thần');
      expect(items[1].link, 'https://vietnamnet.vn/xu-huong-du-lich-cham-2349102.html');

      expect(RssArticleResolver.isLikelyCategoryOrIndexUrl('https://vietnamnet.vn/doi-song'), isTrue);
      expect(RssArticleResolver.isLikelyCategoryOrIndexUrl('https://dantri.com.vn/the-gioi.htm'), isTrue);
      expect(RssArticleResolver.isLikelyCategoryOrIndexUrl('https://tuoitre.vn/nhip-song-so.htm'), isTrue);
      expect(RssArticleResolver.isLikelyCategoryOrIndexUrl('https://vnexpress.net/'), isTrue);
      expect(
        RssArticleResolver.isValidDetailArticleUrl(
          'https://vnexpress.net/phat-hien-hoa-thach-khung-long-moi-4821093.html',
        ),
        isTrue,
      );
      expect(
        RssArticleResolver.isValidDetailArticleUrl('https://vietnamnet.vn/podcast/tam-su-12345.html'),
        isFalse,
      );
    });

    test('caches RSS items for 12 minutes and avoids immediate repeats across swaps', () async {
      DateTime fakeNow = DateTime(2026, 11, 28, 10, 0);
      int fetchCount = 0;

      RssArticleResolver.instance.nowOverride = () => fakeNow;
      RssArticleResolver.instance.httpGetOverride = (uri, headers) async {
        fetchCount++;
        return http.Response.bytes(utf8.encode(_sampleVietnamNetRss), 200);
      };

      final source = RssArticleResolver.sourceForCategory('Lifestyle');
      final first = await RssArticleResolver.instance.pickArticleForSource(source);
      final second = await RssArticleResolver.instance.pickArticleForSource(
        source,
        excludeUrl: first.link,
      );

      expect(fetchCount, 1); // Cached on 2nd pick
      expect(first.link != second.link, isTrue);

      // Advance past 12-minute TTL -> refreshes feed
      fakeNow = fakeNow.add(const Duration(minutes: 13));
      await RssArticleResolver.instance.pickArticleForSource(source);
      expect(fetchCount, 2);
    });

    test('Smart URL Safety Guard auto-resolves category URL via matching RSS and validates >= 150 words', () async {
      final detailUrl = 'https://vietnamnet.vn/bi-quyet-song-khoe-moi-sang-2349101.html';

      RssArticleResolver.instance.httpGetOverride = (uri, headers) async {
        final s = uri.toString();
        if (s == 'https://vietnamnet.vn/rss/doi-song.rss') {
          return http.Response.bytes(utf8.encode(_sampleVietnamNetRss), 200);
        }
        if (s == 'https://vietnamnet.vn/doi-song') {
          return http.Response.bytes(
            utf8.encode('<html><body><nav><p>Tin mới trang chủ Đời sống</p></nav></body></html>'),
            200,
          );
        }
        if (s == detailUrl) {
          return http.Response.bytes(
            utf8.encode(
              _buildLongVietnameseArticleHtml(
                title: 'Bí quyết sống khỏe mỗi sáng',
                paragraphWords: 55,
                paragraphCount: 4,
              ),
            ),
            200,
          );
        }
        return http.Response('Not found', 404);
      };

      final guardResult = await RssArticleResolver.instance.resolveAndGuardArticleUrl(
        rawUrl: 'https://vietnamnet.vn/doi-song',
        category: 'Lifestyle',
      );

      expect(guardResult.wasAutoResolved, isTrue);
      expect(guardResult.resolvedUrl, detailUrl);
      expect(guardResult.wordCount, greaterThanOrEqualTo(150));
      expect(guardResult.resolvedTitle, isNotEmpty);
    });

    test('Smart URL Safety Guard aborts early on short stub page (< 150 words)', () async {
      RssArticleResolver.instance.httpGetOverride = (uri, headers) async {
        return http.Response.bytes(
          utf8.encode(
            '<html><body><article><p>Nội dung quá ngắn chỉ có vài chữ để thử nghiệm chặn quota AI.</p></article></body></html>',
          ),
          200,
        );
      };

      expect(
        () => RssArticleResolver.instance.resolveAndGuardArticleUrl(
          rawUrl: 'https://example.com/news/short-stub-article-99999.html',
          category: 'Technology',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('scanDetailArticleLinksFromHtml extracts same-host detail links from index HTML', () {
      const indexHtml = '''
      <html>
        <body>
          <nav><a href="/the-gioi">Thế giới</a></nav>
          <a href="https://other-ads.com/click-123456.html">Quảng cáo</a>
          <a href="/bi-quyet-du-lich-tiet-kiem-cuoi-nam-998877.html">Bí quyết du lịch tiết kiệm cuối năm cho gia đình trẻ</a>
        </body>
      </html>
      ''';

      final links = RssArticleResolver.scanDetailArticleLinksFromHtml(
        indexHtml,
        baseUri: Uri.parse('https://example.vn/doi-song'),
      );

      expect(
        links,
        ['https://example.vn/bi-quyet-du-lich-tiet-kiem-cuoi-nam-998877.html'],
      );
    });
  });

  group('UrlTranslatorScreen UX & Responsive Tests', () {
    testWidgets('Quick-try chip populates real URL, syncs category chip, and shuffles cleanly', (tester) async {
      RssArticleResolver.instance.httpGetOverride = (uri, headers) async {
        if (uri.toString() == 'https://vietnamnet.vn/rss/doi-song.rss') {
          return http.Response.bytes(utf8.encode(_sampleVietnamNetRss), 200);
        }
        if (uri.toString() == 'https://tuoitre.vn/rss/cong-nghe.rss') {
          return http.Response.bytes(utf8.encode(_sampleTuoiTreTechRss), 200);
        }
        return http.Response('Not found', 404);
      };

      await tester.pumpWidget(
        const MaterialApp(home: UrlTranslatorScreen()),
      );
      await tester.pumpAndSettle();

      // Tap quick-try VietnamNet Đời sống -> syncs Lifestyle category + populates real detail URL & preview strip
      await tester.tap(find.byKey(const ValueKey('quick_try_vietnamnet_lifestyle')));
      await tester.pumpAndSettle();

      final urlField = tester.widget<TextField>(find.byType(TextField).first);
      final firstPickedUrl = urlField.controller?.text ?? '';
      expect(firstPickedUrl, contains('vietnamnet.vn/'));
      expect(firstPickedUrl, isNot('https://vietnamnet.vn/doi-song'));
      expect(find.text('VIETNAMNET'), findsOneWidget);
      expect(find.byKey(const ValueKey('shuffle_article_button')), findsOneWidget);

      // Tap Đổi bài khác (Shuffle) -> picks the second distinct VietnamNet article
      await tester.tap(find.byKey(const ValueKey('shuffle_article_button')));
      await tester.pumpAndSettle();
      final secondPickedUrl = urlField.controller?.text ?? '';
      expect(secondPickedUrl, contains('vietnamnet.vn/'));
      expect(secondPickedUrl, isNot(firstPickedUrl));

      // Since current URL came from a preset, tapping Technology category chip auto-resolves a Technology article
      await tester.tap(find.byKey(const ValueKey('category_chip_Technology')));
      await tester.pumpAndSettle();
      expect(
        urlField.controller?.text,
        'https://tuoitre.vn/the-he-chip-ai-tiet-kiem-nang-luong-20261128091234567.htm',
      );
      expect(find.text('TUỔI TRẺ'), findsOneWidget);
    });

    testWidgets('UrlTranslatorScreen renders cleanly without overflow on 320px and 430px viewports', (tester) async {
      ArticleService.instance.articlesUpdateNotifier.value; // touch instance
      for (final size in const [Size(320, 640), Size(430, 932)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          const MaterialApp(home: UrlTranslatorScreen()),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Dịch Báo URL Bằng AI'), findsOneWidget);
        expect(find.text('Gợi ý bài'), findsOneWidget);

        // Also verify shared EndOfArticlePracticeCard renders zero overflow at 320px/430px
        final sampleArticle = Article(
          id: 'custom_test_1',
          titleEn: 'AI Grid Optimization Cuts Urban Peak Demand',
          category: 'Technology',
          imageUrl: '',
          contentEn: 'Engineers unveiled software to slash peak demand across city grids.',
          createdAt: DateTime.now().toIso8601String(),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: EndOfArticlePracticeCard(article: sampleArticle),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ôn nhanh bằng Game Ghép Từ'), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('EndOfArticlePracticeCard launches WordMatchGameScreen cleanly', (tester) async {
      await tester.runAsync(() async {
        await DictionaryService.instance.init();
        await DictionaryService.instance.loadTrackWords('business');
      });
      final sampleArticle = Article(
        id: 'custom_test_2',
        titleEn: 'Clean Solar Investments Rebound',
        category: 'Business',
        imageUrl: '',
        contentEn: 'Regional solar developers rebounded after policy changes sparked demand.',
        createdAt: DateTime.now().toIso8601String(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: EndOfArticlePracticeCard(article: sampleArticle),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('practice_article_word_match_button')));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(WordMatchGameScreen), findsOneWidget);
    });
  });
}
