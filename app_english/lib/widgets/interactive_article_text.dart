import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../services/vocab_matcher_service.dart';
import '../theme/app_theme.dart';

/// Kế hoạch tô sáng từ vựng cho một bài báo sau khi áp dụng giới hạn chống rối mắt (density cap).
class ArticleHighlightPlan {
  final Set<String> activeTargetBases;
  final Set<String> allTrackedBases;
  final List<WordDefinition> orderedDefinitions;

  const ArticleHighlightPlan({
    required this.activeTargetBases,
    required this.allTrackedBases,
    required this.orderedDefinitions,
  });
}

/// Widget dùng chung để hiển thị văn bản bài báo tiếng Anh (cả báo RSS thường và bài dịch từ URL):
/// - Tô sáng 3 trạng thái theo `VocabMatcherService`:
///   * Soft Blue (`vocabTargetBg` / `vocabTargetInk`): từ vựng mục tiêu chưa học (giới hạn 8–15 từ giá trị nhất)
///   * Soft Amber (`vocabLearningBg` / `vocabLearningInk`): từ người dùng đã lưu & đang học
///   * Plain Black (`AppColors.ink`): từ đã thuộc (mastered) và từ thông thường
/// - Mọi từ đều có thể chạm để mở `WordLookupBottomSheet` kèm câu ngữ cảnh chính xác.
class InteractiveArticleText extends StatefulWidget {
  static const int minPreferredHighlights = 8;
  static const int maxUnlearnedHighlights = 15;

  final String content;
  final List<String> highlightWords;
  final double fontSize;
  final double lineSpacing;
  final void Function(String word, String sentence) onWordTap;

  const InteractiveArticleText({
    super.key,
    required this.content,
    required this.onWordTap,
    this.highlightWords = const [],
    this.fontSize = 17.5,
    this.lineSpacing = 1.72,
  });

  /// Từ vựng A1 cơ bản không nên tự động tô xanh (trừ khi người dùng chủ động lưu vào Sổ tay).
  static const Set<String> basicA1Exclusions = {
    'about', 'above', 'after', 'again', 'always', 'animal', 'answer', 'area',
    'asked', 'asking', 'back', 'bad', 'base', 'became', 'become', 'been',
    'before', 'begin', 'best', 'better', 'big', 'black', 'blue', 'body', 'book',
    'both', 'bring', 'brother', 'build', 'business', 'call', 'called', 'came',
    'care', 'case', 'center', 'change', 'child', 'children', 'city', 'clean',
    'clear', 'close', 'cold', 'come', 'common', 'company', 'country', 'course',
    'daily', 'dark', 'daughter', 'days', 'different', 'door', 'down', 'early',
    'east', 'easy', 'education', 'else', 'enough', 'even', 'every', 'example',
    'eyes', 'face', 'fact', 'family', 'father', 'feel', 'few', 'find', 'fine',
    'first', 'food', 'force', 'form', 'found', 'friend', 'friends', 'full',
    'game', 'gave', 'general', 'gets', 'girl', 'give', 'goes', 'going', 'good',
    'great', 'green', 'group', 'hand', 'hands', 'happy', 'hard', 'head',
    'health', 'help', 'here', 'high', 'history', 'home', 'hour', 'hours',
    'house', 'idea', 'important', 'info', 'issue', 'jobs', 'just', 'keep',
    'kind', 'knew', 'know', 'known', 'large', 'last', 'late', 'later', 'learn',
    'leave', 'left', 'less', 'level', 'life', 'light', 'like', 'line', 'list',
    'little', 'live', 'local', 'long', 'look', 'love', 'made', 'main', 'make',
    'makes', 'many', 'market', 'maybe', 'mean', 'member', 'mind', 'minute',
    'money', 'month', 'months', 'more', 'morning', 'most', 'mother', 'move',
    'much', 'music', 'must', 'name', 'near', 'need', 'never', 'news', 'next',
    'night', 'north', 'note', 'nothing', 'notice', 'number', 'often', 'once',
    'only', 'open', 'order', 'other', 'others', 'outside', 'over', 'page',
    'paper', 'part', 'party', 'past', 'people', 'person', 'place', 'plan',
    'play', 'point', 'poor', 'possible', 'power', 'present', 'price', 'problem',
    'program', 'public', 'question', 'quick', 'quite', 'read', 'ready', 'real',
    'really', 'reason', 'research', 'rest', 'result', 'right', 'room', 'same',
    'says', 'school', 'second', 'seem', 'seems', 'send', 'several', 'short',
    'should', 'show', 'shown', 'side', 'simple', 'since', 'sister', 'small',
    'some', 'soon', 'sound', 'south', 'special', 'stand', 'start', 'state',
    'still', 'stop', 'story', 'student', 'study', 'such', 'sure', 'system',
    'take', 'talk', 'team', 'tell', 'term', 'than', 'thank', 'that', 'their',
    'them', 'then', 'there', 'these', 'they', 'thing', 'things', 'think',
    'third', 'this', 'those', 'though', 'thought', 'three', 'through', 'time',
    'times', 'today', 'together', 'told', 'took', 'toward', 'town', 'true',
    'turn', 'under', 'until', 'used', 'using', 'very', 'visit', 'wait', 'walk',
    'want', 'water', 'ways', 'week', 'weeks', 'well', 'went', 'were', 'west',
    'what', 'when', 'where', 'which', 'while', 'white', 'whole', 'whose',
    'wide', 'wife', 'will', 'wind', 'window', 'with', 'within', 'without',
    'woman', 'women', 'word', 'words', 'work', 'works', 'world', 'would',
    'write', 'wrong', 'year', 'years', 'young',
  };

