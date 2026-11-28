import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/topic_thumbnail.dart';
import '../widgets/word_match_mascot.dart';
import 'saved_words_list_screen.dart';
import 'vocab_deck_detail_screen.dart';
import 'word_match_setup_screen.dart';

/// Màn hình Level 2 — Danh sách các chủ đề được đánh số thuộc một lộ trình học:
/// - Thanh AppBar tương tác (Quick Track Switcher) chuyển nhanh giữa các lộ trình
/// - Bento Header: Starter Hero Card ("Let's practice with AppEl") + 2 Bento summary tiles
/// - Danh sách thẻ chủ đề tối giản viền hairline 1px, ảnh thu nhỏ 56x56 (1:1) & thanh tiến độ mảnh
class VocabTrackTopicsScreen extends StatefulWidget {
  final String initialCategory; // 'news_core' | 'headline_english' | 'news_beats' | specific beat

  const VocabTrackTopicsScreen({
    super.key,
    required this.initialCategory,
  });

  @override
  State<VocabTrackTopicsScreen> createState() => _VocabTrackTopicsScreenState();
}

class _VocabTrackTopicsScreenState extends State<VocabTrackTopicsScreen> {
  static const List<String> _beatFilterOptions = [
    'Tất cả',
    'Technology',
    'Business',
    'World',
    'Science',
    'Lifestyle',
  ];

  late String _activeCategory;
  String _selectedBeatFilter = 'Tất cả';
  bool _isLoadingTrackMatch = false;

  @override
  void initState() {
    super.initState();
    _activeCategory = DictionaryService.normalizeTrackCategory(widget.initialCategory);
    DictionaryService.instance.loadDeckIndex();
  }

  String _trackTitle(String category) {
    switch (category) {
      case 'news_core':
        return 'News Core · Nền tảng Báo chí';
      case 'headline_english':
        return 'Headline English · Tiêu đề';
      case 'news_beats':
        return 'News Beats · Chuyên mục';
      case 'technology':
        return 'Technology · Công nghệ';
      case 'business':
        return 'Business · Kinh doanh';
      case 'world':
        return 'World · Thế giới';
      case 'science':
        return 'Science · Khoa học';
      case 'lifestyle':
        return 'Lifestyle · Đời sống';
      default:
        return 'News Beats · Chuyên mục';
    }
  }

  IconData _trackIcon(String category) {
    switch (category) {
      case 'news_core':
        return Icons.article_outlined;
      case 'headline_english':
        return Icons.bolt_rounded;
      case 'news_beats':
        return Icons.public_rounded;
      default:
        return Icons.public_rounded;
    }
  }

  Color _trackAccent(String category) {
    switch (category) {
      case 'news_core':
        return AppColors.accent;
      case 'headline_english':
        return AppColors.warning;
      case 'news_beats':
        return AppColors.success;
      default:
        return AppColors.forCategory(category);
    }
  }

  String _beatVietnameseName(String beat) {
    switch (beat.trim().toLowerCase()) {
      case 'technology':
        return 'Công nghệ';
      case 'business':
        return 'Kinh doanh';
      case 'world':
        return 'Thế giới';
      case 'science':
        return 'Khoa học';
      case 'lifestyle':
        return 'Đời sống';
      default:
        return 'Báo chí';
    }
  }

  IconData _beatIcon(String beat) {
    switch (beat.trim().toLowerCase()) {
      case 'technology':
        return Icons.memory_rounded;
      case 'business':
        return Icons.trending_up_rounded;
      case 'world':
        return Icons.public_rounded;
      case 'science':
        return Icons.science_rounded;
      case 'lifestyle':
        return Icons.spa_rounded;
      default:
        return Icons.article_outlined;
    }
  }

