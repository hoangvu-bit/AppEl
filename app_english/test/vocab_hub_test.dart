import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/saved_words_list_screen.dart';
import 'package:app_english/screens/saved_words_screen.dart';
import 'package:app_english/screens/vocab_deck_detail_screen.dart';
import 'package:app_english/screens/vocab_track_topics_screen.dart';
import 'package:app_english/screens/word_match_setup_screen.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/widgets/topic_thumbnail.dart';
import 'package:app_english/widgets/word_match_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleSavedWords = List.generate(
    30,
    (i) => WordDefinition(
      word: i == 0
          ? 'breakthrough'
          : (i == 1 ? 'resilient' : 'vocab_item_${i.toString().padLeft(2, '0')}'),
      lemma: i == 0
          ? 'breakthrough'
          : (i == 1 ? 'resilient' : 'vocab_item_${i.toString().padLeft(2, '0')}'),
      phonetic: '/test$i/',
      partOfSpeech: 'noun',
      meaningVi: 'nghia_thu_$i',
      exampleEn: 'Example sentence number $i.',
      exampleVi: 'Cau vi du so $i.',
      isSaved: true,
    ),
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'user_saved_vocabularies': sampleSavedWords.map((w) => jsonEncode(w.toJson())).toList(),
      'mastered_vocab_words': <String>[],
      'vocab_deck_mastered_counts': '{}',
      'vocab_last_opened_track': 'toeic',
    });
    await DictionaryService.instance.init();
  });

  group('News-Reading Vocabulary Course-Track & Lesson-Card Tests', () {
    test('Lazy-loading loads index only, remaps 18 legacy decks + 2 starter decks across news beats cleanly', () async {
      final index = await DictionaryService.instance.loadDeckIndex();
      expect(index.length, 20);
      expect(DictionaryService.instance.getDecksByCategory('news_core').length, 1);
      expect(DictionaryService.instance.getDecksByCategory('headline_english').length, 1);
      expect(DictionaryService.instance.getDecksByCategory('news_beats').length, 18);
      expect(DictionaryService.instance.getDecksByCategory('technology').length, 2);
      expect(DictionaryService.instance.getDecksByCategory('business').length, 7);
      expect(DictionaryService.instance.getDecksByCategory('world').length, 3);
      expect(DictionaryService.instance.getDecksByCategory('science').length, 2);
      expect(DictionaryService.instance.getDecksByCategory('lifestyle').length, 4);

      expect(
        index.every((d) =>
            d.imageAsset != null &&
            d.imageAsset!.startsWith('assets/image/') &&
            d.imageAsset!.endsWith('.webp')),
        isTrue,
      );
      for (final d in index) {
        final data = await rootBundle.load(d.imageAsset!);
        expect(data.lengthInBytes, greaterThan(0));
      }

      // Unopened decks remain uncached before opening
      expect(DictionaryService.instance.getCachedDeckWords('toeic_it_technology'), isNull);
      expect(DictionaryService.instance.getCachedDeckWords('headline_english_essentials'), isNull);

      // Load single track lazily
      final headlineWords = await DictionaryService.instance.loadTrackWords('headline_english');
      expect(headlineWords.length, 40);
      expect(DictionaryService.instance.getCachedDeckWords('headline_english_essentials'), isNotNull);
      expect(DictionaryService.instance.getCachedDeckWords('toeic_it_technology'), isNull);

      // Verify legacy lastOpenedTrack 'toeic' migrated cleanly to 'news_core'
      expect(DictionaryService.instance.lastOpenedTrackId, 'news_core');

      final allWords = await DictionaryService.instance.loadAllDeckWords();
      expect(allWords.length, greaterThanOrEqualTo(630));
      expect(DictionaryService.instance.getCachedDeckWords('toeic_it_technology'), isNotNull);
    });

    testWidgets('Level 1 renders LỘ TRÌNH TỪ VỰNG, BẮT ĐẦU! badge, and News-Reading Tracks without TOEIC labels', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SavedWordsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('LỘ TRÌNH TỪ VỰNG'), findsOneWidget);
      expect(find.text('Chọn mảng từ vựng bạn muốn chinh phục'), findsOneWidget);
      expect(find.text('BẮT ĐẦU!'), findsOneWidget);
      expect(find.text('Luyện Nối Từ (Word Match)'), findsOneWidget);
      expect(find.text('Chơi ngay'), findsOneWidget);
      expect(find.textContaining('TOEIC'), findsNothing);

      expect(find.text('News Core (Nền tảng Báo chí)'), findsOneWidget);
      expect(find.text('Headline English (Tiếng Anh Tiêu đề)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('News Beats (Từ vựng Chuyên mục)'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('News Beats (Từ vựng Chuyên mục)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('SỔ TAY ĐỌC BÁO CỦA TÔI'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('SỔ TAY ĐỌC BÁO CỦA TÔI'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('PHÒNG LUYỆN TẬP & TRÒ CHƠI'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('PHÒNG LUYỆN TẬP & TRÒ CHƠI'), findsOneWidget);
    });

    testWidgets('Level 2 renders Starter Hero Card, numbered bilingual topics, Beat Filters, and Quick Track Switcher', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SavedWordsScreen()));
      await tester.pumpAndSettle();

      // Tap News Beats track & filter by Technology
      final beatsFinder = find.byKey(const ValueKey('track_card_news_beats'));
      await tester.scrollUntilVisible(
        beatsFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(beatsFinder);
      await tester.pumpAndSettle();

      expect(find.byType(VocabTrackTopicsScreen), findsOneWidget);
      expect(find.text('News Beats · Chuyên mục'), findsOneWidget);
      expect(find.text("Let's practice with AppEl"), findsOneWidget);
      expect(find.byType(WordMatchMascot), findsOneWidget);
      expect(find.text('Luyện nhanh'), findsOneWidget);

      // Verify Beat Filter pills render and filter accurately
      await tester.tap(find.byKey(const ValueKey('beat_filter_technology')));
      await tester.pumpAndSettle();
      expect(find.text('Tech, Data & Cybersecurity'), findsOneWidget);
      expect(find.text('1. Công nghệ, Dữ liệu & An ninh mạng'), findsOneWidget);
      expect(find.byType(TopicThumbnail), findsWidgets);
      final firstThumb = tester.widget<TopicThumbnail>(find.byType(TopicThumbnail).first);
      expect(firstThumb.size, 56);
      expect(firstThumb.borderRadius, 12);

      // Use Quick Track Switcher bottom sheet to switch directly to Headline English
      await tester.tap(find.byKey(const ValueKey('track_switcher_button')));
      await tester.pumpAndSettle();

      expect(find.text('Chuyển nhanh lộ trình học'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('track_switch_option_headline_english')));
      await tester.pumpAndSettle();

      expect(find.text('Headline English · Tiêu đề'), findsOneWidget);
      expect(find.text('Punchy Headline Verbs & Keywords'), findsOneWidget);
      expect(DictionaryService.instance.lastOpenedTrackId, 'headline_english');
    });

    testWidgets('Level 3 deck mastery toggle persists and updates Level 2 & Level 1 progress immediately', (tester) async {
      await DictionaryService.instance.setLastOpenedTrack('news_beats');

      await tester.pumpWidget(const MaterialApp(home: SavedWordsScreen()));
      await tester.pumpAndSettle();

      final beatsFinder = find.byKey(const ValueKey('track_card_news_beats'));
      await tester.scrollUntilVisible(
        beatsFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(beatsFinder);
      await tester.pumpAndSettle();

      // Open Contracts & Commercial Deals (preserved 32 words)
      final contractsFinder = find.byKey(const ValueKey('deck_card_toeic_contracts'));
      await tester.scrollUntilVisible(
        contractsFinder,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(contractsFinder);
      await tester.pumpAndSettle();

      expect(find.byType(VocabDeckDetailScreen), findsOneWidget);
      final detailThumb = tester.widget<TopicThumbnail>(find.byType(TopicThumbnail));
      expect(detailThumb.size, 80);
      expect(detailThumb.borderRadius, 16);
      expect(find.text('0/32 từ đã thuộc'), findsOneWidget);
      expect(find.text('Học Flashcard bộ này'), findsOneWidget);
      expect(find.text('Chơi Nối từ bộ này'), findsOneWidget);

      // Mark "abide" as mastered
      final toggleFinder = find.byKey(const ValueKey('mastered_toggle_abide'));
      await tester.scrollUntilVisible(
        toggleFinder,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      expect(DictionaryService.instance.isWordMastered('abide'), isTrue);
      expect(find.text('1/32 từ đã thuộc'), findsOneWidget);

      // Open Deck Word Match setup with custom words
      await tester.scrollUntilVisible(
        find.text('Chơi Nối từ bộ này'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chơi Nối từ bộ này'));
      await tester.pumpAndSettle();

      expect(find.byType(WordMatchSetupScreen), findsOneWidget);
      expect(find.text('32 từ vựng sẵn sàng luyện tập'), findsOneWidget);

      // Pop back through Level 3 -> Level 2 -> Level 1 and verify updated mastery counts
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.textContaining('1/32 từ đã thuộc'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.textContaining('1/564 từ đã thuộc'), findsOneWidget);
    });

    testWidgets('SavedWordsListScreen paginates 20 items, debounces search 250ms, and provides quick practice actions', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SavedWordsScreen()));
      await tester.pumpAndSettle();

      final savedTrackFinder = find.byKey(const ValueKey('track_card_saved'));
      await tester.scrollUntilVisible(
        savedTrackFinder,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(savedTrackFinder);
      await tester.pumpAndSettle();

      expect(find.byType(SavedWordsListScreen), findsOneWidget);
      expect(find.text('Sổ Tay Đọc Báo'), findsOneWidget);
      expect(find.text('Flashcard'), findsOneWidget);
      expect(find.text('Chơi Nối từ'), findsOneWidget);
      expect(find.text('breakthrough'), findsOneWidget);

      // Initially only first 20 of 30 items are queued -> vocab_item_25 is not rendered yet
      expect(find.text('vocab_item_25'), findsNothing);

      final listScrollable = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );

      await tester.scrollUntilVisible(
        find.text('vocab_item_29'),
        350,
        scrollable: listScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('vocab_item_29'), findsOneWidget);
      expect(find.text('Đã hiển thị tất cả 30 từ'), findsOneWidget);

      // Enter search query and verify 250ms debounce filters cleanly
      await tester.enterText(find.byType(TextField), 'breakthrough');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(ListView), matching: find.text('breakthrough')),
        findsOneWidget,
      );
      expect(find.text('resilient'), findsNothing);
      expect(find.text('Đã hiển thị tất cả 1 từ'), findsOneWidget);
    });
  });
}