  /// Tính toán tập từ được phép tô xanh (8–15 từ đắt giá nhất) và toàn bộ danh sách từ trọng tâm của bài.
  static ArticleHighlightPlan buildHighlightPlan({
    required String content,
    List<String> explicitHighlightWords = const [],
    Iterable<WordDefinition>? overrideDeckWords,
    Set<String>? overrideSavedWords,
    Set<String>? overrideMasteredWords,
    int maxTargetCap = maxUnlearnedHighlights,
  }) {
    final matcher = VocabMatcherService.instance;
    final explicitLower = explicitHighlightWords
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.length >= 3)
        .toSet();

    final tokenMatches = RegExp(r"[A-Za-z][A-Za-z'-]*").allMatches(content);
    final candidateMap = <String, _ScoredTargetCandidate>{};
    final allTrackedDefs = <String, WordDefinition>{};
    final seenInOrder = <String>{};

    for (final m in tokenMatches) {
      final raw = m.group(0)!;
      final lower = raw.toLowerCase();
      if (lower.length < 3) continue;

      final match = matcher.matchWord(
        raw,
        overrideDeckWords: overrideDeckWords,
        overrideSavedWords: overrideSavedWords,
        overrideMasteredWords: overrideMasteredWords,
      );

      final canonical = match.normalizedForm.isNotEmpty ? match.normalizedForm : lower;

      if (match.state == VocabMasteryState.learning ||
          match.state == VocabMasteryState.mastered) {
        if (seenInOrder.add(canonical)) {
          allTrackedDefs.putIfAbsent(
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
                  isMastered: match.state == VocabMasteryState.mastered,
                ),
          );
        }
        continue;
      }

      final bool isExplicit = explicitLower.contains(lower) || explicitLower.contains(canonical);
      if (match.state == VocabMasteryState.target || isExplicit) {
        // Bỏ qua từ A1 thông dụng khi chọn từ tô xanh
        if (basicA1Exclusions.contains(canonical) || basicA1Exclusions.contains(lower)) {
          continue;
        }
        if (canonical.length < 4 && !isExplicit) {
          continue;
        }

        int score = canonical.length;
        if (match.deckDefinition?.deckId == 'headline_english_essentials' ||
            match.deckDefinition?.deckId == 'news_core_essentials') {
          score += 20;
        }
        final lvl = (match.deckDefinition?.level ?? '').toUpperCase();
        if (lvl.contains('C1')) {
          score += 14;
        } else if (lvl.contains('B2')) {
          score += 10;
        } else if (lvl.contains('B1')) {
          score += 6;
        }
        if (isExplicit) score += 8;

        final def = match.deckDefinition ??
            DictionaryService.instance.vocabBankWords
                .cast<WordDefinition?>()
                .firstWhere(
                  (w) =>
                      w != null &&
                      (w.word.toLowerCase() == canonical || w.lemma.toLowerCase() == canonical),
                  orElse: () => null,
                );

        candidateMap.putIfAbsent(
          canonical,
          () => _ScoredTargetCandidate(
            baseWord: canonical,
            score: score,
            firstOccurrence: candidateMap.length,
            definition: def,
          ),
        );
      }
    }

    // Sắp xếp theo độ giá trị từ vựng và giới hạn tối đa [maxTargetCap] từ tô xanh (8–15 từ)
    final ranked = candidateMap.values.toList()
      ..sort((a, b) {
        final cmp = b.score.compareTo(a.score);
        if (cmp != 0) return cmp;
        return a.firstOccurrence.compareTo(b.firstOccurrence);
      });

    final cappedTargets = ranked.take(maxTargetCap).toList();
    final activeTargetBases = cappedTargets.map((e) => e.baseWord).toSet();

    for (final item in cappedTargets) {
      if (item.definition != null) {
        allTrackedDefs.putIfAbsent(item.baseWord, () => item.definition!);
      } else {
        allTrackedDefs.putIfAbsent(
          item.baseWord,
          () => WordDefinition(
            word: item.baseWord,
            lemma: item.baseWord,
            phonetic: '',
            partOfSpeech: 'word',
            meaningVi: '',
            exampleEn: '',
            exampleVi: '',
          ),
        );
      }
    }

    return ArticleHighlightPlan(
      activeTargetBases: activeTargetBases,
      allTrackedBases: allTrackedDefs.keys.toSet(),
      orderedDefinitions: allTrackedDefs.values.toList(growable: false),
    );
  }

  @override
  State<InteractiveArticleText> createState() => _InteractiveArticleTextState();
}

