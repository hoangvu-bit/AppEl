import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/flashcard_review_dialog.dart';
import '../widgets/topic_thumbnail.dart';
import 'home_news_screen.dart';
import 'word_match_setup_screen.dart';

/// Màn hình chi tiết một bộ từ vựng theo chủ đề (TOEIC, Cơ bản, Ngành nghề):
/// - Bento HeaderCard với vòng/thanh tiến độ tối giản + cặp nút hành động Flashcard / Word Match
/// - Danh sách từ vựng ảo hóa (`SliverList`) phân trang 20 từ/lượt
/// - Phân cấp Typography Editorial (Serif word, monospace phonetic, pill POS, nghĩa & ví dụ mở rộng mượt mà)
class VocabDeckDetailScreen extends StatefulWidget {
  final VocabDeckMeta deck;

  const VocabDeckDetailScreen({
    super.key,
    required this.deck,
  });

  @override
  State<VocabDeckDetailScreen> createState() => _VocabDeckDetailScreenState();
}

class _VocabDeckDetailScreenState extends State<VocabDeckDetailScreen> {
  static const int pageSize = 20;

  final ScrollController _scrollController = ScrollController();
  String _filterMode = 'all'; // 'all', 'unmastered', 'mastered'
  int _visibleCount = pageSize;
  int _lastFilteredTotal = 0;

  List<WordDefinition> _words = const [];
  bool _isLoading = true;
  final Set<String> _expandedExamples = {};
  FlutterTts? _flutterTts;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initTts();
    _loadDeckWords();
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

  Future<void> _loadDeckWords() async {
    final loaded = await DictionaryService.instance.loadDeckWords(widget.deck);
    if (!mounted) return;
    setState(() {
      _words = loaded;
      _isLoading = false;
    });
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

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    try {
      _flutterTts?.stop();
    } catch (_) {}
    super.dispose();
  }

  void _openDeckFlashcards() {
    if (_words.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => FlashcardReviewDialog(
        words: _words,
        title: widget.deck.title,
      ),
    );
  }

