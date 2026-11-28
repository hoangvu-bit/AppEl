import '../models/app_models.dart';
import 'dictionary_service.dart';

/// Trạng thái nắm vững của một từ tiếng Anh xuất hiện trong bài báo.
enum VocabMasteryState {
  /// Từ vựng mục tiêu thuộc các bộ từ đọc báo nhưng người học chưa lưu/chưa thuộc.
  target,

  /// Từ đã lưu vào Sổ tay từ vựng (đang học), chưa đánh dấu Đã thuộc.
  learning,

  /// Từ đã đánh dấu Đã thuộc.
  mastered,

  /// Từ phổ thông / không nằm trong danh sách theo dõi.
  none,
}

/// Kết quả khớp một token cụ thể trong bài báo.
class MatchedTokenResult {
  final String rawToken;
  final String normalizedForm;
  final VocabMasteryState state;
  final WordDefinition? deckDefinition;

  const MatchedTokenResult({
    required this.rawToken,
    required this.normalizedForm,
    required this.state,
    this.deckDefinition,
  });
}

/// Báo cáo "Reading Readiness" (mức độ sẵn sàng đọc hiểu) của một bài báo.
class ArticleReadinessReport {
  final int totalLexicalWords;
  final int matchedTrackedWords;
  final int targetCount;
  final int learningCount;
  final int masteredCount;
  final double readinessPercent;
  final List<WordDefinition> targetDefinitions;
  final List<WordDefinition> learningDefinitions;
  final List<WordDefinition> masteredDefinitions;

  const ArticleReadinessReport({
    required this.totalLexicalWords,
    required this.matchedTrackedWords,
    required this.targetCount,
    required this.learningCount,
    required this.masteredCount,
    required this.readinessPercent,
    this.targetDefinitions = const [],
    this.learningDefinitions = const [],
    this.masteredDefinitions = const [],
  });
}

/// Helper gọn nhẹ đối chiếu từ vựng trong bài báo với kho bộ từ đọc báo và Sổ tay cá nhân:
/// - Chuẩn hóa biến thể ngữ pháp cơ bản (`-s`, `-es`, `-ed`, `-ing`, `-ies`)
/// - Trả về trạng thái học (`target`, `learning`, `mastered`, `none`)
/// - Tính tỷ lệ phần trăm "Reading Readiness" cho bất kỳ văn bản báo chí nào
class VocabMatcherService {
  static final VocabMatcherService instance = VocabMatcherService._internal();
  VocabMatcherService._internal();

  static const Set<String> _functionStopWords = {
    'the', 'a', 'an', 'and', 'or', 'but', 'if', 'in', 'on', 'at', 'to', 'of',
    'for', 'with', 'by', 'from', 'as', 'into', 'than', 'that', 'this', 'these',
    'those', 'it', 'its', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would', 'shall',
    'should', 'can', 'could', 'may', 'might', 'must', 'he', 'she', 'they',
    'we', 'you', 'i', 'his', 'her', 'their', 'our', 'my', 'your', 'not', 'no',
    'so', 'up', 'out', 'about', 'after', 'before', 'over', 'under', 'who',
    'which', 'what', 'when', 'where', 'why', 'how', 'more', 'most', 'some',
    'such', 'only', 'very', 'just', 'also', 'new', 'one', 'two',
  };

  final Map<String, WordDefinition> _newsDeckVocabByBase = {};
  bool _deckVocabularyIndexed = false;

  void resetIndexForTest() {
    _newsDeckVocabByBase.clear();
    _deckVocabularyIndexed = false;
  }

  /// Nạp chỉ mục toàn bộ bộ từ đọc báo (`decks_index.json`) phục vụ so khớp nhanh O(1).
  Future<void> ensureNewsDecksIndexed({bool forceReload = false}) async {
    if (_deckVocabularyIndexed && !forceReload) return;
    final allDeckWords = await DictionaryService.instance.loadAllDeckWords();
    indexDefinitions(allDeckWords);
    _deckVocabularyIndexed = true;
  }

  /// Nạp trực tiếp danh sách [WordDefinition] vào bảng tra cứu (hữu ích cho test hoặc deck tùy chọn).
  void indexDefinitions(Iterable<WordDefinition> definitions) {
    for (final def in definitions) {
      final wordKey = def.word.trim().toLowerCase();
      final lemmaKey = def.lemma.trim().toLowerCase();
      if (wordKey.isNotEmpty) {
        _newsDeckVocabByBase.putIfAbsent(wordKey, () => def);
      }
      if (lemmaKey.isNotEmpty) {
        _newsDeckVocabByBase.putIfAbsent(lemmaKey, () => def);
      }
    }
  }