class _ScoredTargetCandidate {
  final String baseWord;
  final int score;
  final int firstOccurrence;
  final WordDefinition? definition;

  const _ScoredTargetCandidate({
    required this.baseWord,
    required this.score,
    required this.firstOccurrence,
    this.definition,
  });
}

class _InteractiveArticleTextState extends State<InteractiveArticleText> {
  String? _selectedWord;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _ensureDeckIndexReady();
  }

  Future<void> _ensureDeckIndexReady() async {
    await VocabMatcherService.instance.ensureNewsDecksIndexed();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  /// Trích xuất đúng 1 câu duy nhất chứa từ đang xét (dừng ở dấu chấm, chấm hỏi, chấm than hoặc xuống dòng)
  String _extractSentence(String fullText, int tokenStart, int tokenEnd) {
    if (fullText.isEmpty || tokenStart < 0 || tokenEnd > fullText.length) {
      return '';
    }

    int start = tokenStart;
    while (start > 0) {
      final prevChar = fullText[start - 1];
      if (prevChar == '.' ||
          prevChar == '?' ||
          prevChar == '!' ||
          prevChar == '\n' ||
          prevChar == '\r') {
        break;
      }
      start--;
    }

    int end = tokenEnd;
    while (end < fullText.length) {
      final nextChar = fullText[end];
      if (nextChar == '.' ||
          nextChar == '?' ||
          nextChar == '!' ||
          nextChar == '\n' ||
          nextChar == '\r') {
        end++;
        break;
      }
      end++;
    }

    var result = fullText.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (result.length > 220) {
      result = '${result.substring(0, 217)}...';
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: DictionaryService.instance,
      builder: (context, _) {
        _disposeRecognizers();

        final plan = InteractiveArticleText.buildHighlightPlan(
          content: widget.content,
          explicitHighlightWords: widget.highlightWords,
        );
        final matcher = VocabMatcherService.instance;
        final paragraphs = widget.content.split(RegExp(r'\n+'));
        final tokenRegex = RegExp(r"([a-zA-Z0-9'-]+)|([^a-zA-Z0-9'-]+)");

        final plainStyle = AppTypography.bodyReading.copyWith(
          fontSize: widget.fontSize,
          height: widget.lineSpacing,
          color: AppColors.ink,
        );
        final targetStyle = AppTypography.unlearnedWordSpan(
          fontSize: widget.fontSize,
          height: widget.lineSpacing,
        );
        final learningStyle = AppTypography.learningWordSpan(
          fontSize: widget.fontSize,
          height: widget.lineSpacing,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: paragraphs.map((para) {
            if (para.trim().isEmpty) return const SizedBox.shrink();

            final spans = <InlineSpan>[];
            final matches = tokenRegex.allMatches(para);

            for (final match in matches) {
              final token = match.group(0)!;
              final isWord = RegExp(r"^[a-zA-Z0-9'-]+$").hasMatch(token);

              if (!isWord) {
                spans.add(TextSpan(text: token, style: plainStyle));
                continue;
              }

              final cleanWord = token
                  .replaceAll(RegExp(r"^[^a-zA-Z0-9]+|[^a-zA-Z0-9]+$"), "")
                  .toLowerCase();

              final matchResult = matcher.matchWord(cleanWord);
              final canonical = matchResult.normalizedForm.isNotEmpty
                  ? matchResult.normalizedForm
                  : cleanWord;

              final bool isCurrentlySelected =
                  _selectedWord != null && _selectedWord!.toLowerCase() == token.toLowerCase();

              TextStyle tokenStyle;
              if (matchResult.state == VocabMasteryState.mastered) {
                // Từ đã thuộc -> văn bản đen sạch sẽ hoàn toàn
                tokenStyle = plainStyle;
              } else if (matchResult.state == VocabMasteryState.learning || isCurrentlySelected) {
                // Từ đã lưu đang học hoặc đang chạm chọn -> Soft Amber Highlight
                tokenStyle = learningStyle;
              } else if (plan.activeTargetBases.contains(canonical) ||
                  plan.activeTargetBases.contains(cleanWord)) {
                // Từ mục tiêu chưa học (trong giới hạn tối đa 15 từ/bài) -> Soft Blue Highlight
                tokenStyle = targetStyle;
              } else {
                tokenStyle = plainStyle;
              }

              final matchStart = match.start;
              final matchEnd = match.end;
              final recognizer = TapGestureRecognizer()
                ..onTap = () {
                  setState(() {
                    _selectedWord = token;
                  });
                  final sentence = _extractSentence(para, matchStart, matchEnd);
                  widget.onWordTap(token, sentence);
                };
              _recognizers.add(recognizer);

              spans.add(
                TextSpan(
                  text: token,
                  recognizer: recognizer,
                  style: tokenStyle,
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 18.0),
              child: SelectableText.rich(
                TextSpan(children: spans),
                style: plainStyle,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
