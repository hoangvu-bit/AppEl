import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/screens/saved_words_screen.dart';
import 'package:app_english/screens/word_match_game_screen.dart';
import 'package:app_english/screens/word_match_setup_screen.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/widgets/mascot_widget.dart';
import 'package:app_english/widgets/word_match_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleSavedWords = List.generate(
    6,
    (i) => WordDefinition(
      word: 'alpha_$i',
      lemma: 'alpha_$i',
      phonetic: '/alpha$i/',
      partOfSpeech: i.isEven ? 'noun' : 'word',
      meaningVi: 'nghia_viet_$i',
      exampleEn: 'Example $i',
      exampleVi: 'Vi du $i',
      isSaved: true,
    ),
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'user_saved_vocabularies': sampleSavedWords.map((w) => jsonEncode(w.toJson())).toList(),
    });
    await DictionaryService.instance.init();
  });

  group('Word Match Formulas & Data Helpers', () {
    test('Time limit formulas match specification', () {
      expect(WordMatchDifficulty.relaxed.computeTimeLimitSeconds(10), 70);
      expect(WordMatchDifficulty.standard.computeTimeLimitSeconds(10), 50);
      expect(WordMatchDifficulty.challenge.computeTimeLimitSeconds(10), 30);
      expect(WordMatchDifficulty.challenge.computeTimeLimitSeconds(5), 18); // (5 + 12.5).round() = 18
      expect(formatWordMatchSeconds(70), '01:10');
      expect(formatWordMatchSeconds(9), '00:09');
    });

    test('sanitizeQuizWords removes empty meanings and case-insensitive duplicates', () {
      const inputs = [
        WordDefinition(
          word: 'Apple',
          lemma: 'apple',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'quả táo',
          exampleEn: '',
          exampleVi: '',
        ),
        WordDefinition(
          word: 'apple',
          lemma: 'apple',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'trùng lặp hoa thường',
          exampleEn: '',
          exampleVi: '',
        ),
        WordDefinition(
          word: 'EmptyMeaning',
          lemma: 'empty',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: '   ',
          exampleEn: '',
          exampleVi: '',
        ),
        WordDefinition(
          word: 'PlaceholderMeaning',
          lemma: 'placeholder',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'Đang cập nhật',
          exampleEn: '',
          exampleVi: '',
        ),
      ];

      final cleaned = DictionaryService.instance.sanitizeQuizWords(inputs);
      expect(cleaned.length, 1);
      expect(cleaned.first.word, 'Apple');
    });

    test('partitionWordMatchRounds splits pool into max 5 pairs per round without meaning collisions', () {
      final pool = List.generate(
        12,
        (i) => WordDefinition(
          word: 'word_$i',
          lemma: 'word_$i',
          phonetic: '',
          partOfSpeech: 'noun',
          meaningVi: 'nghia_$i',
          exampleEn: '',
          exampleVi: '',
        ),
      );

      final rounds = DictionaryService.instance.partitionWordMatchRounds(pool, maxPerRound: 5);
      expect(rounds.length, 3);
      expect(rounds[0].length, 5);
      expect(rounds[1].length, 5);
      expect(rounds[2].length, 2);
    });

    test('combined source prioritizes saved words and backfills from vocabularies.json', () async {
      final pool = await DictionaryService.instance.buildWordMatchPool(
        source: WordMatchSource.combined,
        pairCount: 12,
      );
      expect(pool.length, 12);
      final wordsLower = pool.map((e) => e.word.toLowerCase()).toSet();
      expect(wordsLower.length, 12);
      for (final saved in sampleSavedWords) {
        expect(wordsLower.contains(saved.word.toLowerCase()), isTrue);
      }
    });
  });

  group('Word Match UI & Gameplay Widget Tests', () {
    testWidgets('SavedWordsScreen displays Word Match banner entry point', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SavedWordsScreen()));
      await tester.pump();
      expect(find.text('Luyện Nối Từ (Word Match)'), findsOneWidget);
      expect(find.text('Chơi ngay'), findsOneWidget);
    });

    testWidgets('SetupScreen clamps saved pairs and shows inline backfill notice', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: WordMatchSetupScreen()));
      await tester.pumpAndSettle();

      // Default saved count = 6, verify source labels render
      expect(find.text('Từ đã lưu (6)'), findsOneWidget);
      expect(find.textContaining('Kho từ vựng ('), findsOneWidget);
      expect(find.textContaining('Kết hợp ('), findsOneWidget);

      // Select 15 pairs when only 6 saved words exist -> should clamp to 6 and display inline notice
      await tester.tap(find.text('15 cặp'));
      await tester.pumpAndSettle();

      expect(find.text('6 cặp'), findsOneWidget);
      expect(find.textContaining('Tự động bù đủ 15 cặp'), findsOneWidget);
      expect(find.textContaining('Bắt đầu kiểm tra (6 cặp)'), findsOneWidget);

      // Tap backfill CTA -> switches to Combined with 15 pairs (70s in standard)
      await tester.tap(find.text('Tự động bù đủ 15 cặp'));
      await tester.pumpAndSettle();

      expect(find.text('15 cặp'), findsWidgets);
      expect(find.text('01:10 (70 giây)'), findsOneWidget);
    });

    testWidgets('GameScreen handles rounds (5 + 1), combo, wrong match shake, and result view', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WordMatchGameScreen(
            source: WordMatchSource.saved,
            pairCount: 6,
            difficulty: WordMatchDifficulty.standard,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starts at Round 1/2 with 0 / 6 pairs
      expect(find.text('0 / 6 cặp'), findsOneWidget);
      expect(find.text('Màn 1/2'), findsOneWidget);

      // Helper to find currently visible words on Round 1
      final round1Words = sampleSavedWords.where((w) => find.text(w.word).evaluate().isNotEmpty).toList();
      expect(round1Words.length, 5);

      // Trigger 1 wrong match first (pair 0 word + pair 1 meaning)
      await tester.tap(find.text(round1Words[0].word));
      await tester.pump();
      await tester.tap(find.text(round1Words[1].meaningVi));
      await tester.pump(const Duration(milliseconds: 400));

      // Still 0 / 6
      expect(find.text('0 / 6 cặp'), findsOneWidget);

      // Now match all 5 pairs on Round 1 (testing both EN->VI and VI->EN)
      for (int i = 0; i < round1Words.length; i++) {
        final w = round1Words[i];
        if (i.isEven) {
          await tester.tap(find.text(w.word));
          await tester.pump();
          await tester.tap(find.text(w.meaningVi));
        } else {
          await tester.tap(find.text(w.meaningVi));
          await tester.pump();
          await tester.tap(find.text(w.word));
        }
        await tester.pump(const Duration(milliseconds: 180));
      }

      // Combo badge should be visible (>= x2)
      expect(find.text('Combo x5'), findsOneWidget);

      // Wait for round transition timer (420ms) + AnimatedSwitcher transition (300ms) across distinct pumps
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 350));

      // Now at Round 2/2 with final 6th word
      expect(find.text('5 / 6 cặp'), findsOneWidget);
      expect(find.text('Màn 2/2'), findsOneWidget);

      final round2Word = sampleSavedWords.firstWhere((w) => !round1Words.contains(w));
      await tester.tap(find.text(round2Word.word));
      await tester.pump();
      await tester.tap(find.text(round2Word.meaningVi));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      // Result view should now appear
      expect(find.text('Xuất sắc! Hoàn thành'), findsOneWidget);
      expect(find.text('6 / 6'), findsOneWidget);
      expect(find.text('x6'), findsOneWidget);
      expect(find.text('Từ cần ôn lại'), findsOneWidget);
      expect(find.text(round1Words[0].word), findsOneWidget);
      expect(find.text('Chơi lại'), findsOneWidget);
      expect(find.text('Đổi cài đặt'), findsOneWidget);
      expect(find.text('Quay về'), findsOneWidget);
    });

    testWidgets('GameScreen handles same-column switching, deselect, and timeout Hết giờ!', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WordMatchGameScreen(
            source: WordMatchSource.saved,
            pairCount: 5,
            difficulty: WordMatchDifficulty.challenge, // 18s limit
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap card 0, tap again to deselect, tap card 0 then switch in same column to card 1, match card 1 cleanly
      final visible = sampleSavedWords.where((w) => find.text(w.word).evaluate().isNotEmpty).toList();
      await tester.tap(find.text(visible[0].word));
      await tester.pump();
      await tester.tap(find.text(visible[0].word)); // deselect
      await tester.pump();
      await tester.tap(find.text(visible[0].word));
      await tester.pump();
      await tester.tap(find.text(visible[1].word)); // switch same column
      await tester.pump();
      await tester.tap(find.text(visible[1].meaningVi));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('1 / 5 cặp'), findsOneWidget);

      // Advance 18 seconds to trigger timeout
      for (int i = 0; i < 18; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump();

      expect(find.text('Hết giờ!'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
    });

    testWidgets('GameScreen supports TTS mute toggle, mascot mood updates, floating score, and all 3 achievement badges', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WordMatchGameScreen(
            source: WordMatchSource.saved,
            pairCount: 6,
            difficulty: WordMatchDifficulty.standard,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify TTS mute toggle starts unmuted and toggles cleanly
      expect(find.byKey(const ValueKey('tts_mute_button')), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tts_mute_button')));
      await tester.pump();
      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

      // Verify mascot is in idle mood initially
      WordMatchMascot mascot = tester.widget(find.byType(WordMatchMascot));
      expect(mascot.mood, MascotMood.idle);

      // Match all 5 pairs on Round 1 with zero mistakes -> reaches Combo x5
      final round1Words = sampleSavedWords.where((w) => find.text(w.word).evaluate().isNotEmpty).toList();
      for (int i = 0; i < round1Words.length; i++) {
        final w = round1Words[i];
        await tester.tap(find.text(w.word));
        await tester.pump();
        await tester.tap(find.text(w.meaningVi));
        await tester.pump(const Duration(milliseconds: 180));
      }

      // Mascot should react with combo mood at streak >= 3 and floating popup should be shown
      mascot = tester.widget(find.byType(WordMatchMascot));
      expect(mascot.mood, MascotMood.combo);
      expect(find.text('🔥 Combo x5! +50'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 350));

      // Complete Round 2 (6th pair) quickly with > 50% time remaining
      final round2Word = sampleSavedWords.firstWhere((w) => !round1Words.contains(w));
      await tester.tap(find.text(round2Word.word));
      await tester.pump();
      await tester.tap(find.text(round2Word.meaningVi));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      // Verify Result screen score, victory mascot, and all 3 performance badges
      expect(find.text('Xuất sắc! Hoàn thành'), findsOneWidget);
      expect(find.text('210 điểm'), findsOneWidget); // 10+20+30+40+50+60
      expect(find.text('🛡️ Không Tì Vết'), findsOneWidget);
      expect(find.text('⚡ Tia Chớp'), findsOneWidget);
      expect(find.text('🔥 Bàn Tay Vàng'), findsOneWidget);

      final resultScoop = tester.widget<MascotWidget>(
        find.byKey(const ValueKey('word_match_result_scoop_celebrate')),
      );
      expect(resultScoop.pose, ScoopPose.celebrate);
      expect(resultScoop.mode, MascotMotionMode.float);
    });

    testWidgets('WordMatchMascot renders cleanly across all 5 puppy moods', (tester) async {
      for (final mood in MascotMood.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: WordMatchMascot(mood: mood, size: 68),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.byType(WordMatchMascot), findsOneWidget);
      }
    });
  });
}
