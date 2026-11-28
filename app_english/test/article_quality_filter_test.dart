import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/services/article_service.dart';

void main() {
  group('Article Quality Gatekeeper & Hot Score Tests', () {
    test('rejects paywalled domains, social/media URLs, and non-article file extensions', () {
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.nytimes.com/2026/11/27/world/news.html'),
        isTrue,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.wsj.com/articles/market-rally'),
        isTrue,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.bloomberg.com/news/articles/tech'),
        isTrue,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://markets.ft.com/data/story'),
        isTrue,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.youtube.com/watch?v=12345'),
        isTrue,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://arxiv.org/pdf/2611.0001.pdf'),
        isTrue,
      );

      // Valid open journalism URLs pass domain filter
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.theguardian.com/technology/2026/nov/27/ai-chip'),
        isFalse,
      );
      expect(
        ArticleService.isPaywalledOrNonArticleUrl('https://www.npr.org/2026/11/27/science-story'),
        isFalse,
      );
    });

    test('rejects Watch/Video/Podcast/Live/Briefing titles cleanly', () {
      expect(ArticleService.isLowQualityTitle('Watch: Rocket launches from Florida'), isTrue);
      expect(ArticleService.isLowQualityTitle('Podcast: Future of clean energy'), isTrue);
      expect(ArticleService.isLowQualityTitle('Live updates: Global climate talks'), isTrue);
      expect(ArticleService.isLowQualityTitle('In pictures: Autumn around the world'), isTrue);
      expect(ArticleService.isLowQualityTitle('Morning briefing: Friday markets'), isTrue);

      expect(
        ArticleService.isLowQualityTitle('Scientists discover breakthrough battery chemistry'),
        isFalse,
      );
    });

    test('extractArticleContentFromHtml enforces 250-word and 4-paragraph threshold and strips boilerplate', () {
      const shortHtml = '''
<html>
  <head><meta property="og:image" content="https://cdn.example.com/short.jpg" /></head>
  <body>
    <article>
      <p>This is a brief summary paragraph that is far too short for bilingual reading practice.</p>
      <p>Sign up for our newsletter to get daily updates directly to your inbox.</p>
    </article>
  </body>
</html>
''';
      final shortResult = ArticleService.instance.extractArticleContentFromHtml(shortHtml);
      expect(shortResult['paragraphCount'], 1);
      expect((shortResult['wordCount'] as int) < 250, isTrue);

      final baseParagraph = List.filled(
        6,
        'Researchers developed a promising new artificial intelligence algorithm to optimize renewable grid storage.',
      ).join(' ');
      final richHtml = '''
<html>
  <head><meta property="og:image" content="https://cdn.example.com/rich.webp" /></head>
  <body>
    <nav><p>Navigation item that should never be extracted as article body text.</p></nav>
    <article>
      <header><p>Header notice that must be ignored completely by the body extractor.</p></header>
      <p>Section one: $baseParagraph</p>
      <p>Section two: $baseParagraph</p>
      <p>Section three: $baseParagraph</p>
      <p>Section four: $baseParagraph</p>
      <p>All rights reserved. Follow us on social media for daily breaking alerts and cookies policy updates.</p>
      <footer><p>Footer copyright notice for the publisher.</p></footer>
    </article>
  </body>
</html>
''';
      final richResult = ArticleService.instance.extractArticleContentFromHtml(richHtml);
      expect(richResult['paragraphCount'], 4);
      expect((richResult['wordCount'] as int) >= 250, isTrue);
      expect(richResult['imageUrl'], 'https://cdn.example.com/rich.webp');
      expect(richResult['hasValidImage'], isTrue);
      expect((richResult['contentEn'] as String).contains('All rights reserved'), isFalse);
      expect((richResult['contentEn'] as String).contains('Navigation item'), isFalse);
    });

    test('calculateHotScore ranks high-upvote 700-word AI article strictly above short generic RSS item', () {
      final now = DateTime.now();
      final viralAiScore = ArticleService.calculateHotScore(
        originType: 'reddit',
        viralScore: 2500,
        wordCount: 700,
        title: 'Breakthrough AI scientists unlock clean quantum energy future',
        hasValidImage: true,
        publishedAt: now.subtract(const Duration(hours: 3)),
      );

      final genericRssScore = ArticleService.calculateHotScore(
        originType: 'rss',
        viralScore: 50,
        wordCount: 280,
        title: 'Local council announces routine road repair schedule',
        hasValidImage: true,
        publishedAt: now.subtract(const Duration(days: 3)),
        isTopRssFeatured: false,
      );

      expect(viralAiScore, greaterThanOrEqualTo(65));
      expect(viralAiScore, greaterThan(genericRssScore));
    });

    test('Article.fromJson defaults hotScore to 0 for legacy bundled JSON', () {
      final legacy = Article.fromJson({
        'id': 'legacy_1',
        'title_en': 'Legacy Article',
        'category': 'World',
        'image_url': 'https://example.com/a.jpg',
        'content_en': 'Sample content',
        'created_at': '2026-11-16 10:00:00',
      });
      expect(legacy.hotScore, 0);
    });

    test('parseAlgoliaHnHits parses valid HN front-page hits and skips low-point/self/paywalled items', () {
      final decoded = {
        'hits': [
          {
            'title': 'Open-source LLM inference engine hits 2x speed',
            'url': 'https://arstechnica.com/tech/2026/11/open-llm',
            'points': 340,
            'num_comments': 92,
            'created_at': '2026-11-27T08:00:00Z',
          },
          {
            'title': 'Ask HN: Best books for systems programming?',
            'url': null,
            'points': 220,
            'num_comments': 45,
          },
          {
            'title': 'Minor blog post',
            'url': 'https://example.org/minor',
            'points': 45,
            'num_comments': 5,
          },
          {
            'title': 'Paywalled WSJ story',
            'url': 'https://www.wsj.com/articles/finance-update',
            'points': 410,
            'num_comments': 120,
          },
        ],
      };

      final hits = ArticleService.parseAlgoliaHnHits(decoded);
      expect(hits.length, 1);
      expect(hits.first['title'], 'Open-source LLM inference engine hits 2x speed');
      expect(hits.first['points'], 340);
      expect(hits.first['sourceName'], 'arstechnica.com');
    });

    test('extractBestImageUrl handles Reddit &amp; unescaping, RSS media:content width, JSON-LD, relative URLs, and junk rejection', () {
      // 1. Reddit preview unescaping
      final redditImg = ArticleService.extractBestImageUrl(
        redditPostData: {
          'preview': {
            'images': [
              {
                'source': {
                  'url': 'https://preview.redd.it/photo.jpg?width=1080&amp;format=pjpg&amp;auto=webp&amp;s=abc123',
                },
              },
            ],
          },
          'thumbnail': 'default',
        },
      );
      expect(
        redditImg,
        'https://preview.redd.it/photo.jpg?width=1080&format=pjpg&auto=webp&s=abc123',
      );

      // 2. Reddit invalid thumbnail rejected
      final redditNoThumb = ArticleService.extractBestImageUrl(
        redditPostData: {'thumbnail': 'self'},
      );
      expect(redditNoThumb, '');

      // 3. RSS <media:content> picks largest width
      const rssItem = '''
        <media:content url="https://cdn.guardian.com/small.jpg" width="300" />
        <media:content url="https://cdn.guardian.com/hero.jpg" width="1200" />
        <media:thumbnail url="https://cdn.guardian.com/thumb.jpg" />
      ''';
      expect(
        ArticleService.extractBestImageUrl(rssItemXml: rssItem, baseUrl: 'https://www.theguardian.com/world/1'),
        'https://cdn.guardian.com/hero.jpg',
      );

      // 4. JSON-LD "image" and relative URL resolution
      const jsonLdHtml = '''
        <html>
          <head>
            <script type="application/ld+json">
              {"@context": "https://schema.org", "@type": "NewsArticle", "image": {"@type": "ImageObject", "url": "/uploads/2026/cover.webp"}}
            </script>
          </head>
          <body></body>
        </html>
      ''';
      expect(
        ArticleService.extractBestImageUrl(html: jsonLdHtml, baseUrl: 'https://news.example.com/article/1'),
        'https://news.example.com/uploads/2026/cover.webp',
      );

      // 5. Protocol-relative URL & junk image rejection
      const junkAndHeroHtml = '''
        <html>
          <head>
            <meta property="og:image" content="https://site.com/assets/site-logo.svg" />
            <meta name="twitter:image" content="//cdn.site.com/images/hero-banner.jpg" />
          </head>
          <body>
            <img src="https://site.com/favicon.ico" />
          </body>
        </html>
      ''';
      expect(
        ArticleService.extractBestImageUrl(html: junkAndHeroHtml, baseUrl: 'https://site.com/post'),
        'https://cdn.site.com/images/hero-banner.jpg',
      );
      expect(ArticleService.isJunkImageUrl('https://site.com/images/favicon.ico'), isTrue);
      expect(ArticleService.isJunkImageUrl('data:image/png;base64,AAAA'), isTrue);
      expect(ArticleService.isJunkImageUrl('https://site.com/media/1x1-pixel.gif'), isTrue);
    });

    test('batchTranslateTitles joins/splits in 1 request and falls back cleanly on delimiter mismatch', () async {
      int callCount = 0;
      final batchResult = await ArticleService.batchTranslateTitles(
        ['Title One', 'Title Two', 'Title Three'],
        translatorFn: (text) async {
          callCount++;
          return text
              .replaceAll('Title One', 'Tiêu đề Một')
              .replaceAll('Title Two', 'Tiêu đề Hai')
              .replaceAll('Title Three', 'Tiêu đề Ba');
        },
      );
      expect(callCount, 1);
      expect(batchResult, ['Tiêu đề Một', 'Tiêu đề Hai', 'Tiêu đề Ba']);

      // Delimiter mismatch -> fallback to individual translations
      int fallbackCalls = 0;
      final fallbackResult = await ArticleService.batchTranslateTitles(
        ['Alpha', 'Beta', 'Gamma'],
        translatorFn: (text) async {
          fallbackCalls++;
          if (text.contains('APPEL_SEP')) {
            return 'Corrupted batch output without separators';
          }
          return 'VI:$text';
        },
      );
      expect(fallbackCalls, 4); // 1 batch attempt + 3 individual fallbacks
      expect(fallbackResult, ['VI:Alpha', 'VI:Beta', 'VI:Gamma']);
    });

    test('runWorkerPool respects concurrency and stops early at targetCount', () async {
      int processedCount = 0;
      final items = List.generate(12, (i) => i);
      final results = await ArticleService.runWorkerPool<int, String>(
        items: items,
        concurrency: 3,
        targetCount: 4,
        worker: (item) async {
          processedCount++;
          await Future.delayed(const Duration(milliseconds: 5));
          return 'item_$item';
        },
      );
      expect(results.length, 4);
      // Should stop early instead of processing all 12 items
      expect(processedCount, lessThanOrEqualTo(6));
    });

    test('RSS full-text fast-path preserves >= 4 paragraphs and >= 250 words directly from content:encoded', () {
      final para = List.filled(
        6,
        'Scientists at the research institute observed measurable improvements in solar battery longevity during field trials.',
      ).join(' ');
      final rssXml = '''
        <rss><channel><item>
          <title>Clean Energy Breakthrough in Grid Storage</title>
          <link>https://www.theguardian.com/science/2026/nov/27/grid-storage</link>
          <media:content url="https://i.guim.co.uk/img/media/energy.jpg" width="1000" />
          <content:encoded><![CDATA[
            <p>Paragraph 1: $para</p>
            <p>Paragraph 2: $para</p>
            <p>Paragraph 3: $para</p>
            <p>Paragraph 4: $para</p>
          ]]></content:encoded>
        </item></channel></rss>
      ''';

      final articles = ArticleService.instance.parseRssFeedXml(
        rssXml,
        sourceName: 'The Guardian',
        defaultCategory: 'Science',
      );
      expect(articles.length, 1);
      expect(articles.first.imageUrl, 'https://i.guim.co.uk/img/media/energy.jpg');
      expect(ArticleService.passesQualityLength(articles.first), isTrue);
    });

    test('compareArticlesByDateAndHot always ranks today articles strictly above yesterday regardless of hotScore', () {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));

      final yesterdayHot = Article(
        id: 'y_1',
        titleEn: 'Yesterday viral article',
        category: 'Technology',
        imageUrl: '',
        contentEn: 'Body',
        createdAt: yesterday.toIso8601String(),
        publishedAt: yesterday.toIso8601String(),
        hotScore: 105,
      );

      final todayModerate = Article(
        id: 't_1',
        titleEn: 'Today fresh article',
        category: 'Technology',
        imageUrl: '',
        contentEn: 'Body',
        createdAt: now.toIso8601String(),
        publishedAt: now.toIso8601String(),
        hotScore: 45,
      );

      final todayHotter = Article(
        id: 't_2',
        titleEn: 'Today hotter article',
        category: 'Technology',
        imageUrl: '',
        contentEn: 'Body',
        createdAt: now.toIso8601String(),
        publishedAt: now.toIso8601String(),
        hotScore: 90,
      );

      final list = [yesterdayHot, todayModerate, todayHotter]
        ..sort(ArticleService.compareArticlesByDateAndHot);

      expect(list.map((a) => a.id).toList(), ['t_2', 't_1', 'y_1']);
    });

    test('30-minute cooldown skips live fetch when recently refreshed and bypasses when forceRefresh is true', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final richBody = List.filled(
        6,
        'Researchers developed a breakthrough renewable battery storage architecture that improves grid stability.',
      ).join(' ');
      final validBody = '$richBody\n\n$richBody\n\n$richBody\n\n$richBody';

      int liveFetchCount = 0;
      Future<List<Article>> fakeLiveFetch() async {
        liveFetchCount++;
        return [
          Article(
            id: 'fresh_$liveFetchCount',
            titleEn: 'Fresh Article $liveFetchCount',
            category: 'Science',
            imageUrl: 'https://cdn.example.com/img.jpg',
            sourceUrl: 'https://example.com/fresh-$liveFetchCount',
            contentEn: validBody,
            createdAt: DateTime.now().toIso8601String(),
            publishedAt: DateTime.now().toIso8601String(),
            hotScore: 80,
          ),
        ];
      }

      // 1. Initial fetch (no timestamp yet) -> performs live fetch
      final first = await ArticleService.instance.fetchDailyArticles(
        liveFetcherForTest: fakeLiveFetch,
      );
      expect(liveFetchCount, 1);
      expect(first.length, 1);
      expect(ArticleService.instance.lastFetchSkippedByCooldown, isFalse);

      // 2. Immediate second fetch with forceRefresh: false -> skipped by 30-min cooldown
      final second = await ArticleService.instance.fetchDailyArticles(
        forceRefresh: false,
        liveFetcherForTest: fakeLiveFetch,
      );
      expect(liveFetchCount, 1);
      expect(second.length, 1);
      expect(ArticleService.instance.lastFetchSkippedByCooldown, isTrue);

      // 3. Fetch with forceRefresh: true -> bypasses cooldown
      final third = await ArticleService.instance.fetchDailyArticles(
        forceRefresh: true,
        liveFetcherForTest: fakeLiveFetch,
      );
      expect(liveFetchCount, 2);
      expect(third.first.id, 'fresh_2');
      expect(ArticleService.instance.lastFetchSkippedByCooldown, isFalse);
    });

    test('pruneArticlesForStorage enforces 50-article cap while preserving all bookmarked articles', () {
      final now = DateTime.now();
      final savedArticles = List.generate(
        5,
        (i) => Article(
          id: 'saved_$i',
          titleEn: 'Saved $i',
          category: 'World',
          imageUrl: '',
          contentEn: 'Body',
          createdAt: now.subtract(const Duration(days: 10)).toIso8601String(),
          publishedAt: now.subtract(const Duration(days: 10)).toIso8601String(),
          isBookmarked: true,
          hotScore: 10,
        ),
      );
      final feedArticles = List.generate(
        65,
        (i) => Article(
          id: 'feed_$i',
          titleEn: 'Feed $i',
          category: 'Technology',
          imageUrl: '',
          contentEn: 'Body',
          createdAt: now.toIso8601String(),
          publishedAt: now.toIso8601String(),
          isBookmarked: false,
          hotScore: 100 - i,
        ),
      );

      final pruned = ArticleService.pruneArticlesForStorage([
        ...savedArticles,
        ...feedArticles,
      ]);

      final prunedSaved = pruned.where((a) => a.isBookmarked).toList();
      final prunedFeed = pruned.where((a) => !a.isBookmarked).toList();

      expect(prunedSaved.length, 5);
      expect(prunedFeed.length, ArticleService.maxCachedArticles);
      expect(pruned.length, 55);
    });

    test('24-hour rejected-URL cache records bad URLs and auto-expires entries older than 24 hours', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final now = DateTime.now();
      final oldTime = now.subtract(const Duration(hours: 25));

      await ArticleService.instance.recordRejectedUrls(
        ['https://www.example.com/old-bad-article?utm_source=x'],
        nowOverride: oldTime,
      );
      await ArticleService.instance.recordRejectedUrls(
        ['https://www.example.com/recent-bad-article?fbclid=123'],
        nowOverride: now,
      );

      final active = await ArticleService.instance.getActiveRejectedUrls(nowOverride: now);
      expect(active.containsKey('https://example.com/recent-bad-article'), isTrue);
      expect(active.containsKey('https://example.com/old-bad-article'), isFalse);
    });
  });

  group('Unified 5-Day Sliding Window & 3-Tier Lifecycle Tests', () {
    Article makeArticle({
      required String id,
      required DateTime publishedAt,
      bool isBookmarked = false,
      DateTime? unbookmarkedAt,
      int hotScore = 50,
    }) {
      final body = List.filled(
        6,
        'Engineers designed a clean modular architecture to validate sliding window lifecycle rules reliably.',
      ).join(' ');
      return Article(
        id: id,
        titleEn: 'Title $id',
        category: 'Technology',
        imageUrl: 'https://cdn.example.com/$id.jpg',
        sourceUrl: 'https://example.com/$id',
        contentEn: '$body\n\n$body\n\n$body\n\n$body',
        createdAt: publishedAt.toIso8601String(),
        publishedAt: publishedAt.toIso8601String(),
        isBookmarked: isBookmarked,
        unbookmarkedAt: unbookmarkedAt,
        hotScore: hotScore,
      );
    }

    test('Unified 5-Day Window rejects >5 day candidates before scraping and prunes >5 day cached articles when online', () {
      final now = DateTime(2026, 11, 27, 12, 0);
      final within5Days = now.subtract(const Duration(days: 4, hours: 12));
      final olderThan5Days = now.subtract(const Duration(days: 5, hours: 2));

      expect(
        ArticleService.isWithinFeedWindow(within5Days.toIso8601String(), now: now),
        isTrue,
      );
      expect(
        ArticleService.isWithinFeedWindow(olderThan5Days.toIso8601String(), now: now),
        isFalse,
      );

      final articles = [
        makeArticle(id: 'recent_1', publishedAt: within5Days),
        makeArticle(id: 'old_1', publishedAt: olderThan5Days),
      ];

      final prunedOnline = ArticleService.pruneArticlesLifecycle(
        articles,
        now: now,
        isOnline: true,
      );
      expect(prunedOnline.map((a) => a.id).toList(), ['recent_1']);
    });

    test('50-Article Cap is strictly independent of 30 Immortal Bookmarks (total 80 preserved)', () {
      final now = DateTime(2026, 11, 27, 12, 0);
      final bookmarks = List.generate(
        30,
        (i) => makeArticle(
          id: 'bm_$i',
          publishedAt: now.subtract(const Duration(days: 30)),
          isBookmarked: true,
          hotScore: 10,
        ),
      );
      final regularFeed = List.generate(
        65,
        (i) => makeArticle(
          id: 'feed_$i',
          publishedAt: now.subtract(Duration(hours: i)),
          hotScore: 100 - i,
        ),
      );

      final pruned = ArticleService.pruneArticlesLifecycle(
        [...bookmarks, ...regularFeed],
        now: now,
        isOnline: true,
      );

      final retainedBookmarks = pruned.where((a) => a.isBookmarked).toList();
      final retainedFeed = pruned.where((a) => !a.isBookmarked).toList();

      expect(retainedBookmarks.length, 30);
      expect(retainedFeed.length, ArticleService.maxFeedArticles);
      expect(pruned.length, 80);
    });

    test('3-Day Unbookmark Grace Period keeps 14-day-old article for <3 days and expires it at >=3 days', () {
      final now = DateTime(2026, 11, 27, 12, 0);
      final oldPub = now.subtract(const Duration(days: 14));

      // Unbookmarked 2 days ago -> MUST BE KEPT
      final inGrace = makeArticle(
        id: 'grace_ok',
        publishedAt: oldPub,
        isBookmarked: false,
        unbookmarkedAt: now.subtract(const Duration(days: 2)),
      );

      // Unbookmarked exactly 3 days ago -> grace period expired -> PRUNED when online
      final graceExpired = makeArticle(
        id: 'grace_expired',
        publishedAt: oldPub,
        isBookmarked: false,
        unbookmarkedAt: now.subtract(const Duration(days: 3)),
      );

      final pruned = ArticleService.pruneArticlesLifecycle(
        [inGrace, graceExpired],
        now: now,
        isOnline: true,
      );

      expect(pruned.map((a) => a.id).toList(), ['grace_ok']);
    });

    test('Re-Bookmark Reset clears unbookmarkedAt back to null and restores permanent protection', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final now = DateTime(2026, 11, 27, 12, 0);
      final oldArticle = makeArticle(
        id: 'rebookmark_test',
        publishedAt: now.subtract(const Duration(days: 20)),
        isBookmarked: true,
      );

      // Seed favorite & daily cache then toggle off -> stamps unbookmarkedAt
      await ArticleService.instance.saveDailyArticles([oldArticle]);
      final initiallyBookmarked = await ArticleService.instance.toggleBookmark(
        'rebookmark_test',
        nowOverride: now,
      );
      // Since bookmarkSet was initially empty, first toggle turns it ON -> second toggle turns it OFF
      expect(initiallyBookmarked, isTrue);

      final afterUnbookmark = await ArticleService.instance.toggleBookmark(
        'rebookmark_test',
        nowOverride: now.add(const Duration(hours: 1)),
      );
      expect(afterUnbookmark, isFalse);

      var daily = await ArticleService.instance.getSavedDailyArticles();
      var target = daily.firstWhere((a) => a.id == 'rebookmark_test');
      expect(target.isBookmarked, isFalse);
      expect(target.unbookmarkedAt, isNotNull);

      // Re-bookmark -> clears unbookmarkedAt back to null and restores permanent protection
      final afterRebookmark = await ArticleService.instance.toggleBookmark(
        'rebookmark_test',
        nowOverride: now.add(const Duration(hours: 2)),
      );
      expect(afterRebookmark, isTrue);

      daily = await ArticleService.instance.getSavedDailyArticles();
      target = daily.firstWhere((a) => a.id == 'rebookmark_test');
      expect(target.isBookmarked, isTrue);
      expect(target.unbookmarkedAt, isNull);
    });

    test('15-Article Offline Safety Floor retains 15 most recent expired articles when offline', () {
      final now = DateTime(2026, 11, 27, 12, 0);
      // All 25 articles are older than 5 days (6..30 days old)
      final allExpired = List.generate(
        25,
        (i) => makeArticle(
          id: 'expired_$i',
          publishedAt: now.subtract(Duration(days: 6 + i)),
          hotScore: 80 - i,
        ),
      );

      final prunedOffline = ArticleService.pruneArticlesLifecycle(
        allExpired,
        now: now,
        isOnline: false,
      );
      expect(prunedOffline.length, ArticleService.minOfflineFloor);
      // Newest expired articles (days 6..20) should be retained first
      expect(prunedOffline.first.id, 'expired_0');
      expect(prunedOffline.last.id, 'expired_14');

      // When online, all expired regular feed articles are cleaned out
      final prunedOnline = ArticleService.pruneArticlesLifecycle(
        allExpired,
        now: now,
        isOnline: true,
      );
      expect(prunedOnline, isEmpty);
    });
  });
}