  /// Sinh ra danh sách các ứng viên nguyên mẫu khi xử lý biến thể `-s`, `-es`, `-ed`, `-ing`, `-ies`.
  static List<String> generateInflectionCandidates(String rawToken) {
    var token = rawToken.trim().toLowerCase();
    token = token.replaceAll(RegExp(r"^[^a-z0-9'-]+|[^a-z0-9'-]+$"), '');
    if (token.endsWith("'s") || token.endsWith("’s")) {
      token = token.substring(0, token.length - 2);
    }
    if (token.isEmpty) return const [];

    final candidates = <String>[];
    void addCandidate(String c) {
      if (c.isNotEmpty && !candidates.contains(c)) {
        candidates.add(c);
      }
    }

    addCandidate(token);
    addCandidate(DictionaryService.instance.lemmatize(token));

    // -ies -> -y (rallies -> rally, probes? no)
    if (token.endsWith('ies') && token.length > 4) {
      addCandidate('${token.substring(0, token.length - 3)}y');
    }

    // -ied -> -y (rallied -> rally, buoyed not)
    if (token.endsWith('ied') && token.length > 4) {
      addCandidate('${token.substring(0, token.length - 3)}y');
    }

    // -es -> bỏ -es (clashes -> clash, slashes -> slash, probes -> probe)
    if (token.endsWith('es') && token.length > 3) {
      addCandidate(token.substring(0, token.length - 2));
      addCandidate(token.substring(0, token.length - 1)); // e.g. probes -> probe
    }

    // -s -> bỏ -s (sparks -> spark, vows -> vow)
    if (token.endsWith('s') && !token.endsWith('ss') && token.length > 3) {
      addCandidate(token.substring(0, token.length - 1));
    }

    // -ed -> bỏ -ed hoặc -d (backed -> back, slashed -> slash, disclosed -> disclose, spurred -> spur)
    if (token.endsWith('ed') && token.length > 3) {
      final stemEd = token.substring(0, token.length - 2);
      addCandidate(stemEd);
      addCandidate(token.substring(0, token.length - 1)); // disclosed -> disclose
      if (stemEd.length >= 3 && stemEd[stemEd.length - 1] == stemEd[stemEd.length - 2]) {
        addCandidate(stemEd.substring(0, stemEd.length - 1)); // spurred -> spur
      }
    }

    // -ing -> bỏ -ing hoặc thêm -e (sparking -> spark, surging -> surge, probing -> probe, sparring -> spar)
    if (token.endsWith('ing') && token.length > 4) {
      final stemIng = token.substring(0, token.length - 3);
      addCandidate(stemIng);
      addCandidate('${stemIng}e');
      if (stemIng.length >= 3 && stemIng[stemIng.length - 1] == stemIng[stemIng.length - 2]) {
        addCandidate(stemIng.substring(0, stemIng.length - 1));
      }
    }

    return candidates;
  }

  /// Đối chiếu một từ trong bài báo với sổ tay cá nhân và bộ từ đọc báo.
  MatchedTokenResult matchWord(
    String rawWord, {
    Iterable<WordDefinition>? overrideDeckWords,
    Set<String>? overrideSavedWords,
    Set<String>? overrideMasteredWords,
  }) {
    final candidates = generateInflectionCandidates(rawWord);
    if (candidates.isEmpty) {
      return MatchedTokenResult(
        rawToken: rawWord,
        normalizedForm: '',
        state: VocabMasteryState.none,
      );
    }

    Map<String, WordDefinition> deckMap = _newsDeckVocabByBase;
    if (overrideDeckWords != null) {
      deckMap = {};
      for (final d in overrideDeckWords) {
        final wKey = d.word.trim().toLowerCase();
        final lKey = d.lemma.trim().toLowerCase();
        if (wKey.isNotEmpty) deckMap.putIfAbsent(wKey, () => d);
        if (lKey.isNotEmpty) deckMap.putIfAbsent(lKey, () => d);
      }
    }

    final service = DictionaryService.instance;
    final Set<String> savedLookup = overrideSavedWords ??
        service.savedWords
            .expand((w) => [w.word.trim().toLowerCase(), w.lemma.trim().toLowerCase()])
            .where((e) => e.isNotEmpty)
            .toSet();
    final Set<String> masteredLookup = overrideMasteredWords ?? service.masteredWords;

    WordDefinition? matchedDeckDef;
    String resolvedForm = candidates.first;

    // 1. Ưu tiên kiểm tra Đã thuộc (mastered)
    for (final c in candidates) {
      if (masteredLookup.contains(c)) {
        matchedDeckDef = deckMap[c];
        return MatchedTokenResult(
          rawToken: rawWord,
          normalizedForm: c,
          state: VocabMasteryState.mastered,
          deckDefinition: matchedDeckDef,
        );
      }
    }

    // 2. Kiểm tra Đang học / Đã lưu (learning)
    for (final c in candidates) {
      if (savedLookup.contains(c)) {
        matchedDeckDef = deckMap[c];
        return MatchedTokenResult(
          rawToken: rawWord,
          normalizedForm: c,
          state: VocabMasteryState.learning,
          deckDefinition: matchedDeckDef,
        );
      }
    }

    // 3. Kiểm tra Từ mục tiêu trong các bộ từ đọc báo (target)
    for (final c in candidates) {
      final def = deckMap[c];
      if (def != null) {
        resolvedForm = def.word.trim().toLowerCase();
        return MatchedTokenResult(
          rawToken: rawWord,
          normalizedForm: resolvedForm,
          state: VocabMasteryState.target,
          deckDefinition: def,
        );
      }
    }

    return MatchedTokenResult(
      rawToken: rawWord,
      normalizedForm: candidates.last,
      state: VocabMasteryState.none,
    );
  }

