import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/main.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/home_news_screen.dart';
import 'package:app_english/screens/vocab_deck_detail_screen.dart';
import 'package:app_english/screens/vocab_track_topics_screen.dart';
import 'package:app_english/screens/word_match_game_screen.dart';
import 'package:app_english/screens/word_match_setup_screen.dart';
import 'package:app_english/services/article_service.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/services/vocab_matcher_service.dart';
import 'package:app_english/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'vocab_last_opened_track': 'news_beats',
    });
    await ArticleService.instance.getWorkingBaseUrl(
      checkTimeout: const Duration(milliseconds: 50),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'vocab_last_opened_track': 'news_beats',
    });
    VocabMatcherService.instance.resetIndexForTest();
    await DictionaryService.instance.init();
  });

  const fillerParagraph =
      'Global policy researchers, technology engineers, and financial analysts reviewed quarterly infrastructure benchmarks across regional networks while tracking clean energy deployment, supply chain resilience, semiconductor fabrication yields, cross-border digital commerce growth, and long-term industrial investments across major metropolitan hubs and emerging innovation corridors around the world today.';

  String buildValidArticleBody(String leadSentence) {
    return '$leadSentence $fillerParagraph\n\n$fillerParagraph\n\n$fillerParagraph\n\n$fillerParagraph\n\n$fillerParagraph\n\n$fillerParagraph';
  }

  group('Core Loop Interconnected Redesign Tests', () {
    testWidgets('HomeNewsScreen computes Reading Readiness pill and supports initialCategory filter across 320px/430px', (tester) async {
      VocabMatcherService.instance.indexDefinitions(const [
        WordDefinition(
          word: 'microgrids',
          lemma: 'microgrid',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'lưới điện vi mô',
          exampleEn: '',
          exampleVi: '',
          deckId: 'news_core_essentials',
        ),
        WordDefinition(
          word: 'breakthrough',
          lemma: 'breakthrough',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'đột phá',
          exampleEn: '',
          exampleVi: '',
          deckId: 'headline_english_essentials',
        ),
      ]);

      final now = DateTime.now().toIso8601String();
      await ArticleService.instance.saveDailyArticles([
        Article(
          id: 'tech_readiness_1',
          titleEn: 'Urban Microgrids Deliver Clean Energy Breakthrough',
          titleVi: 'Lưới điện đô thị tạo đột phá năng lượng sạch',
          category: 'Technology',
          imageUrl: '',
          sourceUrl: 'https://techcrunch.com/2026/11/28/microgrids',
          sourceName: 'TechCrunch',
          contentEn: buildValidArticleBody(
            'Urban microgrids powered regional grids after a breakthrough in clean storage capacity across major metropolitan centers.',
          ),
          createdAt: now,
          publishedAt: now,
          isNew: true,
          hotScore: 90,
        ),
        Article(
          id: 'biz_readiness_2',
          titleEn: 'Retail Markets Steady Before Holiday Quarter',
          titleVi: 'Thị trường bán lẻ ổn định trước quý lễ hội',
          category: 'Business',
          imageUrl: '',
          sourceUrl: 'https://bloomberg.com/2026/11/28/retail',
          sourceName: 'Bloomberg',
          contentEn: buildValidArticleBody(
            'Retail inventories stabilized across key commercial hubs as analysts tracked consumer demand growth.',
          ),
          createdAt: now,
          publishedAt: now,
          hotScore: 70,
        ),
      ]);

      for (final size in const [Size(320, 640), Size(430, 932)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomeNewsScreen(
              key: ValueKey('home_$size'),
              initialCategory: 'Technology',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Urban Microgrids Deliver Clean Energy Breakthrough'), findsOneWidget);
        expect(find.text('Retail Markets Steady Before Holiday Quarter'), findsNothing);
        expect(find.byKey(const ValueKey('readiness_pill_tech_readiness_1')), findsOneWidget);
        expect(find.textContaining('Hiểu ~'), findsWidgets);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('VocabTrackTopicsScreen showcases Bento news tracks & 5 News Beats with reading-oriented metrics', (tester) async {
      await tester.runAsync(() async {
        await DictionaryService.instance.loadDeckIndex();
      });

      for (final size in const [Size(320, 640), Size(430, 932)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: VocabTrackTopicsScreen(
              key: ValueKey('topics_$size'),
              initialCategory: 'news_beats',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('bento_track_tab_news_core')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_track_tab_headline_english')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_track_tab_news_beats')), findsOneWidget);

        expect(find.byKey(const ValueKey('bento_beat_card_technology')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_beat_card_business')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_beat_card_world')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_beat_card_science')), findsOneWidget);
        expect(find.byKey(const ValueKey('bento_beat_card_lifestyle')), findsOneWidget);
        expect(find.textContaining('từ khóa mục Công nghệ'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('bento_beat_card_technology')));
        await tester.pumpAndSettle();
        expect(find.text('Tech, Data & Cybersecurity'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('VocabDeckDetailScreen flips word card smoothly and "Đọc báo chuyên mục này" jumps to filtered Home News tab', (tester) async {
      final now = DateTime.now().toIso8601String();
      await ArticleService.instance.saveDailyArticles([
        Article(
          id: 'tech_jump_1',
          titleEn: 'AI Chips Accelerate Cloud Inference Worldwide',
          titleVi: 'Chip AI tăng tốc suy luận đám mây toàn cầu',
          category: 'Technology',
          imageUrl: '',
          sourceUrl: 'https://techcrunch.com/2026/11/28/ai-chips',
          sourceName: 'TechCrunch',
          contentEn: buildValidArticleBody(
            'Semiconductor teams scaled AI chips for low-latency cloud workloads across distributed compute clusters.',
          ),
          createdAt: now,
          publishedAt: now,
          hotScore: 88,
        ),
        Article(
          id: 'world_jump_2',
          titleEn: 'Global Ports Sign Maritime Corridor Accord',
          titleVi: 'Các cảng toàn cầu ký hiệp ước hành lang hàng hải',
          category: 'World',
          imageUrl: '',
          sourceUrl: 'https://reuters.com/2026/11/28/ports',
          sourceName: 'Reuters',
          contentEn: buildValidArticleBody(
            'Shipping authorities signed a green maritime corridor pact connecting major transoceanic terminals.',
          ),
          createdAt: now,
          publishedAt: now,
          hotScore: 76,
        ),
      ]);

      await tester.runAsync(() async {
        await DictionaryService.instance.loadDeckIndex();
      });
      final techDeck = DictionaryService.instance.getDecksByCategory('technology').first;
      await tester.runAsync(() async {
        await DictionaryService.instance.loadDeckWords(techDeck);
      });

      await tester.pumpWidget(const BilingualNewsAiApp());
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('auth_guest_button')));
      await tester.tap(find.byKey(const ValueKey('auth_guest_button')));
      await tester.pumpAndSettle();

      // Switch to Từ vựng tab -> open News Beats -> open Technology deck
      await tester.tap(find.text('Từ vựng'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('track_card_news_beats')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('track_card_news_beats')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('bento_beat_card_technology')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(ValueKey('deck_card_${techDeck.id}')),
        180,
        scrollable: find
            .descendant(
              of: find.byType(VocabTrackTopicsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(ValueKey('deck_card_${techDeck.id}')));
      await tester.pumpAndSettle();

      expect(find.byType(VocabDeckDetailScreen), findsOneWidget);
      expect(find.text('Đọc báo chuyên mục này'), findsOneWidget);

      final detailScrollable = find
          .descendant(
            of: find.byType(VocabDeckDetailScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // Verify 3D flip animation on first vocabulary card
      final firstFlipButton = find
          .descendant(
            of: find.byType(VocabDeckDetailScreen),
            matching: find.byIcon(Icons.flip_rounded),
          )
          .first;
      await tester.scrollUntilVisible(
        firstFlipButton,
        200,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(firstFlipButton);
      await tester.pumpAndSettle();
      expect(find.text('GHI NHỚ NHANH'), findsOneWidget);

      // Scroll back to header CTA and tap "Đọc báo chuyên mục này"
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('read_category_news_button')),
        -300,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('read_category_news_button')));
      await tester.pumpAndSettle();

      // Verify popped back to MainNavigationScreen tab 0 filtered to Technology
      expect(find.byType(VocabDeckDetailScreen), findsNothing);
      expect(find.text('AI Chips Accelerate Cloud Inference Worldwide'), findsOneWidget);
      expect(find.text('Global Ports Sign Maritime Corridor Accord'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WordMatchSetupScreen & WordMatchGameScreen(customWords) render without overflow on 320px/430px', (tester) async {
      final customWords = List.generate(
        5,
        (i) => WordDefinition(
          word: 'headline_$i',
          lemma: 'headline_$i',
          phonetic: '/h/',
          partOfSpeech: 'verb',
          meaningVi: 'nghĩa_tiêu_đề_$i',
          exampleEn: '',
          exampleVi: '',
        ),
      );

      for (final size in const [Size(320, 640), Size(430, 932)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: WordMatchSetupScreen(
              customWords: customWords,
              customTitle: 'Bài báo mẫu',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Bài báo mẫu'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: WordMatchGameScreen(
              customWords: customWords,
              customTitle: 'Bài báo mẫu',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('0 / 5 cặp'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
