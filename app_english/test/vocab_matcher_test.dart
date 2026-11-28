import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_english/models/app_models.dart';
import 'package:app_english/services/dictionary_service.dart';
import 'package:app_english/services/vocab_matcher_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WordDefinition Enrichment & Storage Migration Tests', () {
    test('WordDefinition handles legacy JSON and serializes enriched fields cleanly', () {
      // Legacy JSON lacking source_article_title, source_article_id, is_mastered
      final legacy = WordDefinition.fromJson({
        'word': 'surge',
        'lemma': 'surge',
        'phonetic': '/sɜːrdʒ/',
        'part_of_speech': 'verb',
        'meaning_vi': 'tăng vọt',
        'example_en': 'Orders surged sharply.',
        'example_vi': 'Đơn hàng tăng vọt.',
        'is_saved': true,
        'article_id': 'art_101',
      });

      expect(legacy.word, 'surge');
      expect(legacy.isMastered, isFalse);
      expect(legacy.sourceArticleId, 'art_101');
      expect(legacy.articleId, 'art_101');
      expect(legacy.sourceArticleTitle, isNull);
      expect(legacy.contextSentence, '');

      final enriched = legacy.copyWith(
        contextSentence: 'Clean energy orders surged 34 percent.',
        sourceArticleTitle: 'Clean Energy Surge Continues',
        sourceArticleId: 'art_202',
        isMastered: true,
      );

      final roundTrip = WordDefinition.fromJson(enriched.toJson());
      expect(roundTrip.contextSentence, 'Clean energy orders surged 34 percent.');
      expect(roundTrip.sourceArticleTitle, 'Clean Energy Surge Continues');
      expect(roundTrip.sourceArticleId, 'art_202');
      expect(roundTrip.articleId, 'art_202');
      expect(roundTrip.isMastered, isTrue);
    });

    test('DictionaryService saveWord and toggleWordMastered synchronize isMastered cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      await DictionaryService.instance.init();

      const def = WordDefinition(
        word: 'unveil',
        lemma: 'unveil',
        phonetic: '/ʌnˈveɪl/',
        partOfSpeech: 'verb',
        meaningVi: 'ra mắt',
        exampleEn: 'The company unveiled a new chip.',
        exampleVi: 'Công ty ra mắt con chip mới.',
        contextSentence: 'The company unveiled a new chip yesterday.',
        sourceArticleTitle: 'New AI Chip Unveiled',
        sourceArticleId: 'art_unveil_1',
      );

      await DictionaryService.instance.saveWord(def);
      final saved = DictionaryService.instance.savedWords.firstWhere((w) => w.word == 'unveil');
      expect(saved.sourceArticleTitle, 'New AI Chip Unveiled');
      expect(saved.sourceArticleId, 'art_unveil_1');
      expect(saved.isMastered, isFalse);

      await DictionaryService.instance.toggleWordMastered('unveil');
      final updated = DictionaryService.instance.savedWords.firstWhere((w) => w.word == 'unveil');
      expect(updated.isMastered, isTrue);
      expect(DictionaryService.instance.isWordMastered('unveil'), isTrue);

      final prefs = await SharedPreferences.getInstance();
      final storedJson = prefs.getStringList('user_saved_vocabularies')!;
      final parsed = WordDefinition.fromJson(jsonDecode(storedJson.first) as Map<String, dynamic>);
      expect(parsed.isMastered, isTrue);
      expect(parsed.sourceArticleTitle, 'New AI Chip Unveiled');
    });
  });

  group('VocabMatcherService Inflections & Reading Readiness Tests', () {
    const sampleDeckWords = [
      WordDefinition(
        word: 'spark',
        lemma: 'spark',
        phonetic: '/spɑːrk/',
        partOfSpeech: 'verb',
        meaningVi: 'châm ngòi',
        exampleEn: '',
        exampleVi: '',
      ),
      WordDefinition(
        word: 'clash',
        lemma: 'clash',
        phonetic: '/klæʃ/',
        partOfSpeech: 'verb',
        meaningVi: 'xung đột',
        exampleEn: '',
        exampleVi: '',
      ),
      WordDefinition(
        word: 'slash',
        lemma: 'slash',
        phonetic: '/slæʃ/',
        partOfSpeech: 'verb',
        meaningVi: 'cắt giảm mạnh',
        exampleEn: '',
        exampleVi: '',
      ),
      WordDefinition(
        word: 'surge',
        lemma: 'surge',
        phonetic: '/sɜːrdʒ/',
        partOfSpeech: 'verb',
        meaningVi: 'tăng vọt',
        exampleEn: '',
        exampleVi: '',
      ),
      WordDefinition(
        word: 'rally',
        lemma: 'rally',
        phonetic: '/ˈræli/',
        partOfSpeech: 'verb',
        meaningVi: 'phục hồi mạnh',
        exampleEn: '',
        exampleVi: '',
      ),
      WordDefinition(
        word: 'spur',
        lemma: 'spur',
        phonetic: '/spɜːr/',
        partOfSpeech: 'verb',
        meaningVi: 'thúc đẩy',
        exampleEn: '',
        exampleVi: '',
      ),
    ];

    test('matches -s, -es, -ed, -ing, -ies inflections and prioritizes mastered > learning > target', () {
      final savedSet = {'clash', 'surge'};
      final masteredSet = {'rally'};

      expect(
        VocabMatcherService.instance
            .matchWord(
              'sparks',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.target,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'clashes',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.learning,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'slashed',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.target,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'surging',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.learning,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'rallies',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.mastered,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'spurred',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.target,
      );
      expect(
        VocabMatcherService.instance
            .matchWord(
              'mountain',
              overrideDeckWords: sampleDeckWords,
              overrideSavedWords: savedSet,
              overrideMasteredWords: masteredSet,
            )
            .state,
        VocabMasteryState.none,
      );
    });

    test('analyzeArticle computes Reading Readiness percent and tracks word buckets cleanly', () {
      const articleText =
          'Fee hikes sparked debates while delegates clashed. Stocks rallied strongly despite surging prices.';

      final report = VocabMatcherService.instance.analyzeArticle(
        articleText,
        overrideDeckWords: sampleDeckWords,
        overrideSavedWords: {'clash', 'surge'},
        overrideMasteredWords: {'rally'},
      );

      expect(report.targetCount, 1); // sparked -> spark
      expect(report.learningCount, 2); // clashed -> clash, surging -> surge
      expect(report.masteredCount, 1); // rallied -> rally
      expect(report.matchedTrackedWords, 4);
      expect(report.readinessPercent, greaterThan(70.0));
      expect(report.readinessPercent, lessThan(100.0));
    });
  });
}