  String _activeBeatScopeLabel() {
    if (_activeCategory == 'news_core') return 'nền tảng báo chí';
    if (_activeCategory == 'headline_english') return 'tiêu đề báo chí';
    if (_activeCategory == 'news_beats') {
      if (_selectedBeatFilter == 'Tất cả') return 'các chuyên mục';
      return 'mục ${_beatVietnameseName(_selectedBeatFilter)}';
    }
    return 'mục ${_beatVietnameseName(_activeCategory)}';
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

  void _openQuickTrackSwitcher() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth),
      ),
      builder: (sheetCtx) {
        final options = const [
          ('news_core', 'News Core (Nền tảng Báo chí)', 'Tường thuật, từ nối & xu hướng số liệu', Icons.article_outlined),
          ('headline_english', 'Headline English (Tiếng Anh Tiêu đề)', 'Từ khóa sắc bén trên tít báo quốc tế', Icons.bolt_rounded),
          ('news_beats', 'News Beats (Từ vựng Chuyên mục)', 'Technology, Business, World, Science, Lifestyle', Icons.public_rounded),
          ('saved', 'SỔ TAY ĐỌC BÁO CỦA TÔI', 'Từ vựng bạn đã lưu từ báo song ngữ', Icons.bookmarks_rounded),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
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
                  'Chuyển nhanh lộ trình học',
                  style: AppTypography.sectionTitle,
                ),
                const SizedBox(height: AppSpacing.sm),
                ...options.map((opt) {
                  final id = opt.$1;
                  final title = opt.$2;
                  final desc = opt.$3;
                  final icon = opt.$4;
                  final bool isCurrent = id == _activeCategory;
                  final Color accent = id == 'saved' ? AppColors.success : _trackAccent(id);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: isCurrent ? accent.withValues(alpha: 0.08) : AppColors.surface,
                      borderRadius: AppRadius.card,
                      child: InkWell(
                        key: ValueKey('track_switch_option_$id'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.pop(sheetCtx);
                          if (id == 'saved') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SavedWordsListScreen(),
                              ),
                            );
                          } else {
                            DictionaryService.instance.setLastOpenedTrack(id);
                            setState(() => _activeCategory = id);
                          }
                        },
                        borderRadius: AppRadius.card,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.card,
                            border: Border.all(
                              color: isCurrent ? accent : AppColors.hairline,
                              width: isCurrent ? 1.4 : AppElevation.hairlineWidth,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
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
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelStrong.copyWith(fontSize: 14.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      desc,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.metaLabel.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              if (isCurrent)
                                Icon(Icons.check_circle_rounded, color: accent, size: 22)
                              else
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.muted,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startTrackWordMatch() async {
    if (_isLoadingTrackMatch) return;
    setState(() => _isLoadingTrackMatch = true);
    try {
      final words = await DictionaryService.instance.loadTrackWords(_activeCategory);
      if (!mounted) return;
      if (words.isEmpty) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WordMatchSetupScreen(
            customWords: words,
            customTitle: _trackTitle(_activeCategory),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingTrackMatch = false);
      }
    }
  }

  Future<void> _openDeckDetail(VocabDeckMeta deck) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VocabDeckDetailScreen(deck: deck),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildStarterHeroCard(BuildContext context, Color accent) {
    return _EditorialCardShell(
      key: const ValueKey('track_starter_hero_card'),
      onTap: _startTrackWordMatch,
      backgroundColor: AppColors.accentSoft,
      borderColor: AppColors.accentBorder,
      borderWidth: 1.2,
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.5),
            ),
            alignment: Alignment.center,
            child: const WordMatchMascot(
              mood: MascotMood.idle,
              size: 52,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.fullPill,
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    'Luyện nhanh',
                    style: AppTypography.metaLabel.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Let's practice with AppEl",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.cardHeadline.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 2),
                Text(
                  _isLoadingTrackMatch
                      ? 'Đang chuẩn bị bộ từ luyện tập...'
                      : 'Khởi động nối từ nhanh cùng mảng này',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.metaLabel.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
            ),
            child: _isLoadingTrackMatch
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
          ),
        ],
      ),
    );
  }

  /// Bento Summary Row gồm 2 ô thống kê tối giản: Vòng tròn tiến độ từ vựng + Tỉ lệ hoàn thành chủ đề.
  Widget _buildTrackBentoStats({
    required List<VocabDeckMeta> decks,
    required Color accent,
  }) {
    int totalWords = 0;
    int totalMastered = 0;
    int completedDecks = 0;

    for (final d in decks) {
      final cached = DictionaryService.instance.getCachedDeckWords(d.id);
      final int count = cached != null && cached.isNotEmpty ? cached.length : d.wordCount;
      final int mastered = DictionaryService.instance.getDeckMasteredCount(d.id, cached);
      totalWords += count;
      totalMastered += mastered;
      if (count > 0 && mastered >= count) {
        completedDecks++;
      }
    }

    final double wordRatio = totalWords == 0 ? 0.0 : (totalMastered / totalWords).clamp(0.0, 1.0);
    final double deckRatio = decks.isEmpty ? 0.0 : (completedDecks / decks.length).clamp(0.0, 1.0);
    final int percent = (wordRatio * 100).round();

    return Row(
      children: [
        // Bento Tile 1: Tiến độ ghi nhớ từ vựng (Minimalist Ring)
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: AppElevation.editorialCard(borderRadius: AppRadius.card),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: wordRatio),
                        duration: AppMotion.slow,
                        curve: AppMotion.enter,
                        builder: (context, val, _) {
                          return CircularProgressIndicator(
                            value: val,
                            strokeWidth: 3.5,
                            backgroundColor: AppColors.paperAlt,
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          );
                        },
                      ),
                      Text(
                        '$percent%',
                        style: AppTypography.tabularNumeric.copyWith(
                          fontSize: 10,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đã nắm $percent% từ khóa',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                      Text(
                        '$totalMastered/$totalWords (${_activeBeatScopeLabel()})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabularNumeric.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        // Bento Tile 2: Tiến độ các chủ đề (Thin Progress Bar)
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: AppElevation.editorialCard(borderRadius: AppRadius.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chủ đề',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                      ),
                    ),
                    Text(
                      '$completedDecks/${decks.length}',
                      style: AppTypography.tabularNumeric.copyWith(
                        fontSize: 12.5,
                        color: completedDecks == decks.length && decks.isNotEmpty
                            ? AppColors.success
                            : AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: AppRadius.fullPill,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: deckRatio),
                    duration: AppMotion.slow,
                    curve: AppMotion.enter,
                    builder: (context, val, _) {
                      return LinearProgressIndicator(
                        value: val,
                        minHeight: 5,
                        backgroundColor: AppColors.paperAlt,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          completedDecks == decks.length && decks.isNotEmpty
                              ? AppColors.success
                              : accent,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Lưới Bento giới thiệu nhanh 3 lộ trình đọc báo & 5 Chuyên mục tin tức (News Beats)
  /// với chỉ số tiến độ đọc hiểu theo từng chuyên mục.
  Widget _buildNewsTracksAndBeatsBento() {
    final service = DictionaryService.instance;
    const trackTabs = [
      ('news_core', 'News Core', Icons.article_outlined),
      ('headline_english', 'Headline', Icons.bolt_rounded),
      ('news_beats', 'News Beats', Icons.public_rounded),
    ];

    const beatCategories = [
      'Technology',
      'Business',
      'World',
      'Science',
      'Lifestyle',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 3 Lộ trình chính dạng Bento Switcher
        Row(
          children: List.generate(trackTabs.length, (i) {
            final item = trackTabs[i];
            final id = item.$1;
            final label = item.$2;
            final icon = item.$3;
            final selected = _activeCategory == id;
            final accent = _trackAccent(id);
            final total = service.getTrackTotalWords(id);
            final mastered = service.getTrackMasteredCount(id);
            final ratio = total == 0 ? 0.0 : (mastered / total).clamp(0.0, 1.0);
            final pct = (ratio * 100).round();

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < trackTabs.length - 1 ? AppSpacing.xs : 0),
                child: Material(
                  color: selected ? accent.withValues(alpha: 0.09) : AppColors.surface,
                  borderRadius: AppRadius.panel,
                  child: InkWell(
                    key: ValueKey('bento_track_tab_$id'),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      DictionaryService.instance.setLastOpenedTrack(id);
                      setState(() {
                        _activeCategory = id;
                        if (id != 'news_beats') {
                          _selectedBeatFilter = 'Tất cả';
                        }
                      });
                    },
                    borderRadius: AppRadius.panel,
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      curve: AppMotion.enter,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.panel,
                        border: Border.all(
                          color: selected ? accent : AppColors.hairline,
                          width: selected ? 1.4 : AppElevation.hairlineWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(icon, size: 14, color: selected ? accent : AppColors.muted),
                              const Spacer(),
                              Text(
                                '$pct%',
                                style: AppTypography.tabularNumeric.copyWith(
                                  fontSize: 11,
                                  color: selected ? accent : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelStrong.copyWith(
                              fontSize: 12,
                              color: selected ? accent : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: AppRadius.fullPill,
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 3.5,
                              backgroundColor: AppColors.paperAlt,
                              valueColor: AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),

        if (_activeCategory == 'news_beats' && _selectedBeatFilter == 'Tất cả') ...[
          const SizedBox(height: AppSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              const double gap = AppSpacing.xs;
              final int cols = constraints.maxWidth >= 260 ? 2 : 1;
              final double tileWidth =
                  (constraints.maxWidth - (gap * (cols - 1))) / cols;

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: beatCategories.map((beat) {
                  final beatKey = beat.toLowerCase();
                  final total = service.getTrackTotalWords(beatKey);
                  final mastered = service.getTrackMasteredCount(beatKey);
                  final ratio = total == 0 ? 0.0 : (mastered / total).clamp(0.0, 1.0);
                  final pct = (ratio * 100).round();
                  final accent = AppColors.forCategory(beat);
                  final isSelected = _selectedBeatFilter.toLowerCase() == beatKey;
                  final beatVi = _beatVietnameseName(beat);

                  return SizedBox(
                    width: tileWidth,
                    child: Material(
                      color: isSelected ? accent.withValues(alpha: 0.09) : AppColors.surface,
                      borderRadius: AppRadius.card,
                      child: InkWell(
                        key: ValueKey('bento_beat_card_$beatKey'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedBeatFilter = isSelected ? 'Tất cả' : beat;
                          });
                        },
                        borderRadius: AppRadius.card,
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          curve: AppMotion.enter,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.card,
                            border: Border.all(
                              color: isSelected ? accent : AppColors.hairline,
                              width: isSelected ? 1.5 : AppElevation.hairlineWidth,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.12),
                                      borderRadius: AppRadius.control,
                                    ),
                                    child: Icon(_beatIcon(beat), size: 14, color: accent),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      beat,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelStrong.copyWith(
                                        fontSize: 12.5,
                                        color: isSelected ? accent : AppColors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Đã nắm $pct% từ khóa mục $beatVi',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.metaLabel.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.inkSecondary,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: AppRadius.fullPill,
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 3.5,
                                  backgroundColor: AppColors.paperAlt,
                                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ] else if (_activeCategory == 'news_beats') ...[
          const SizedBox(height: AppSpacing.xs),
          Builder(
            builder: (context) {
              final beatKey = _selectedBeatFilter.toLowerCase();
              final total = service.getTrackTotalWords(beatKey);
              final mastered = service.getTrackMasteredCount(beatKey);
              final ratio = total == 0 ? 0.0 : (mastered / total).clamp(0.0, 1.0);
              final pct = (ratio * 100).round();
              final accent = AppColors.forCategory(_selectedBeatFilter);
              final beatVi = _beatVietnameseName(_selectedBeatFilter);

              return Container(
                key: ValueKey('bento_beat_card_$beatKey'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: AppElevation.editorialCard(
                  color: accent.withValues(alpha: 0.08),
                  borderColor: accent.withValues(alpha: 0.35),
                  borderRadius: AppRadius.panel,
                ),
                child: Row(
                  children: [
                    Icon(_beatIcon(_selectedBeatFilter), size: 18, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đã nắm $pct% từ khóa mục $beatVi ($mastered/$total từ)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelStrong.copyWith(
                          fontSize: 12.5,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() => _selectedBeatFilter = 'Tất cả'),
                      child: Text(
                        'Xem 5 mục',
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildTopicLessonCard(
    BuildContext context, {
    required VocabDeckMeta deck,
    required int number,
    required bool isNextRecommended,
    required Color accent,
  }) {
    final cachedWords = DictionaryService.instance.getCachedDeckWords(deck.id);
    final int total =
        cachedWords != null && cachedWords.isNotEmpty ? cachedWords.length : deck.wordCount;
    final int mastered =
        DictionaryService.instance.getDeckMasteredCount(deck.id, cachedWords);
    final double ratio = total == 0 ? 0.0 : (mastered / total).clamp(0.0, 1.0);
    final bool isCompleted = total > 0 && mastered >= total;
    final Color progressColor = isCompleted ? AppColors.success : accent;

    return _EditorialCardShell(
      key: ValueKey('deck_card_${deck.id}'),
      onTap: () => _openDeckDetail(deck),
      backgroundColor: AppColors.surface,
      borderColor: isCompleted
          ? AppColors.successBorder
          : (isNextRecommended ? accent.withValues(alpha: 0.75) : AppColors.hairline),
      borderWidth: isNextRecommended ? 1.5 : AppElevation.hairlineWidth,
      child: Row(
        children: [
          // 56x56 Rounded-Square Thumbnail (1:1)
          TopicThumbnail(
            imageAsset: deck.imageAsset,
            fallbackIcon: _iconForDeck(deck.icon),
            accentColor: accent,
            size: 56,
            borderRadius: 12,
            isCompleted: isCompleted,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        deck.englishTitle,
                        style: AppTypography.cardHeadline.copyWith(fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isNextRecommended ? accent.withValues(alpha: 0.12) : AppColors.paperAlt,
                        borderRadius: AppRadius.control,
                        border: Border.all(
                          color: isNextRecommended ? accent.withValues(alpha: 0.35) : AppColors.hairline,
                        ),
                      ),
                      child: Text(
                        deck.level,
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isNextRecommended ? accent : AppColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '$number. ${deck.vietnameseTitle}',
                  style: AppTypography.labelStrong.copyWith(
                    fontSize: 13.5,
                    color: AppColors.inkSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ClipRRect(
                        borderRadius: AppRadius.fullPill,
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 4,
                          backgroundColor: AppColors.paperAlt,
                          valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '$mastered/$total từ đã thuộc',
                          maxLines: 1,
                          style: AppTypography.tabularNumeric.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isCompleted ? AppColors.success : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.muted,
            size: 20,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = _trackAccent(_activeCategory);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        titleSpacing: 4,
        leading: const BackButton(color: AppColors.ink),
        title: InkWell(
          key: const ValueKey('track_switcher_button'),
          onTap: _openQuickTrackSwitcher,
          borderRadius: AppRadius.panel,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: AppRadius.control,
                  ),
                  child: Icon(_trackIcon(_activeCategory), color: accent, size: 18),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    _trackTitle(_activeCategory),
                    style: AppTypography.sectionTitle.copyWith(fontSize: 16.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.ink,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline),
        ),
      ),
      body: AnimatedBuilder(
        animation: DictionaryService.instance,
        builder: (context, _) {
          final allTrackDecks = DictionaryService.instance.getDecksByCategory(_activeCategory);
          final bool showBeatFilter = _activeCategory == 'news_beats';
          final decks = (!showBeatFilter || _selectedBeatFilter == 'Tất cả')
              ? allTrackDecks
              : allTrackDecks
                  .where((d) => d.category.toLowerCase() == _selectedBeatFilter.toLowerCase())
                  .toList(growable: false);

          int nextUncompletedIndex = -1;
          for (int i = 0; i < decks.length; i++) {
            final d = decks[i];
            final m = DictionaryService.instance.getDeckMasteredCount(d.id);
            if (m < d.wordCount) {
              nextUncompletedIndex = i;
              break;
            }
          }

          final int headerItemCount = showBeatFilter ? 4 : 3;

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            itemCount: decks.length + headerItemCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _buildStarterHeroCard(context, accent),
                );
              }
              if (index == 1) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _buildTrackBentoStats(decks: decks, accent: accent),
                );
              }
              if (index == 2) {
                if (showBeatFilter) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _beatFilterOptions.length,
                        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (context, i) {
                          final beat = _beatFilterOptions[i];
                          final selected = _selectedBeatFilter == beat;
                          final chipColor =
                              beat == 'Tất cả' ? AppColors.accent : AppColors.forCategory(beat);
                          return Material(
                            color: Colors.transparent,
                            borderRadius: AppRadius.fullPill,
                            child: InkWell(
                              key: ValueKey('beat_filter_${beat.toLowerCase()}'),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedBeatFilter = beat);
                              },
                              borderRadius: AppRadius.fullPill,
                              child: AnimatedContainer(
                                duration: AppMotion.fast,
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected ? chipColor : AppColors.paperAlt,
                                  borderRadius: AppRadius.fullPill,
                                  border: Border.all(
                                    color: selected ? chipColor : AppColors.hairline,
                                    width: AppElevation.hairlineWidth,
                                  ),
                                ),
                                child: Text(
                                  beat,
                                  style: AppTypography.labelStrong.copyWith(
                                    fontSize: 12.5,
                                    color: selected ? Colors.white : AppColors.inkSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _buildNewsTracksAndBeatsBento(),
                );
              }
              if (showBeatFilter && index == 3) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _buildNewsTracksAndBeatsBento(),
                );
              }
              final deckIndex = index - headerItemCount;
              final deck = decks[deckIndex];
              final deckAccent = deck.isNewsBeat
                  ? AppColors.forCategory(deck.category)
                  : accent;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _buildTopicLessonCard(
                  context,
                  deck: deck,
                  number: deckIndex + 1,
                  isNextRecommended: deckIndex == nextUncompletedIndex,
                  accent: deckAccent,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Khung thẻ Bento/Editorial có viền hairline 1px và phản hồi nhấn nhẹ mượt mà (không dùng đổ bóng nặng).
class _EditorialCardShell extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;

  const _EditorialCardShell({
    super.key,
    required this.child,
    required this.onTap,
    required this.backgroundColor,
    required this.borderColor,
    this.borderWidth = AppElevation.hairlineWidth,
  });

  @override
  State<_EditorialCardShell> createState() => _EditorialCardShellState();
}

class _EditorialCardShellState extends State<_EditorialCardShell> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: AppMotion.micro,
        curve: AppMotion.enter,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.enter,
          padding: AppSpacing.cardPadding,
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: AppRadius.card,
            border: Border.all(color: widget.borderColor, width: widget.borderWidth),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
