import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/main.dart';
import 'package:app_english/services/article_service.dart';

void main() {
  testWidgets('App renders BilingualNewsAiApp test', (WidgetTester tester) async {
    await tester.pumpWidget(const BilingualNewsAiApp());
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
}