  void _openDeckWordMatch() {
    if (_words.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WordMatchSetupScreen(
          customWords: _words,
          customTitle: widget.deck.title,
        ),
      ),
    );
  }

  void _openCategoryNews() {
    HapticFeedback.lightImpact();
    final targetCategory =
        HomeNewsTabCoordinator.normalizeCategoryFilter(widget.deck.category);
    if (HomeNewsTabCoordinator.instance.isShellAttached) {
      HomeNewsTabCoordinator.instance.openNewsCategory(targetCategory);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HomeNewsScreen(initialCategory: targetCategory),
        ),
      );
    }
  }

  String _newsFeedActionHint(String category) {
    switch (category.trim().toLowerCase()) {
      case 'technology':
        return 'Mở tab Khám phá · Lọc tin Công nghệ';
      case 'business':
        return 'Mở tab Khám phá · Lọc tin Kinh doanh';
      case 'world':
        return 'Mở tab Khám phá · Lọc tin Thế giới';
      case 'science':
        return 'Mở tab Khám phá · Lọc tin Khoa học';
      case 'lifestyle':
        return 'Mở tab Khám phá · Lọc tin Đời sống';
      default:
        return 'Đọc báo mới nhất để gặp lại các từ này';
    }
  }

  Color _accentForCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'news_core':
        return AppColors.accent;
      case 'headline_english':
        return AppColors.warning;
      default:
        return AppColors.forCategory(category);
    }
  }

  String _categoryLabel(String category) {
    switch (category.trim().toLowerCase()) {
      case 'news_core':
        return 'News Core';
      case 'headline_english':
        return 'Headline English';
      case 'technology':
        return 'Technology';
      case 'business':
        return 'Business';
      case 'world':
        return 'World';
      case 'science':
        return 'Science';
      case 'lifestyle':
        return 'Lifestyle';
      default:
        return 'Chuyên mục Báo chí';
    }
  }

  IconData _iconForDeck(String key) {
    switch (key) {
      case 'article':
        return Icons.article_outlined;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'description':
        return Icons.description_rounded;
      case 'meeting_room':
        return Icons.meeting_room_rounded;
      case 'groups':
        return Icons.groups_rounded;
      case 'campaign':
        return Icons.campaign_rounded;
      case 'account_balance':
        return Icons.account_balance_rounded;
      case 'local_shipping':
        return Icons.local_shipping_rounded;
      case 'support_agent':
        return Icons.support_agent_rounded;
      case 'flight_takeoff':
        return Icons.flight_takeoff_rounded;
      case 'computer':
        return Icons.computer_rounded;
      case 'precision_manufacturing':
        return Icons.precision_manufacturing_rounded;
      case 'chat_bubble_outline':
        return Icons.chat_bubble_outline_rounded;
      case 'tune':
        return Icons.tune_rounded;
      case 'auto_awesome':
        return Icons.auto_awesome_rounded;
      case 'science':
        return Icons.science_rounded;
      case 'public':
        return Icons.public_rounded;
      case 'gavel':
        return Icons.gavel_rounded;
      case 'local_library':
        return Icons.local_library_rounded;
      case 'palette':
        return Icons.palette_rounded;
      default:
        return Icons.menu_book_rounded;
    }
  }

  void _setFilter(String mode) {
    if (_filterMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filterMode = mode;
      _visibleCount = pageSize;
    });
  }

  Widget _buildWordCard(BuildContext context, WordDefinition item) {
    final wordKey = item.word.trim().toLowerCase();
    final bool isMastered = DictionaryService.instance.isWordMastered(item.word);
    final bool isExpanded = _expandedExamples.contains(wordKey);

    return _VocabDetailWordCard(
      key: ValueKey('vocab_word_card_$wordKey'),
      item: item,
      isMastered: isMastered,
      isExpanded: isExpanded,
      onSpeak: () => _speakWord(item.word),
      onToggleMastered: () {
        HapticFeedback.lightImpact();
        DictionaryService.instance.toggleWordMastered(item.word);
      },
      onToggleExpand: () {
        HapticFeedback.selectionClick();
        setState(() {
          if (isExpanded) {
            _expandedExamples.remove(wordKey);
          } else {
            _expandedExamples.add(wordKey);
          }
        });
      },
    );
  }

  Widget _buildPaginationFooter(BuildContext context, int displayedCount, int totalCount) {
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent),
                    )
                  else
                    const Icon(Icons.more_horiz_rounded, size: 16, color: AppColors.accent),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Đang tải thêm ($displayedCount/$totalCount)...',
                    style: AppTypography.metaLabel.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              )
            : Text(
                'Đã hiển thị tất cả $totalCount từ',
                style: AppTypography.metaLabel.copyWith(fontWeight: FontWeight.w600),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = _accentForCategory(widget.deck.category);

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: AnimatedBuilder(
        animation: DictionaryService.instance,
        builder: (context, _) {
          final int totalWords =
              _words.isNotEmpty ? _words.length : widget.deck.wordCount;
          final int masteredCount = DictionaryService.instance
              .getDeckMasteredCount(widget.deck.id, _words);
          final double progress =
              totalWords == 0 ? 0.0 : (masteredCount / totalWords).clamp(0.0, 1.0);
          final bool isCompleted = totalWords > 0 && masteredCount >= totalWords;

          final filteredWords = _words.where((w) {
            final isMastered = DictionaryService.instance.isWordMastered(w.word);
            if (_filterMode == 'mastered') return isMastered;
            if (_filterMode == 'unmastered') return !isMastered;
            return true;
          }).toList();

          _lastFilteredTotal = filteredWords.length;
          final int displayCount = math.min(_visibleCount, filteredWords.length);

          return CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverAppBar(
                pinned: true,
                backgroundColor: AppColors.paper,
                surfaceTintColor: Colors.transparent,
                elevation: AppElevation.none,
                scrolledUnderElevation: AppElevation.none,
                leading: const BackButton(color: AppColors.ink),
                title: Text(
                  widget.deck.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.cardHeadline.copyWith(fontSize: 17.5),
                ),
                bottom: const PreferredSize(
                  preferredSize: Size.fromHeight(1),
                  child: Divider(height: 1, color: AppColors.hairline),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Bento Deck Overview Card
                      Container(
                        padding: AppSpacing.cardPadding,
                        decoration: AppElevation.editorialCard(
                          borderRadius: AppRadius.featureCard,
                        ),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TopicThumbnail(
                                  imageAsset: widget.deck.imageAsset,
                                  fallbackIcon: _iconForDeck(widget.deck.icon),
                                  accentColor: accent,
                                  size: 80,
                                  borderRadius: 16,
                                  isCompleted: isCompleted,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent.withValues(alpha: 0.10),
                                              borderRadius: AppRadius.control,
                                              border: Border.all(
                                                color: accent.withValues(alpha: 0.25),
                                              ),
                                            ),
                                            child: Text(
                                              _categoryLabel(widget.deck.category),
                                              style: AppTypography.metaLabel.copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.paperAlt,
                                              borderRadius: AppRadius.control,
                                              border: Border.all(color: AppColors.hairline),
                                            ),
                                            child: Text(
                                              widget.deck.level,
                                              style: AppTypography.metaLabel.copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        widget.deck.subtitle,
                                        style: AppTypography.bodyUi.copyWith(
                                          fontSize: 13,
                                          color: AppColors.muted,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Divider(height: 1, color: AppColors.hairline),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Tiến độ ghi nhớ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelStrong.copyWith(fontSize: 12.5),
                                  ),
                                ),
                                Text(
                                  '$masteredCount/$totalWords từ đã thuộc',
                                  style: AppTypography.tabularNumeric.copyWith(
                                    fontSize: 12.5,
                                    color: isCompleted ? AppColors.success : accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0.0, end: progress),
                              duration: AppMotion.slow,
                              curve: AppMotion.enter,
                              builder: (context, animVal, _) {
                                return ClipRRect(
                                  borderRadius: AppRadius.fullPill,
                                  child: LinearProgressIndicator(
                                    value: animVal,
                                    minHeight: 6,
                                    backgroundColor: AppColors.paperAlt,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      isCompleted ? AppColors.success : accent,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // 2. Bento Practice Action Buttons (Flashcard + Word Match)
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading || _words.isEmpty
                                  ? null
                                  : _openDeckFlashcards,
                              icon: const Icon(Icons.style_rounded, size: 17),
                              label: const Text(
                                'Học Flashcard bộ này',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                                foregroundColor: Colors.white,
                                elevation: AppElevation.none,
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading || _words.isEmpty
                                  ? null
                                  : _openDeckWordMatch,
                              icon: const Icon(Icons.extension_rounded, size: 17),
                              label: const Text(
                                'Chơi Nối từ bộ này',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                elevation: AppElevation.none,
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),

                      // 2b. News Discovery Cross-Loop CTA ("Đọc báo chuyên mục này")
                      Material(
                        color: AppColors.surface,
                        borderRadius: AppRadius.panel,
                        child: InkWell(
                          key: const ValueKey('read_category_news_button'),
                          onTap: _openCategoryNews,
                          borderRadius: AppRadius.panel,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 11,
                            ),
                            decoration: AppElevation.editorialCard(
                              color: accent.withValues(alpha: 0.07),
                              borderColor: accent.withValues(alpha: 0.32),
                              borderRadius: AppRadius.panel,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: AppRadius.control,
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.25),
                                      width: AppElevation.hairlineWidth,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.newspaper_rounded,
                                    color: accent,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Đọc báo chuyên mục này',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelStrong.copyWith(
                                          fontSize: 13.5,
                                          color: accent,
                                        ),
                                      ),
                                      Text(
                                        _newsFeedActionHint(widget.deck.category),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Icon(Icons.arrow_forward_rounded, size: 18, color: accent),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // 3. Minimalist Filter Pills (Wrap prevents overflow on 320px)
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _DeckFilterChip(
                            label: 'Tất cả ($totalWords)',
                            selected: _filterMode == 'all',
                            onTap: () => _setFilter('all'),
                          ),
                          _DeckFilterChip(
                            label: 'Chưa thuộc',
                            selected: _filterMode == 'unmastered',
                            onTap: () => _setFilter('unmastered'),
                          ),
                          _DeckFilterChip(
                            label: 'Đã thuộc',
                            selected: _filterMode == 'mastered',
                            onTap: () => _setFilter('mastered'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Divider(height: 1, color: AppColors.hairline),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  ),
                )
              else if (filteredWords.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        _filterMode == 'mastered'
                            ? 'Chưa có từ nào được đánh dấu đã thuộc.'
                            : 'Tuyệt vời! Bạn đã thuộc hết các từ trong bộ này.',
                        textAlign: TextAlign.center,
                        style: AppTypography.metaLabel.copyWith(fontSize: 13.5),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        if (index == displayCount) {
                          return _buildPaginationFooter(
                            context,
                            displayCount,
                            filteredWords.length,
                          );
                        }
                        return _buildWordCard(context, filteredWords[index]);
                      },
                      childCount: displayCount + 1,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VocabDetailWordCard extends StatefulWidget {
  final WordDefinition item;
  final bool isMastered;
  final bool isExpanded;
  final VoidCallback onSpeak;
  final VoidCallback onToggleMastered;
  final VoidCallback onToggleExpand;

  const _VocabDetailWordCard({
    super.key,
    required this.item,
    required this.isMastered,
    required this.isExpanded,
    required this.onSpeak,
    required this.onToggleMastered,
    required this.onToggleExpand,
  });

  @override
  State<_VocabDetailWordCard> createState() => _VocabDetailWordCardState();
}

class _VocabDetailWordCardState extends State<_VocabDetailWordCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnim;
  bool _isPressed = false;
  bool _isFlipped = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
    );
    _flipAnim = CurvedAnimation(
      parent: _flipController,
      curve: AppMotion.standard,
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    HapticFeedback.selectionClick();
    if (_flipController.isAnimating) return;
    setState(() {
      _isFlipped = !_isFlipped;
    });
    if (_isFlipped) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  Widget _buildCardShell({required Widget child, required bool backSide}) {
    final bool isMastered = widget.isMastered;
    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.enter,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: backSide
            ? AppColors.paperAlt
            : (isMastered ? AppColors.successSoft.withValues(alpha: 0.42) : AppColors.surface),
        borderRadius: AppRadius.card,
        border: Border.all(
          color: backSide
              ? AppColors.accentBorder
              : (isMastered ? AppColors.successBorder : AppColors.hairline),
          width: AppElevation.hairlineWidth,
        ),
      ),
      child: child,
    );
  }

  Widget _buildFrontFace() {
    final item = widget.item;
    final bool isExpanded = widget.isExpanded;

    return _buildCardShell(
      backSide: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        Text(
                          item.word,
                          style: AppTypography.cardHeadline.copyWith(fontSize: 19),
                        ),
                        if (item.partOfSpeech.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.accentSoft,
                              borderRadius: AppRadius.control,
                              border: Border.all(color: AppColors.accentBorder),
                            ),
                            child: Text(
                              item.partOfSpeech.toLowerCase(),
                              style: AppTypography.metaLabel.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (item.phonetic.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.phonetic,
                        style: AppTypography.phonetic.copyWith(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Material(
                color: AppColors.paperAlt,
                borderRadius: AppRadius.control,
                child: InkWell(
                  key: ValueKey('flip_word_card_${item.word}'),
                  onTap: _toggleFlip,
                  borderRadius: AppRadius.control,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.flip_rounded,
                      size: 18,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: AppColors.paperAlt,
                borderRadius: AppRadius.control,
                child: InkWell(
                  onTap: widget.onSpeak,
                  borderRadius: AppRadius.control,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.volume_up_rounded,
                      size: 18,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _MasteredPillToggle(
                key: ValueKey('mastered_toggle_${item.word}'),
                isMastered: widget.isMastered,
                onTap: widget.onToggleMastered,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            item.meaningVi,
            style: AppTypography.sectionTitle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.success,
            ),
          ),
          if (item.exampleEn.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: widget.onToggleExpand,
              borderRadius: AppRadius.panel,
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.enter,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isExpanded
                      ? AppColors.paper
                      : AppColors.paperAlt.withValues(alpha: 0.72),
                  borderRadius: AppRadius.panel,
                  border: Border.all(
                    color: isExpanded ? AppColors.hairlineStrong : AppColors.hairline,
                    width: AppElevation.hairlineWidth,
                  ),
                ),
                child: AnimatedSize(
                  duration: AppMotion.fast,
                  curve: AppMotion.enter,
                  alignment: Alignment.topLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              '"${item.exampleEn}"',
                              style: AppTypography.subtitleTranslated.copyWith(
                                fontSize: 13,
                                color: AppColors.inkSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                          if (item.exampleVi.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.xs),
                            AnimatedRotation(
                              turns: isExpanded ? 0.5 : 0.0,
                              duration: AppMotion.fast,
                              curve: AppMotion.enter,
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (isExpanded && item.exampleVi.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        const Divider(height: 1, color: AppColors.hairline),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.translate_rounded,
                                size: 13.5,
                                color: AppColors.accent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.exampleVi,
                                style: AppTypography.metaLabel.copyWith(
                                  fontSize: 12.5,
                                  color: AppColors.ink,
                                  height: 1.4,
                                ),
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
          ],
        ],
      ),
    );
  }

  Widget _buildBackFace() {
    final item = widget.item;
    return _buildCardShell(
      backSide: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: AppRadius.fullPill,
                  border: Border.all(color: AppColors.accentBorder),
                ),
                child: Text(
                  'GHI NHỚ NHANH',
                  style: AppTypography.metaLabel.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppColors.accent,
                  ),
                ),
              ),
              const Spacer(),
              _MasteredPillToggle(
                isMastered: widget.isMastered,
                onTap: widget.onToggleMastered,
              ),
              const SizedBox(width: 6),
              Material(
                color: AppColors.surface,
                borderRadius: AppRadius.control,
                child: InkWell(
                  onTap: _toggleFlip,
                  borderRadius: AppRadius.control,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.flip_rounded, size: 18, color: AppColors.accent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Column(
              children: [
                Text(
                  item.word,
                  textAlign: TextAlign.center,
                  style: AppTypography.readerHeadline.copyWith(fontSize: 21),
                ),
                if (item.phonetic.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.phonetic,
                    style: AppTypography.phonetic.copyWith(fontSize: 13),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.meaningVi,
                  textAlign: TextAlign.center,
                  style: AppTypography.sectionTitle.copyWith(
                    fontSize: 15.5,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
          if (item.exampleEn.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: AppSpacing.cardPaddingCompact,
              decoration: AppElevation.editorialCard(borderRadius: AppRadius.panel),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${item.exampleEn}"',
                    style: AppTypography.featuredQuote.copyWith(
                      fontSize: 13.5,
                      color: AppColors.ink,
                      height: 1.45,
                    ),
                  ),
                  if (item.exampleVi.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      item.exampleVi,
                      style: AppTypography.metaLabel.copyWith(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) {
        if (mounted) setState(() => _isPressed = true);
      },
      onTapUp: (_) {
        if (mounted) setState(() => _isPressed = false);
      },
      onTapCancel: () {
        if (mounted) setState(() => _isPressed = false);
      },
      onTap: _toggleFlip,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: AppMotion.micro,
        curve: AppMotion.tactile,
        child: AnimatedBuilder(
          animation: _flipAnim,
          builder: (context, _) {
            final double angle = _flipAnim.value * math.pi;
            final bool showBack = angle > (math.pi / 2);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(angle),
              child: showBack
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(math.pi),
                      child: _buildBackFace(),
                    )
                  : _buildFrontFace(),
            );
          },
        ),
      ),
    );
  }
}

class _MasteredPillToggle extends StatefulWidget {
  final bool isMastered;
  final VoidCallback onTap;

  const _MasteredPillToggle({
    super.key,
    required this.isMastered,
    required this.onTap,
  });

  @override
  State<_MasteredPillToggle> createState() => _MasteredPillToggleState();
}

class _MasteredPillToggleState extends State<_MasteredPillToggle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: AppMotion.micro,
        curve: AppMotion.enter,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.enter,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: widget.isMastered ? AppColors.successSoft : AppColors.paperAlt,
            borderRadius: AppRadius.fullPill,
            border: Border.all(
              color: widget.isMastered ? AppColors.success : AppColors.hairlineStrong,
              width: AppElevation.hairlineWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.isMastered
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey<bool>(widget.isMastered),
                  size: 15,
                  color: widget.isMastered ? AppColors.success : AppColors.muted,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'Đã thuộc',
                style: AppTypography.metaLabel.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: widget.isMastered ? AppColors.success : AppColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeckFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DeckFilterChip({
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
          curve: AppMotion.enter,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.paperAlt,
            borderRadius: AppRadius.fullPill,
            border: Border.all(
              color: selected ? AppColors.ink : AppColors.hairline,
              width: AppElevation.hairlineWidth,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.metaLabel.copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Colors.white : AppColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
