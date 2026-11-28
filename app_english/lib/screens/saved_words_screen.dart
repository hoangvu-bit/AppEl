import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/flashcard_review_dialog.dart';
import '../widgets/mascot_widget.dart';
import 'home_news_screen.dart';
import 'saved_words_list_screen.dart';
import 'vocab_track_topics_screen.dart';
import 'word_match_setup_screen.dart';

export '../widgets/flashcard_review_dialog.dart';

/// Màn hình Level 1 — Lộ trình Từ vựng Đọc Báo (News Vocabulary Overview):
/// - Chỉ đọc `decks_index.json` + bộ đếm nhẹ trong SharedPreferences (lazy-loading cấp tệp)
/// - 5 Mảng học tập hướng tới đọc báo tiếng Anh:
///   News Core (Nền tảng Báo chí), Headline English (Tiếng Anh Tiêu đề),
///   News Beats (Từ vựng Chuyên mục), Sổ tay Đọc báo & Phòng Luyện tập
/// - Giao diện Modern Editorial đồng bộ hoàn toàn với Level 2, Level 3 & Home News
class SavedWordsScreen extends StatefulWidget {
  const SavedWordsScreen({super.key});

  @override
  State<SavedWordsScreen> createState() => _SavedWordsScreenState();
}

class _SavedWordsScreenState extends State<SavedWordsScreen> {
  String _selectedSegment = 'all'; // 'all' | 'courses' | 'personal'

  @override
  void initState() {
    super.initState();
    _initTrackIndex();
  }

  /// Chỉ nạp file mục lục nhẹ `decks_index.json` khi mở tab Từ vựng.
  Future<void> _initTrackIndex() async {
    await DictionaryService.instance.loadDeckIndex();
  }

