import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/home_news_screen.dart';
import 'package:app_english/screens/saved_articles_screen.dart';
import 'package:app_english/screens/saved_words_list_screen.dart';
import 'package:app_english/screens/saved_words_screen.dart';
import 'package:app_english/screens/splash_screen.dart';
import 'package:app_english/screens/url_translator_screen.dart';
import 'package:app_english/services/article_service.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/services/rss_article_resolver.dart';
import 'package:app_english/theme/app_theme.dart';
import 'package:app_english/widgets/end_of_article_practice_card.dart';
import 'package:app_english/widgets/mascot_widget.dart';
import 'package:app_english/widgets/word_lookup_bottom_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ArticleService.instance.getWorkingBaseUrl(
      checkTimeout: const Duration(milliseconds: 50),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    RssArticleResolver.instance.resetForTest(clearOverrides: true);
    await DictionaryService.instance.init();
  });

  tearDown(() {
    RssArticleResolver.instance.resetForTest(clearOverrides: true);
  });

  String buildValidArticleBody(String lead) {
    const filler =
        'Global policy researchers, technology engineers, and financial analysts reviewed quarterly infrastructure benchmarks across regional networks while tracking clean energy deployment, supply chain resilience, semiconductor fabrication yields, cross-border digital commerce growth, and long-term industrial investments across major metropolitan hubs and emerging innovation corridors around the world today.';
    return '$lead $filler\n\n$filler\n\n$filler\n\n$filler\n\n$filler\n\n$filler';
  }

  group('Scoop Mascot Assets, Modes & 5 Integration Touchpoints', () {
    test('All 5 mascot PNG assets (including fox_splash) exist and load cleanly from rootBundle', () async {
      for (final pose in ScoopPose.values) {
        final data = await rootBundle.load(MascotWidget.assetPathForPose(pose));
        expect(data.lengthInBytes, greaterThan(0));
      }
      final splashData = await rootBundle.load('assets/image/mascot/fox_splash.png');
      expect(splashData.lengthInBytes, greaterThan(0));
    });

    testWidgets('MascotWidget renders all motion modes and fires interactiveTap callback', (tester) async {
      int tapCount = 0;
      for (final mode in MascotMotionMode.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: MascotWidget(
                  pose: ScoopPose.idle,
                  mode: mode,
                  size: 88,
                  animateEntrance: true,
                  onTap: mode == MascotMotionMode.interactiveTap ? () => tapCount++ : null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MascotWidget), findsOneWidget);
        if (mode == MascotMotionMode.interactiveTap) {
          await tester.tap(find.byType(MascotWidget));
          await tester.pumpAndSettle();
          expect(tapCount, 1);
        }
      }
    });

    testWidgets('SplashScreen morphs continuously Splash -> Login with ONE persistent fox, immediate glow, auth UI, and parallel init', (tester) async {
      bool initCompleted = false;
      final initCompleter = Completer<void>();

      for (final size in const [Size(320, 640), Size(360, 740), Size(768, 1024)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = FakeViewPadding.zero;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('splash_app_$size'),
            theme: AppTheme.lightTheme,
            home: SplashScreen(
              key: ValueKey('splash_$size'),
              minimumDuration: const Duration(milliseconds: 1500),
              onInitialize: () async {
                initCompleted = true;
              },
              nextScreenBuilder: () => const Scaffold(
                key: ValueKey('next_shell_screen'),
                body: Center(child: Text('Main Shell Loaded')),
              ),
            ),
          ),
        );

        // At t = 0.0 (frame 1): single persistent glowing fox & NEWSFOX visible immediately with warm halo already bright
        final foxFinder = find.byKey(const ValueKey('splash_fox_mascot'));
        expect(foxFinder, findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.byType(AnimatedSwitcher), findsNothing);
        expect(find.byType(AnimatedCrossFade), findsNothing);
        expect(find.ancestor(of: foxFinder, matching: find.byType(Opacity)), findsNothing);
        final splashFades = find.descendant(
          of: find.byType(SplashScreen),
          matching: find.byType(FadeTransition),
        );
        expect(splashFades, findsOneWidget);
        expect(tester.widget<FadeTransition>(splashFades).key, const ValueKey('splash_halo_opacity'));
        expect(find.byKey(const ValueKey('splash_halo_repaint_boundary')), findsOneWidget);
        expect(find.byKey(const ValueKey('splash_mascot_repaint_boundary')), findsOneWidget);
        expect(find.text(kAppBrandName), findsOneWidget);
        expect(find.text(kAppBrandSubtitle), findsOneWidget);

        final foxElement = tester.element(foxFinder);
        var haloFade = tester.widget<FadeTransition>(find.byKey(const ValueKey('splash_halo_opacity')));
        var haloScale = tester.widget<ScaleTransition>(find.byKey(const ValueKey('splash_halo_scale')));
        expect(haloFade.opacity.value, 1.0);
        expect(haloScale.scale.value, closeTo(1.04, 0.01));

        // Gentle radiant halo breathing while staying lit around the EXACT same fox Element
        await tester.pump(const Duration(milliseconds: 550));
        expect(tester.element(foxFinder), same(foxElement));
        expect(haloFade.opacity.value, 1.0);
        expect(haloScale.scale.value, greaterThan(1.08));

        var scaffold = tester.widget<Scaffold>(find.descendant(of: find.byType(SplashScreen), matching: find.byType(Scaffold)));
        expect(scaffold.backgroundColor, const Color(0xFFF9D976));

        // Ensure mascot sits directly without decorative card/circle clip, locks cacheWidth, and declares non-empty errorBuilder
        expect(
          find.ancestor(of: foxFinder, matching: find.byType(ClipOval)),
          findsNothing,
        );
        expect(
          find.ancestor(of: foxFinder, matching: find.byType(Card)),
          findsNothing,
        );

        final img = tester.widget<Image>(foxFinder);
        final expectedWidth = (size.width * 0.52).clamp(172.0, 260.0).clamp(132.0, size.height * 0.42);
        expect(img.width, expectedWidth);
        expect(img.image, isA<ResizeImage>());
        expect((img.image as ResizeImage).width, SplashScreen.mascotCacheWidth);
        expect(img.gaplessPlayback, isTrue);
        expect(img.errorBuilder, isNotNull);
        expect(tester.takeException(), isNull);

        // Complete Stage 1 glow (600ms left) + Stage 2 continuous morph (700ms) -> SAME SplashScreen & SAME fox Element
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pumpAndSettle();

        expect(find.byType(SplashScreen), findsOneWidget);
        expect(foxFinder, findsOneWidget);
        expect(tester.element(foxFinder), same(foxElement));

        scaffold = tester.widget<Scaffold>(find.descendant(of: find.byType(SplashScreen), matching: find.byType(Scaffold)));
        expect(scaffold.backgroundColor, AppColors.authPaperCream);

        // Persistent fox AND its warm glowing halo have glided up together into top header area for Login stage
        final foxCenter = tester.getCenter(foxFinder);
        final haloCenter = tester.getCenter(find.byKey(const ValueKey('splash_halo_repaint_boundary')));
        expect(foxCenter.dy, lessThan(size.height * 0.30));
        expect(haloCenter.dy, closeTo(foxCenter.dy, 1.0));

        // Verify Sign In / Sign Up segmented toggle & inline validation
        expect(find.byKey(const ValueKey('auth_email_field')), findsOneWidget);
        expect(find.byKey(const ValueKey('auth_password_field')), findsOneWidget);
        expect(find.byKey(const ValueKey('auth_confirm_password_field')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('auth_tab_sign_up')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth_confirm_password_field')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('auth_tab_sign_in')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth_confirm_password_field')), findsNothing);

        // Keyboard-aware check: simulate open keyboard -> fox shrinks cleanly without overflow
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();

        // Enter main app via guest option
        await tester.ensureVisible(find.byKey(const ValueKey('auth_guest_button')));
        await tester.tap(find.byKey(const ValueKey('auth_guest_button')));
        await tester.pumpAndSettle();

        expect(initCompleted, isTrue);
        expect(find.byType(SplashScreen), findsNothing);
        expect(find.text('Main Shell Loaded'), findsOneWidget);
        final shellCtx = tester.element(find.byKey(const ValueKey('next_shell_screen')));
        expect(Navigator.of(shellCtx).canPop(), isFalse);
      }

      // Verify auth transition waits for parallel init even if init finishes after morph + tap
      tester.view.physicalSize = const Size(360, 740);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('splash_app_delayed'),
          home: SplashScreen(
            minimumDuration: const Duration(milliseconds: 1500),
            onInitialize: () => initCompleter.future,
            nextScreenBuilder: () => const Scaffold(body: Text('Done After Init')),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auth_guest_button')));
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);
      initCompleter.complete();
      await tester.pumpAndSettle();
      expect(find.text('Done After Init'), findsOneWidget);

      tester.view.resetViewInsets();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('HomeNewsScreen keeps news feed completely clean without mascot banner or pop-out card', (tester) async {
      final now = DateTime.now().toIso8601String();
      await ArticleService.instance.saveDailyArticles([
        Article(
          id: 'clean_home_1',
          titleEn: 'Clean Microgrids Cut Urban Peak Load',
          titleVi: 'Lưới điện sạch giảm tải giờ cao điểm đô thị',
          category: 'Technology',
          imageUrl: '',
          sourceUrl: 'https://techcrunch.com/2026/11/28/clean-home',
          sourceName: 'TechCrunch',
          contentEn: buildValidArticleBody('Microgrids rebounded cleanly across city districts.'),
          createdAt: now,
          publishedAt: now,
          isNew: true,
          hotScore: 95,
        ),
      ]);

      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HomeNewsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home_scoop_greeting_banner')), findsNothing);
      expect(find.byType(MascotWidget), findsNothing);
      expect(find.text('Clean Microgrids Cut Urban Peak Load'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Touchpoint 2: UrlTranslatorScreen displays floating Scoop idle mascot while translating at 360dp', (tester) async {
      final completer = Completer<http.Response>();
      RssArticleResolver.instance.httpGetOverride = (uri, headers) => completer.future;

      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const UrlTranslatorScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'https://vnexpress.net/bai-bao-test-scoop-123456.html',
      );
      await tester.pump();

      await tester.tap(find.text('TẠO BÀI BÁO TIẾNG ANH'));
      await tester.pump();

      expect(find.byKey(const ValueKey('url_translation_loading_card')), findsOneWidget);
      final loadingScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('url_loading_scoop_mascot')),
      );
      expect(loadingScoop.pose, ScoopPose.idle);
      expect(loadingScoop.mode, MascotMotionMode.float);
      expect(find.text('Scoop đang lướt qua bài báo...'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Cleanly complete pending network mock before test disposal
      completer.complete(http.Response('Not found', 404));
      await tester.pump();
      await tester.pumpAndSettle();
      if (find.text('Đã hiểu').evaluate().isNotEmpty) {
        await tester.tap(find.text('Đã hiểu'));
        await tester.pumpAndSettle();
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Touchpoint 3 & 5: WordLookupBottomSheet shows peeking Scoop and EndOfArticlePracticeCard shows celebrate Scoop', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;

      const def = WordDefinition(
        word: 'slash',
        lemma: 'slash',
        phonetic: '/slæʃ/',
        partOfSpeech: 'verb',
        meaningVi: 'cắt giảm mạnh',
        exampleEn: 'Firms slash operating expenses.',
        exampleVi: 'Các hãng cắt giảm mạnh chi phí vận hành.',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: WordLookupBottomSheet(definition: def),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final peekScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('lookup_sheet_scoop_peek')),
      );
      expect(peekScoop.pose, ScoopPose.idle);
      expect(peekScoop.mode, MascotMotionMode.peek);
      expect(find.text('Lưu để ôn'), findsOneWidget);
      expect(find.text('Đã thuộc'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final article = Article(
        id: 'end_card_scoop_test',
        titleEn: 'Grid Innovation Article',
        category: 'Technology',
        imageUrl: '',
        contentEn: buildValidArticleBody('Engineers slash peak grid waste across hubs.'),
        createdAt: DateTime.now().toIso8601String(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: EndOfArticlePracticeCard(article: article),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final endCardScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('end_of_article_scoop_avatar')),
      );
      expect(endCardScoop.pose, ScoopPose.celebrate);
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Touchpoint 4: SavedArticles, SavedWords personal & SavedWordsList empty states show Scoop search & Explore CTA at 360dp', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;

      // SavedArticlesScreen empty state (allow async rootBundle check in runAsync before settling)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SavedArticlesScreen(onNavigateToExplore: () {}),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
      await tester.pumpAndSettle();

      final articlesScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('saved_articles_empty_scoop')),
      );
      expect(articlesScoop.pose, ScoopPose.search);
      expect(find.text('Scoop soi mãi vẫn chưa thấy bài báo nào được lưu'), findsOneWidget);
      expect(find.text('Khám phá tin tức ngay'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // SavedWordsScreen personal segment empty notice
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SavedWordsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cá nhân & Game'));
      await tester.pumpAndSettle();

      final wordsNoticeScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('saved_words_empty_scoop')),
      );
      expect(wordsNoticeScoop.pose, ScoopPose.search);
      expect(find.text('Sổ tay từ báo còn trống'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // SavedWordsListScreen empty state
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SavedWordsListScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final listScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('saved_words_list_empty_scoop')),
      );
      expect(listScoop.pose, ScoopPose.search);
      expect(find.text('Khám phá tin tức ngay'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
