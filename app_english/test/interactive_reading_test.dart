import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/article_reader_screen.dart';
import 'package:app_english/screens/word_match_game_screen.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/services/vocab_matcher_service.dart';
import 'package:app_english/theme/app_theme.dart';
import 'package:app_english/widgets/interactive_article_text.dart';
import 'package:app_english/widgets/word_lookup_bottom_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    VocabMatcherService.instance.resetIndexForTest();
    await DictionaryService.instance.init();
  });

  group('InteractiveArticleText 3-State Highlighting & Density Cap', () {
    test('buildHighlightPlan excludes A1 basics and enforces 15-word density cap', () {
      final deckWords = List.generate(
        22,
        (i) => WordDefinition(
          word: 'vocabtarget${String.fromCharCode(97 + i)}',
          lemma: 'vocabtarget${String.fromCharCode(97 + i)}',
          phonetic: '/k/',
          partOfSpeech: 'verb',
          meaningVi: 'nghĩa $i',
          exampleEn: '',
          exampleVi: '',
          deckId: 'news_core_essentials',
          level: 'B2',
        ),
      );
      final wordsInArticle = [
        'people',
        'good',
        'year',
        ...deckWords.map((d) => d.word),
      ].join(' ');

      final plan = InteractiveArticleText.buildHighlightPlan(
        content: wordsInArticle,
        overrideDeckWords: deckWords,
        overrideSavedWords: const {},
        overrideMasteredWords: const {},
      );

      expect(plan.activeTargetBases.length, InteractiveArticleText.maxUnlearnedHighlights);
      expect(plan.activeTargetBases.contains('people'), isFalse);
      expect(plan.activeTargetBases.contains('good'), isFalse);
    });

    testWidgets('highlights target (blue), learning (amber), clears on mastered, and extracts exact context sentence', (tester) async {
      const sampleDefs = [
        WordDefinition(
          word: 'spark',
          lemma: 'spark',
          phonetic: '/spɑːrk/',
          partOfSpeech: 'verb',
          meaningVi: 'châm ngòi',
          exampleEn: '',
          exampleVi: '',
          deckId: 'headline_english_essentials',
          level: 'B2',
        ),
        WordDefinition(
          word: 'rebound',
          lemma: 'rebound',
          phonetic: '/rɪˈbaʊnd/',
          partOfSpeech: 'verb',
          meaningVi: 'phục hồi',
          exampleEn: '',
          exampleVi: '',
          deckId: 'news_core_essentials',
          level: 'B2',
        ),
      ];
      VocabMatcherService.instance.indexDefinitions(sampleDefs);
      await DictionaryService.instance.setWordMastered('spark', false);
      await DictionaryService.instance.removeSavedWord('rebound');
      await DictionaryService.instance.saveWord(sampleDefs[1]);

      String? tappedWord;
      String? tappedSentence;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: InteractiveArticleText(
                content: 'Tariff news sparked sharp debate. Exports rebounded in autumn.',
                onWordTap: (w, s) {
                  tappedWord = w;
                  tappedSentence = s;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Inspect RichText spans: 'sparked' -> vocabTargetBg, 'rebounded' -> vocabLearningBg
      List<TextSpan> collectSpans() {
        final selectables = tester.widgetList<SelectableText>(find.byType(SelectableText));
        final out = <TextSpan>[];
        for (final st in selectables) {
          final span = st.textSpan;
          if (span != null) {
            span.visitChildren((child) {
              if (child is TextSpan) out.add(child);
              return true;
            });
          }
        }
        return out;
      }

      var spans = collectSpans();
      final sparkedSpan = spans.firstWhere((s) => s.text == 'sparked');
      final reboundedSpan = spans.firstWhere((s) => s.text == 'rebounded');
      expect(sparkedSpan.style?.backgroundColor, AppColors.vocabTargetBg);
      expect(reboundedSpan.style?.backgroundColor, AppColors.vocabLearningBg);

      // Simulate tap gesture recognizer on 'sparked' -> extracts exact context sentence
      (sparkedSpan.recognizer as dynamic).onTap();
      await tester.pump();
      expect(tappedWord, 'sparked');
      expect(tappedSentence, 'Tariff news sparked sharp debate.');

      // Mark 'spark' mastered -> highlight immediately clears to plain ink
      await DictionaryService.instance.setWordMastered('spark', true);
      await tester.pump();

      spans = collectSpans();
      final updatedSparkedSpan = spans.firstWhere((s) => s.text == 'sparked');
      expect(updatedSparkedSpan.style?.backgroundColor, isNull);
      expect(updatedSparkedSpan.style?.color, AppColors.ink);
    });
  });

  group('WordLookupBottomSheet & ArticleReaderScreen End-of-Article Practice Card', () {
    testWidgets('Bottom sheet displays context sentence, Lưu để ôn, and Đã thuộc actions', (tester) async {
      const def = WordDefinition(
        word: 'escalate',
        lemma: 'escalate',
        phonetic: '/ˈeskəleɪt/',
        partOfSpeech: 'verb',
        meaningVi: 'leo thang',
        exampleEn: 'Trade disputes escalated sharply.',
        exampleVi: 'Tranh chấp thương mại leo thang mạnh.',
        contextSentence: 'Observers warn disputes could escalate before winter.',
        sourceArticleTitle: 'Trade Policy Brief',
        sourceArticleId: 'art_trade_1',
      );

      await DictionaryService.instance.removeSavedWord('escalate');
      await DictionaryService.instance.setWordMastered('escalate', false);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: WordLookupBottomSheet(definition: def),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('escalate'), findsOneWidget);
      expect(find.text('leo thang'), findsOneWidget);
      expect(find.text('NGỮ CẢNH TRONG BÀI BÁO'), findsOneWidget);
      expect(find.text('Trade Policy Brief'), findsOneWidget);
      expect(find.text('Lưu để ôn'), findsOneWidget);
      expect(find.text('Đã thuộc'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('sheet_save_to_review_button')));
      await tester.pumpAndSettle();
      expect(DictionaryService.instance.isWordSaved('escalate'), isTrue);
      final saved = DictionaryService.instance.savedWords.firstWhere((w) => w.word == 'escalate');
      expect(saved.contextSentence, 'Observers warn disputes could escalate before winter.');
      expect(saved.sourceArticleTitle, 'Trade Policy Brief');

      await tester.tap(find.byKey(const ValueKey('sheet_mark_mastered_button')));
      await tester.pumpAndSettle();
      expect(DictionaryService.instance.isWordMastered('escalate'), isTrue);
    });

    testWidgets('ArticleReaderScreen removes bottom chip list and renders End-of-Article Practice Card launching WordMatch', (tester) async {
      final now = DateTime.now().toIso8601String();
      final article = Article(
        id: 'reader_practice_1',
        titleEn: 'Global Markets Surge Amid Tech Breakthrough',
        titleVi: 'Thị trường toàn cầu tăng vọt nhờ đột phá công nghệ',
        category: 'Business',
        imageUrl: '',
        sourceUrl: 'https://www.bbc.com/news/business-1',
        sourceName: 'BBC Business',
        contentEn:
            'Global markets surged as tech companies unveiled resilient battery architecture.\n\nAnalysts cite clean power investments across European ports.',
        highlightWords: const ['surged', 'unveiled'],
        createdAt: now,
        publishedAt: now,
      );

      await tester.pumpWidget(MaterialApp(home: ArticleReaderScreen(article: article)));
      await tester.pumpAndSettle();

      // Old chip list is gone
      expect(find.text('Từ vựng trọng tâm trong bài'), findsNothing);

      // Scroll to End-of-Article Practice Card
      final cardFinder = find.byKey(const ValueKey('end_of_article_practice_card'));
      await tester.scrollUntilVisible(
        cardFinder,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(cardFinder, findsOneWidget);
      expect(find.textContaining('từ vựng trọng tâm · Bạn đã thuộc'), findsOneWidget);
      expect(find.text('Ôn nhanh bằng Game Ghép Từ'), findsOneWidget);

      // Launch WordMatchGameScreen directly cleanly (supplements from Business/bank since <4 focus words)
      await tester.tap(find.byKey(const ValueKey('practice_article_word_match_button')));
      await tester.pumpAndSettle();

      expect(find.byType(WordMatchGameScreen), findsOneWidget);
    });
  });
}
