import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/main.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/article_reader_screen.dart';
import 'package:app_english/screens/home_news_screen.dart';
import 'package:app_english/screens/splash_screen.dart';
import 'package:app_english/services/article_service.dart';
import 'package:app_english/services/dictionary_service.dart';

void main() {
  testWidgets('App renders SplashScreen then transitions into BilingualNewsAiApp main tabs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await ArticleService.instance.getWorkingBaseUrl(
        checkTimeout: const Duration(milliseconds: 50),
      );
      await DictionaryService.instance.init();
      final body = List.filled(
        6,
        'Editorial engineering relies on clean typography, subtle hairline borders, and high readability across mobile devices.',
      ).join(' ');
      final now = DateTime.now().toIso8601String();
      await ArticleService.instance.saveDailyArticles([
        Article(
          id: 'boot_test_1',
          titleEn: 'Editorial Launch Story',
          category: 'Technology',
          imageUrl: '',
          sourceUrl: 'https://www.npr.org/2026/11/28/launch',
          sourceName: 'NPR',
          contentEn: '$body\n\n$body\n\n$body\n\n$body',
          createdAt: now,
          publishedAt: now,
          isNew: true,
        ),
      ]);
    });

    await tester.pumpWidget(const BilingualNewsAiApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text(kAppBrandName), findsOneWidget);
    expect(find.byKey(const ValueKey('splash_fox_mascot')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    // Morph xong sang Stage 2: linh vật cáo vẫn hiện diện cùng form Đăng nhập / dùng thử
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('splash_fox_mascot')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth_guest_button')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('auth_guest_button')));
    await tester.tap(find.byKey(const ValueKey('auth_guest_button')));
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Tin Tức & Báo Song Ngữ'), findsOneWidget);
  });

  group('ArticleService Client-Side RSS & Networking Tests', () {
    test('browserHeaders includes realistic Pixel 8 Android 14 headers', () {
      expect(ArticleService.browserHeaders['User-Agent'], contains('Pixel 8'));
      expect(
        ArticleService.browserHeaders['Accept'],
        contains('application/rss+xml'),
      );
      expect(ArticleService.browserHeaders['Accept-Language'], isNotEmpty);
    });

    test('parseRssFeedXml parses both RSS <item> and Atom <entry> feeds cleanly', () {
      const sampleRss = '''
<?xml version="1.0" encoding="UTF-8" ?>
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
  <channel>
    <item>
      <title><![CDATA[OpenAI launches new AI tools &amp; updates]]></title>
      <link>https://techcrunch.com/2026/11/27/ai-tools</link>
      <description><![CDATA[<p>A fast mobile update for developers.</p>]]></description>
      <pubDate>Fri, 27 Nov 2026 07:15:00 +0000</pubDate>
      <media:content url="https://cdn.example.com/thumb.webp" />
    </item>
  </channel>
</rss>
''';
      final rssArticles = ArticleService.instance.parseRssFeedXml(
        sampleRss,
        sourceName: 'TechCrunch',
        defaultCategory: 'Technology',
      );
      expect(rssArticles.length, 1);
      expect(rssArticles.first.titleEn, 'OpenAI launches new AI tools & updates');
      expect(rssArticles.first.imageUrl, 'https://cdn.example.com/thumb.webp');
      expect(rssArticles.first.sourceName, 'TechCrunch');
      expect(rssArticles.first.category, 'Technology');

      const sampleAtom = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>Global climate summit reaches agreement</title>
    <link rel="alternate" href="https://www.theguardian.com/world/climate-summit" />
    <summary>Leaders signed a new clean energy pact.</summary>
    <updated>2026-11-27T08:00:00Z</updated>
  </entry>
</feed>
''';
      final atomArticles = ArticleService.instance.parseRssFeedXml(
        sampleAtom,
        sourceName: 'The Guardian',
        defaultCategory: 'World',
      );
      expect(atomArticles.length, 1);
      expect(atomArticles.first.sourceUrl, 'https://www.theguardian.com/world/climate-summit');
      expect(atomArticles.first.category, 'Science');
    });

    test('getWorkingBaseUrl returns null promptly when backend is offline', () async {
      SharedPreferences.setMockInitialValues({});
      final sw = Stopwatch()..start();
      final url = await ArticleService.instance.getWorkingBaseUrl(
        checkTimeout: const Duration(milliseconds: 250),
      );
      sw.stop();
      expect(url, isNull);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });

  group('Editorial UI Responsive Viewport & Zero-Overflow Tests', () {
    testWidgets('HomeNewsScreen & ArticleReaderScreen render cleanly on 320px and 430px viewports', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      final now = DateTime.now();
      final body = List.filled(
        6,
        'Editorial engineering relies on clean typography, subtle hairline borders, and high readability across mobile devices.',
      ).join(' ');
      final sampleArticles = [
        Article(
          id: 'hero_1',
          titleEn: 'Breakthrough Clean Energy Storage Scales Across Urban Microgrids Worldwide',
          titleVi: 'Công nghệ lưu trữ năng lượng sạch bứt phá trên lưới điện đô thị toàn cầu',
          category: 'Technology',
          imageUrl: '',
          sourceUrl: 'https://www.npr.org/2026/11/28/clean-grid',
          sourceName: 'NPR Technology',
          contentEn: '$body\n\n$body\n\n$body\n\n$body',
          highlightWords: const ['microgrids', 'typography', 'storage'],
          createdAt: now.toIso8601String(),
          publishedAt: now.toIso8601String(),
          isNew: true,
          hotScore: 95,
        ),
        Article(
          id: 'list_2',
          titleEn: 'International Research Teams Map Deep Ocean Biodiversity Corridors',
          titleVi: 'Các nhóm nghiên cứu quốc tế lập bản đồ hành lang đa dạng sinh học đại dương',
          category: 'Science',
          imageUrl: '',
          sourceUrl: 'https://www.bbc.co.uk/news/science-1',
          sourceName: 'BBC Science',
          contentEn: '$body\n\n$body\n\n$body\n\n$body',
          createdAt: now.toIso8601String(),
          publishedAt: now.toIso8601String(),
          hotScore: 72,
        ),
      ];
      await ArticleService.instance.saveDailyArticles(sampleArticles);

      for (final size in const [Size(320, 640), Size(430, 932)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(const MaterialApp(home: HomeNewsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('TOP #1'), findsOneWidget);
        if (find.text('#2').evaluate().isEmpty) {
          final feedScrollable = find
              .descendant(
                of: find.byType(RefreshIndicator),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.text('#2'),
            220,
            scrollable: feedScrollable,
          );
          await tester.pumpAndSettle();
        }
        expect(find.text('#2'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(home: ArticleReaderScreen(article: sampleArticles.first)),
        );
        await tester.pumpAndSettle();

        expect(find.text(sampleArticles.first.titleEn), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