  Future<void> _openCourseTrack(String category) async {
    await DictionaryService.instance.setLastOpenedTrack(category);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VocabTrackTopicsScreen(initialCategory: category),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openSavedWordsList() async {
    await DictionaryService.instance.setLastOpenedTrack('saved');
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SavedWordsListScreen(),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openWordMatchSetup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const WordMatchSetupScreen(),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openGeneralFlashcards() async {
    final saved = DictionaryService.instance.savedWords;
    if (saved.isNotEmpty) {
      showDialog(
        context: context,
        builder: (_) => FlashcardReviewDialog(
          words: saved,
          title: 'Sổ tay đọc báo',
        ),
      );
      return;
    }

    var bank = await DictionaryService.instance.getQuizVocabBankWords();
    if (bank.isEmpty) {
      bank = await DictionaryService.instance.loadAllDeckWords();
    }
    if (!mounted || bank.isEmpty) return;

    final sample = List<WordDefinition>.from(bank)..shuffle(math.Random());
    showDialog(
      context: context,
      builder: (_) => FlashcardReviewDialog(
        words: sample.take(20).toList(),
        title: 'Kho từ vựng tổng hợp',
      ),
    );
  }

  void _openArcadePicker() {
    DictionaryService.instance.setLastOpenedTrack('arcade');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.hairlineStrong,
                      borderRadius: AppRadius.fullPill,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Phòng Luyện Tập & Trò Chơi',
                  style: AppTypography.cardHeadline.copyWith(fontSize: 18),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ArcadeSheetTile(
                  icon: Icons.extension_rounded,
                  accent: AppColors.accent,
                  title: 'Nối từ 3D (Word Match)',
                  subtitle: 'Ghép cặp từ phản xạ nhanh 5 thẻ mỗi màn',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _openWordMatchSetup();
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                _ArcadeSheetTile(
                  icon: Icons.style_rounded,
                  accent: AppColors.success,
                  title: 'Lật thẻ Flashcard ngữ cảnh',
                  subtitle: 'Ôn từ kèm câu ví dụ song ngữ lật 3D',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _openGeneralFlashcards();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickMatchBanner(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          _openWordMatchSetup();
        },
        borderRadius: AppRadius.card,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: AppElevation.editorialCard(
            color: AppColors.accentSoft.withValues(alpha: 0.65),
            borderColor: AppColors.accentBorder,
            borderRadius: AppRadius.card,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.control,
                  border: Border.all(
                    color: AppColors.accentBorder,
                    width: AppElevation.hairlineWidth,
                  ),
                ),
                child: const Icon(
                  Icons.extension_rounded,
                  color: AppColors.accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Luyện Nối Từ (Word Match)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelStrong.copyWith(fontSize: 14),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: AppRadius.fullPill,
                ),
                child: const Text(
                  'Chơi ngay',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedFilter() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: AppElevation.tonalPanel(
        color: AppColors.paperAlt,
        borderColor: AppColors.hairline,
        borderRadius: AppRadius.fullPill,
      ),
      child: Row(
        children: [
          _SegmentTab(
            label: 'Tất cả',
            selected: _selectedSegment == 'all',
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedSegment = 'all');
            },
          ),
          _SegmentTab(
            label: 'Lộ trình học',
            selected: _selectedSegment == 'courses',
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedSegment = 'courses');
            },
          ),
          _SegmentTab(
            label: 'Cá nhân & Game',
            selected: _selectedSegment == 'personal',
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedSegment = 'personal');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPersonalNotice() {
    return Container(
      key: const ValueKey('saved_words_empty_notice'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: AppSpacing.cardPadding,
      decoration: AppElevation.editorialCard(
        color: AppColors.surfaceSubtle,
        borderColor: AppColors.hairline,
        borderRadius: AppRadius.card,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const MascotWidget(
            key: ValueKey('saved_words_empty_scoop'),
            pose: ScoopPose.search,
            mode: MascotMotionMode.float,
            size: 74,
            floatAmplitude: 4.0,
            animateEntrance: true,
            semanticLabel: 'Scoop tìm từ vựng trong sổ tay đọc báo',
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sổ tay từ báo còn trống',
                  style: AppTypography.labelStrong.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  'Chạm vào từ xanh khi đọc báo để lưu về ôn tập nhé!',
                  style: AppTypography.metaLabel.copyWith(fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          HomeNewsTabCoordinator.instance.openNewsCategory('All'),
                      icon: const Icon(Icons.explore_outlined, size: 14),
                      label: const Text(
                        'Khám phá tin tức',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      style: AppControlStyles.primaryButton(
                        borderRadius: AppRadius.fullPill,
                        minHeight: 34,
                      ).copyWith(
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openCourseTrack('news_core'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Hoặc học News Core →',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = DictionaryService.instance;

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: service,
          builder: (context, _) {
            final savedWords = service.savedWords;
            final int savedMastered = savedWords
                .where((w) => service.isWordMastered(w.word))
                .length;

            final coreDecks = service.getDecksByCategory('news_core');
            final coreTotal = service.getTrackTotalWords('news_core');
            final coreMastered = service.getTrackMasteredCount('news_core');

            final headlineDecks = service.getDecksByCategory('headline_english');
            final headlineTotal = service.getTrackTotalWords('headline_english');
            final headlineMastered = service.getTrackMasteredCount('headline_english');

            final beatsDecks = service.getDecksByCategory('news_beats');
            final beatsTotal = service.getTrackTotalWords('news_beats');
            final beatsMastered = service.getTrackMasteredCount('news_beats');

            final int totalAllWords = math.max(
              service.totalTrackableVocabularyCount,
              coreTotal + headlineTotal + beatsTotal,
            );

            final String activeTrackId = DictionaryService.normalizeTrackCategory(
              service.lastOpenedTrackId,
            );

            final allTracks = <_TrackItemData>[
              _TrackItemData(
                id: 'news_core',
                title: 'News Core (Nền tảng Báo chí)',
                goal: 'Động từ tường thuật, từ nối lập luận & biến động số liệu',
                scope: '${coreDecks.length} bộ từ · $coreTotal từ cốt lõi đọc báo',
                mastered: coreMastered,
                total: coreTotal,
                progressLabel: '$coreMastered/$coreTotal từ đã thuộc',
                icon: Icons.article_outlined,
                accentColor: AppColors.accent,
                onTap: () => _openCourseTrack('news_core'),
              ),
              _TrackItemData(
                id: 'headline_english',
                title: 'Headline English (Tiếng Anh Tiêu đề)',
                goal: 'Từ khóa ngắn gọn, sắc bén: spark, slash, vow, loom, probe...',
                scope: '${headlineDecks.length} bộ từ · $headlineTotal từ tiêu đề báo chí',
                mastered: headlineMastered,
                total: headlineTotal,
                progressLabel: '$headlineMastered/$headlineTotal từ đã thuộc',
                icon: Icons.bolt_rounded,
                accentColor: AppColors.warning,
                onTap: () => _openCourseTrack('headline_english'),
              ),
              _TrackItemData(
                id: 'news_beats',
                title: 'News Beats (Từ vựng Chuyên mục)',
                goal: 'Technology, Business, World, Science & Lifestyle',
                scope: '${beatsDecks.length} chủ đề · $beatsTotal từ chuyên mục báo chí',
                mastered: beatsMastered,
                total: beatsTotal,
                progressLabel: '$beatsMastered/$beatsTotal từ đã thuộc',
                icon: Icons.public_rounded,
                accentColor: AppColors.success,
                onTap: () => _openCourseTrack('news_beats'),
              ),
              _TrackItemData(
                id: 'saved',
                title: 'SỔ TAY ĐỌC BÁO CỦA TÔI',
                goal: 'Tổng hợp toàn bộ từ bạn đã tra & lưu khi đọc báo',
                scope: '${savedWords.length} từ đã lưu · Sổ tay cá nhân',
                mastered: savedMastered,
                total: savedWords.length,
                progressLabel: '$savedMastered/${savedWords.length} từ đã thuộc',
                icon: Icons.bookmarks_rounded,
                accentColor: AppColors.categoryScience,
                onTap: _openSavedWordsList,
              ),
              _TrackItemData(
                id: 'arcade',
                title: 'PHÒNG LUYỆN TẬP & TRÒ CHƠI',
                goal: 'Phản xạ nhanh với Nối từ 3D (Word Match) & Flashcard',
                scope: '$totalAllWords+ từ vựng sẵn sàng · Nối từ & Lật thẻ',
                mastered: service.masteredWordCount,
                total: totalAllWords,
                progressLabel: 'Mở phòng luyện tập · Nối từ & Flashcard',
                icon: Icons.sports_esports_rounded,
                accentColor: AppColors.accent,
                onTap: _openArcadePicker,
              ),
            ];

            final tracks = allTracks.where((track) {
              if (_selectedSegment == 'courses') {
                return track.id == 'news_core' ||
                    track.id == 'headline_english' ||
                    track.id == 'news_beats';
              }
              if (_selectedSegment == 'personal') {
                return track.id == 'saved' || track.id == 'arcade';
              }
              return true;
            }).toList();

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft,
                                borderRadius: AppRadius.panel,
                                border: Border.all(
                                  color: AppColors.accentBorder,
                                  width: AppElevation.hairlineWidth,
                                ),
                              ),
                              child: const Icon(
                                Icons.map_outlined,
                                color: AppColors.accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                'LỘ TRÌNH TỪ VỰNG',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.cardHeadline.copyWith(
                                  fontSize: 19,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Chọn mảng từ vựng bạn muốn chinh phục',
                          textAlign: TextAlign.center,
                          style: AppTypography.metaLabel.copyWith(fontSize: 13.5),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildQuickMatchBanner(context),
                        const SizedBox(height: AppSpacing.sm),
                        _buildSegmentedFilter(),
                      ],
                    ),
                  ),
                ),
                if (_selectedSegment == 'personal' && savedWords.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xxs,
                      AppSpacing.md,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _buildEmptyPersonalNotice(),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xxs,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final track = tracks[index];
                        final bool isFeatured = track.id == activeTrackId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: _MajorTrackCard(
                            key: ValueKey('track_card_${track.id}'),
                            data: track,
                            isFeatured: isFeatured,
                          ),
                        );
                      },
                      childCount: tracks.length,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.tactile,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: AppRadius.fullPill,
            boxShadow: selected ? AppElevation.subtleAmbient : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelStrong.copyWith(
              fontSize: 12.5,
              color: selected ? AppColors.accent : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcadeSheetTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ArcadeSheetTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.card,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.card,
        child: Container(
          padding: AppSpacing.cardPaddingCompact,
          decoration: AppElevation.editorialCard(borderRadius: AppRadius.card),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: AppRadius.panel,
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.labelStrong.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.metaLabel.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackItemData {
  final String id;
  final String title;
  final String goal;
  final String scope;
  final int mastered;
  final int total;
  final String progressLabel;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _TrackItemData({
    required this.id,
    required this.title,
    required this.goal,
    required this.scope,
    required this.mastered,
    required this.total,
    required this.progressLabel,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });
}

class _MajorTrackCard extends StatefulWidget {
  final _TrackItemData data;
  final bool isFeatured;

  const _MajorTrackCard({
    super.key,
    required this.data,
    required this.isFeatured,
  });

  @override
  State<_MajorTrackCard> createState() => _MajorTrackCardState();
}

class _MajorTrackCardState extends State<_MajorTrackCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final bool isFeatured = widget.isFeatured;
    final double ratio =
        data.total <= 0 ? 0.0 : (data.mastered / data.total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isFeatured)
          const Padding(
            padding: EdgeInsets.only(left: 16, bottom: 2),
            child: _SpeechBubbleBadge(
              label: 'BẮT ĐẦU!',
              color: AppColors.accent,
              textColor: Colors.white,
            ),
          ),
        AnimatedScale(
          scale: _isPressed ? 0.985 : 1.0,
          duration: AppMotion.micro,
          curve: AppMotion.tactile,
          child: Material(
            color: Colors.transparent,
            borderRadius: AppRadius.card,
            child: InkWell(
              onHighlightChanged: (pressed) {
                if (mounted) setState(() => _isPressed = pressed);
              },
              onTap: () {
                HapticFeedback.lightImpact();
                data.onTap();
              },
              borderRadius: AppRadius.card,
              child: Container(
                padding: AppSpacing.cardPadding,
                decoration: BoxDecoration(
                  color: isFeatured
                      ? AppColors.accentSoft.withValues(alpha: 0.55)
                      : AppColors.surface,
                  borderRadius: AppRadius.card,
                  border: Border.all(
                    color: isFeatured ? AppColors.accent : AppColors.hairline,
                    width: isFeatured ? 1.5 : AppElevation.hairlineWidth,
                  ),
                  boxShadow: AppElevation.subtleAmbient,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isFeatured
                                ? AppColors.surface
                                : data.accentColor.withValues(alpha: 0.12),
                            borderRadius: AppRadius.panel,
                            border: Border.all(
                              color: isFeatured
                                  ? AppColors.accentBorder
                                  : Colors.transparent,
                              width: AppElevation.hairlineWidth,
                            ),
                          ),
                          child: Icon(
                            data.icon,
                            color: data.accentColor,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            data.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardHeadline.copyWith(fontSize: 16.5),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: isFeatured ? AppColors.accent : AppColors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.track_changes_rounded,
                          size: 16,
                          color: data.accentColor,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            data.goal,
                            style: AppTypography.bodyUi.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.school_outlined,
                          size: 16,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            data.scope,
                            style: AppTypography.metaLabel.copyWith(fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            data.progressLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metaLabel.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: data.accentColor,
                            ),
                          ),
                        ),
                        if (data.total > 0 && data.id != 'arcade') ...[
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            '${(ratio * 100).round()}%',
                            style: AppTypography.tabularNumeric.copyWith(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: AppRadius.fullPill,
                      child: LinearProgressIndicator(
                        value: data.id == 'arcade' ? 1.0 : ratio,
                        minHeight: 6,
                        backgroundColor: isFeatured
                            ? AppColors.surface.withValues(alpha: 0.85)
                            : AppColors.paperAlt,
                        valueColor: AlwaysStoppedAnimation<Color>(data.accentColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeechBubbleBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _SpeechBubbleBadge({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: AppRadius.fullPill,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: textColor,
              letterSpacing: 0.5,
            ),
          ),
        ),
        CustomPaint(
          size: const Size(12, 6),
          painter: _BubblePointerPainter(color: color),
        ),
      ],
    );
  }
}

class _BubblePointerPainter extends CustomPainter {
  final Color color;

  const _BubblePointerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BubblePointerPainter oldDelegate) =>
      oldDelegate.color != color;
}