  /// Trả về trực tiếp [VocabMasteryState] cho một từ bất kỳ.
  VocabMasteryState stateForWord(
    String rawWord, {
    Iterable<WordDefinition>? overrideDeckWords,
    Set<String>? overrideSavedWords,
    Set<String>? overrideMasteredWords,
  }) {
    return matchWord(
      rawWord,
      overrideDeckWords: overrideDeckWords,
      overrideSavedWords: overrideSavedWords,
      overrideMasteredWords: overrideMasteredWords,
    ).state;
  }

  /// Phân tích toàn bộ văn bản bài báo để trả về danh sách từ theo trạng thái
  /// và chỉ số "Reading Readiness" (%).
  ArticleReadinessReport analyzeArticle(
    String articleText, {
    Iterable<WordDefinition>? overrideDeckWords,
    Set<String>? overrideSavedWords,
    Set<String>? overrideMasteredWords,
  }) {
    final tokenMatches = RegExp(r"[A-Za-z][A-Za-z'-]*").allMatches(articleText);

    final seenLexicalWords = <String>{};
    final targetMap = <String, WordDefinition>{};
    final learningMap = <String, WordDefinition>{};
    final masteredMap = <String, WordDefinition>{};

    for (final m in tokenMatches) {
      final raw = m.group(0)!;
      final lowerRaw = raw.toLowerCase();
      if (lowerRaw.length < 3 || _functionStopWords.contains(lowerRaw)) {
        continue;
      }

      final match = matchWord(
        raw,
        overrideDeckWords: overrideDeckWords,
        overrideSavedWords: overrideSavedWords,
        overrideMasteredWords: overrideMasteredWords,
      );

      final canonical = match.normalizedForm.isNotEmpty ? match.normalizedForm : lowerRaw;
      seenLexicalWords.add(canonical);

      switch (match.state) {
        case VocabMasteryState.target:
          if (match.deckDefinition != null) {
            targetMap.putIfAbsent(canonical, () => match.deckDefinition!);
          } else {
            targetMap.putIfAbsent(
              canonical,
              () => WordDefinition(
                word: canonical,
                lemma: canonical,
                phonetic: '',
                partOfSpeech: 'word',
                meaningVi: '',
                exampleEn: '',
                exampleVi: '',
              ),
            );
          }
          break;
        case VocabMasteryState.learning:
          learningMap.putIfAbsent(
            canonical,
            () => match.deckDefinition ??
                WordDefinition(
                  word: canonical,
                  lemma: canonical,
                  phonetic: '',
                  partOfSpeech: 'word',
                  meaningVi: '',
                  exampleEn: '',
                  exampleVi: '',
                ),
          );
          break;
        case VocabMasteryState.mastered:
          masteredMap.putIfAbsent(
            canonical,
            () => match.deckDefinition ??
                WordDefinition(
                  word: canonical,
                  lemma: canonical,
                  phonetic: '',
                  partOfSpeech: 'word',
                  meaningVi: '',
                  exampleEn: '',
                  exampleVi: '',
                  isMastered: true,
                ),
          );
          break;
        case VocabMasteryState.none:
          break;
      }
    }

    final int totalLexical = seenLexicalWords.length;
    final int targetCount = targetMap.length;
    final int learningCount = learningMap.length;
    final int masteredCount = masteredMap.length;
    final int matchedTracked = targetCount + learningCount + masteredCount;

    final double readiness = totalLexical == 0
        ? 100.0
        : (((totalLexical - targetCount) / totalLexical) * 100.0).clamp(0.0, 100.0);

    return ArticleReadinessReport(
      totalLexicalWords: totalLexical,
      matchedTrackedWords: matchedTracked,
      targetCount: targetCount,
      learningCount: learningCount,
      masteredCount: masteredCount,
      readinessPercent: double.parse(readiness.toStringAsFixed(1)),
      targetDefinitions: targetMap.values.toList(growable: false),
      learningDefinitions: learningMap.values.toList(growable: false),
      masteredDefinitions: masteredMap.values.toList(growable: false),
    );
  }
}
