import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/flashcard_review_dialog.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/word_lookup_bottom_sheet.dart';
import 'home_news_screen.dart';
import 'word_match_setup_screen.dart';

/// Màn hình danh sách từ vựng đã lưu khi đọc báo:
/// - Thanh tìm kiếm dạng pill kèm debounce 250ms
/// - Phân trang lũy tiến 20 từ/lượt qua ScrollController
/// - Segmented pill "Đang ôn" / "Đã thuộc", phát âm offline, xóa từ & ôn Flashcard
/// - Thẻ từ hiển thị phonetic, nghĩa Việt, câu ngữ cảnh highlight, source article chip
class SavedWordsListScreen extends StatefulWidget {
  const SavedWordsListScreen({super.key});

  @override
  State<SavedWordsListScreen> createState() => _SavedWordsListScreenState();
}

class _SavedWordsListScreenState extends State<SavedWordsListScreen> {
  static const int pageSize = 20;

  String _searchQuery = '';
  String _filterMode = 'all'; // 'all', 'unmastered', 'mastered'
  int _visibleCount = pageSize;
  int _lastFilteredTotal = 0;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  FlutterTts? _flutterTts;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initTts();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200 && _visibleCount < _lastFilteredTotal) {
      setState(() {
        _visibleCount = math.min(_visibleCount + pageSize, _lastFilteredTotal);
      });
    }
  }

  Future<void> _initTts() async {
    if (_isTestBinding) return;
    try {
      final tts = FlutterTts();
      _flutterTts = tts;
      await tts.setLanguage('en-US');
      await tts.setSpeechRate(0.48);
    } catch (_) {
      _flutterTts = null;
    }
  }

  Future<void> _speakWord(String word) async {
    if (_isTestBinding || _flutterTts == null || word.trim().isEmpty) return;
    try {
      await _flutterTts?.stop();
      await _flutterTts?.speak(word.trim());
    } catch (_) {}
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    setState(() {}); // Cập nhật nút xóa tức thì
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = val;
        _visibleCount = pageSize;
      });
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _visibleCount = pageSize;
    });
  }

  void _setFilter(String mode) {
    if (_filterMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filterMode = mode;
      _visibleCount = pageSize;
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    try {
      _flutterTts?.stop();
    } catch (_) {}
    super.dispose();
  }

  void _openFlashcardDialog(List<WordDefinition> words) {
    if (words.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => FlashcardReviewDialog(
        words: words,
        title: 'Sổ tay đọc báo',
      ),
    );
  }

  /// Tạo inline TextSpan đánh dấu từ mục tiêu trong câu ngữ cảnh.
  List<InlineSpan> _buildContextSpans(String sentence, String targetWord) {
    if (sentence.isEmpty) return [];

    final lower = sentence.toLowerCase();
    final targetLower = targetWord.toLowerCase();
    final idx = lower.indexOf(targetLower);

    if (idx < 0) {
      return [
        TextSpan(
          text: '"$sentence"',
          style: AppTypography.bodyUi.copyWith(
            fontSize: 12.5,
            fontStyle: FontStyle.italic,
            color: AppColors.muted,
          ),
        ),
      ];
    }

    final before = sentence.substring(0, idx);
    final match = sentence.substring(idx, idx + targetWord.length);
    final after = sentence.substring(idx + targetWord.length);
    final baseStyle = AppTypography.bodyUi.copyWith(
      fontSize: 12.5,
      fontStyle: FontStyle.italic,
      color: AppColors.muted,
    );

    return [
      TextSpan(text: '"$before', style: baseStyle),
      TextSpan(
        text: match,
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.normal,
          color: AppColors.vocabLearningInk,
          backgroundColor: AppColors.vocabLearningBg,
        ),
      ),
      TextSpan(text: '$after"', style: baseStyle),
    ];
  }

  Widget _buildPaginationFooter(int displayedCount, int totalCount) {
    final bool hasMore = displayedCount < totalCount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: hasMore
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_isTestBinding)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    )
                  else
                    const Icon(Icons.more_horiz_rounded,
                        size: 16, color: AppColors.accent),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Đang tải thêm ($displayedCount/$totalCount)...',
                    style: AppTypography.metaLabel.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            : Text(
                'Đã hiển thị tất cả $totalCount từ',
                style: AppTypography.metaLabel.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const MascotWidget(
              key: ValueKey('saved_words_list_empty_scoop'),
              pose: ScoopPose.search,
              mode: MascotMotionMode.float,
              size: 116,
              floatAmplitude: 4.5,
              animateEntrance: true,
              semanticLabel: 'Scoop tìm từ vựng trong sổ tay',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Sổ tay từ báo còn trống',
              textAlign: TextAlign.center,
              style: AppTypography.cardHeadline.copyWith(fontSize: 18.5),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Chạm vào từ xanh khi đọc báo ở tab Khám phá hoặc Dịch URL để lưu vào sổ tay ôn tập nhé!',
              textAlign: TextAlign.center,
              style: AppTypography.bodyUi.copyWith(
                fontSize: 13.5,
                color: AppColors.muted,
                height: 1.55,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              key: const ValueKey('saved_words_explore_cta'),
              onPressed: () {
                HomeNewsTabCoordinator.instance.openNewsCategory('All');
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.explore_outlined, size: 18),
              label: const Text(
                'Khám phá tin tức ngay',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: AppControlStyles.primaryButton(
                borderRadius: AppRadius.fullPill,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterNoResultsState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 40,
            color: AppColors.mutedLight,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Không tìm thấy từ vựng phù hợp',
            style: AppTypography.labelStrong.copyWith(
              fontSize: 15,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Thử đổi từ khóa hoặc bộ lọc khác',
            style: AppTypography.metaLabel,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sổ Tay Đọc Báo',
              style: AppTypography.cardHeadline.copyWith(fontSize: 18),
            ),
            AnimatedBuilder(
              animation: DictionaryService.instance,
              builder: (context, _) {
                return Text(
                  '${DictionaryService.instance.savedWords.length} từ đã lưu bền vững',
                  style: AppTypography.metaLabel.copyWith(fontSize: 11),
                );
              },
            ),
          ],
        ),
        actions: [
          AnimatedBuilder(
            animation: DictionaryService.instance,
            builder: (context, _) {
              final count = DictionaryService.instance.savedWords.length;
              if (count == 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: TextButton.icon(
                  onPressed: () =>
                      _openFlashcardDialog(DictionaryService.instance.savedWords),
                  icon: const Icon(Icons.style_rounded,
                      size: 18, color: AppColors.success),
                  label: Text(
                    'Ôn Flashcard',
                    style: AppTypography.labelStrong.copyWith(
                      fontSize: 13,
                      color: AppColors.success,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: DictionaryService.instance,
        builder: (context, _) {
          final allWords = DictionaryService.instance.savedWords;
          final filtered = allWords.where((w) {
            final q = _searchQuery.trim().toLowerCase();
            final matchesQuery = q.isEmpty ||
                w.word.toLowerCase().contains(q) ||
                w.meaningVi.toLowerCase().contains(q) ||
                w.lemma.toLowerCase().contains(q);
            if (!matchesQuery) return false;

            final mastered = DictionaryService.instance.isWordMastered(w.word);
            if (_filterMode == 'mastered') return mastered;
            if (_filterMode == 'unmastered') return !mastered;
            return true;
          }).toList();

          _lastFilteredTotal = filtered.length;
          final int displayCount = math.min(_visibleCount, filtered.length);

          if (allWords.isEmpty) return _buildEmptyState();

          return Column(
            children: [
              // Thanh tìm kiếm + segmented pill filter + quick actions
              Container(
                color: AppColors.paper,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    // Thanh tìm kiếm dạng pill
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: AppTypography.bodyUi.copyWith(color: AppColors.ink),
                      decoration: InputDecoration(
                        hintText: 'Tìm kiếm từ hoặc nghĩa tiếng Việt...',
                        hintStyle: AppTypography.bodyUi.copyWith(
                          fontSize: 13.5,
                          color: AppColors.mutedLight,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.muted,
                          size: 20,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 18, color: AppColors.muted),
                                onPressed: _clearSearch,
                                tooltip: 'Xóa tìm kiếm',
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.paperAlt,
                        contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadius.fullPill,
                          borderSide: const BorderSide(
                            color: AppColors.hairline,
                            width: AppElevation.hairlineWidth,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadius.fullPill,
                          borderSide: const BorderSide(
                            color: AppColors.accent,
                            width: 1.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Segmented pill filter: Tất cả / Đang ôn / Đã thuộc
                    Row(
                      children: [
                        _FilterPill(
                          label: 'Tất cả (${allWords.length})',
                          selected: _filterMode == 'all',
                          onTap: () => _setFilter('all'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _FilterPill(
                          label: 'Đang ôn',
                          selected: _filterMode == 'unmastered',
                          onTap: () => _setFilter('unmastered'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _FilterPill(
                          label: 'Đã thuộc',
                          selected: _filterMode == 'mastered',
                          onTap: () => _setFilter('mastered'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Quick action buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openFlashcardDialog(allWords),
                            icon: const Icon(Icons.style_rounded, size: 17),
                            label: const Text('Flashcard'),
                            style: AppControlStyles.secondaryOutlinedButton(
                              foregroundColor: AppColors.success,
                              borderColor: AppColors.successBorder,
                              minHeight: 40,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const WordMatchSetupScreen(
                                    initialSource: WordMatchSource.saved,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.extension_rounded, size: 17),
                            label: const Text('Chơi Nối từ'),
                            style: AppControlStyles.primaryButton(minHeight: 40),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),

              // Danh sách từ vựng phân trang 20 từ/lượt
              Expanded(
                child: filtered.isEmpty
                    ? _buildFilterNoResultsState()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg,
                        ),
                        itemCount: displayCount + 1,
                        itemBuilder: (context, index) {
                          if (index == displayCount) {
                            return _buildPaginationFooter(
                              displayCount,
                              filtered.length,
                            );
                          }

                          final item = filtered[index];
                          return _SavedWordCard(
                            key: ValueKey('saved_word_${item.word}'),
                            word: item,
                            contextSpans: _buildContextSpans(
                              item.contextSentence.isNotEmpty
                                  ? item.contextSentence
                                  : item.exampleEn,
                              item.word,
                            ),
                            onTap: () => WordLookupBottomSheet.show(context, item),
                            onSpeak: () => _speakWord(item.word),
                            onToggleMastered: () {
                              HapticFeedback.lightImpact();
                              DictionaryService.instance.toggleWordMastered(item.word);
                            },
                            onDelete: () {
                              DictionaryService.instance.removeSavedWord(item.word);
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Thẻ từ vựng enriched: phonetic, nghĩa Việt, câu ngữ cảnh, source article
// ---------------------------------------------------------------------------

class _SavedWordCard extends StatelessWidget {
  final WordDefinition word;
  final List<InlineSpan> contextSpans;
  final VoidCallback onTap;
  final VoidCallback onSpeak;
  final VoidCallback onToggleMastered;
  final VoidCallback onDelete;

  const _SavedWordCard({
    super.key,
    required this.word,
    required this.contextSpans,
    required this.onTap,
    required this.onSpeak,
    required this.onToggleMastered,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isMastered = DictionaryService.instance.isWordMastered(word.word);
    final exampleText = word.contextSentence.isNotEmpty
        ? word.contextSentence
        : word.exampleEn;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.card,
          child: Container(
            padding: AppSpacing.cardPadding,
            decoration: AppElevation.editorialCard(
              borderColor: isMastered ? AppColors.successBorder : AppColors.hairline,
              withSubtleLift: true,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: word + phonetic + PoS + actions
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            word.word,
                            style: AppTypography.sectionTitle.copyWith(fontSize: 17),
                          ),
                          if (word.partOfSpeech.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft,
                                borderRadius: AppRadius.control,
                                border: Border.all(
                                  color: AppColors.accentBorder,
                                  width: AppElevation.hairlineWidth,
                                ),
                              ),
                              child: Text(
                                word.partOfSpeech.toLowerCase(),
                                style: AppTypography.metaLabel.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          if (word.phonetic.isNotEmpty)
                            Text(
                              word.phonetic,
                              style: AppTypography.phonetic.copyWith(fontSize: 12.5),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    // Speak button
                    IconButton(
                      icon: const Icon(
                        Icons.volume_up_rounded,
                        size: 19,
                        color: AppColors.accent,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: onSpeak,
                      tooltip: 'Phát âm',
                    ),
                    // Mastered toggle pill
                    _MasteredToggle(
                      key: ValueKey('saved_mastered_toggle_${word.word}'),
                      isMastered: isMastered,
                      onTap: onToggleMastered,
                    ),
                    // Delete button
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.mutedLight,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      onPressed: onDelete,
                      tooltip: 'Xóa từ',
                    ),
                  ],
                ),

                // Row 2: Vietnamese meaning
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  word.meaningVi,
                  style: AppTypography.labelStrong.copyWith(
                    fontSize: 14.5,
                    color: AppColors.success,
                  ),
                ),

                // Row 3: Context sentence with highlighted target word
                if (exampleText.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    decoration: AppElevation.tonalPanel(
                      color: AppColors.surfaceSubtle,
                      borderColor: AppColors.hairline,
                      borderRadius: AppRadius.control,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Context sentence with highlighted word
                        RichText(
                          text: TextSpan(children: contextSpans),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // Vietnamese translation of example
                        if (word.exampleVi.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            word.exampleVi,
                            style: AppTypography.metaLabel.copyWith(
                              fontSize: 12,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Row 4: Source article chip (if available)
                if (word.sourceArticleTitle != null &&
                    word.sourceArticleTitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      const Icon(Icons.article_outlined,
                          size: 13, color: AppColors.mutedLight),
                      const SizedBox(width: AppSpacing.xxs),
                      Expanded(
                        child: Text(
                          'Nguồn: ${word.sourceArticleTitle}',
                          style: AppTypography.metaLabel.copyWith(
                            fontSize: 11,
                            color: AppColors.mutedLight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mastered toggle pill — compact inline widget
// ---------------------------------------------------------------------------

class _MasteredToggle extends StatelessWidget {
  final bool isMastered;
  final VoidCallback onTap;

  const _MasteredToggle({
    super.key,
    required this.isMastered,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.fullPill,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.tactile,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isMastered ? AppColors.successSoft : AppColors.paperAlt,
          borderRadius: AppRadius.fullPill,
          border: Border.all(
            color: isMastered ? AppColors.successBorder : AppColors.hairline,
            width: AppElevation.hairlineWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isMastered
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 14,
              color: isMastered ? AppColors.success : AppColors.muted,
            ),
            const SizedBox(width: 4),
            Text(
              'Đã thuộc',
              style: AppTypography.metaLabel.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isMastered ? AppColors.success : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Segmented pill filter chip — unified design
// ---------------------------------------------------------------------------

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.fullPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullPill,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.tactile,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: AppControlStyles.pillChipDecoration(selected: selected),
          child: Text(
            label,
            style: AppTypography.labelStrong.copyWith(
              fontSize: 12,
              color: selected ? Colors.white : AppColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
