import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../widgets/topic_thumbnail.dart';
import '../widgets/word_match_mascot.dart';
import 'saved_words_list_screen.dart';
import 'vocab_deck_detail_screen.dart';
import 'word_match_setup_screen.dart';

/// Màn hình Level 2 — Danh sách các chủ đề được đánh số thuộc một lộ trình học:
/// - Thanh AppBar tương tác (Quick Track Switcher) chuyển nhanh giữa các lộ trình
/// - Starter Hero Card "Let's practice with AppEl" với linh vật cún 3D
/// - Danh sách thẻ chủ đề có ảnh thu nhỏ bo góc 56x56 (1:1), tiêu đề song ngữ & dấu hoàn thành
class VocabTrackTopicsScreen extends StatefulWidget {
  final String initialCategory; // 'toeic' | 'basic' | 'career'

  const VocabTrackTopicsScreen({
    super.key,
    required this.initialCategory,
  });

  @override
  State<VocabTrackTopicsScreen> createState() => _VocabTrackTopicsScreenState();
}

class _VocabTrackTopicsScreenState extends State<VocabTrackTopicsScreen> {
  late String _activeCategory;
  bool _isLoadingTrackMatch = false;

  @override
  void initState() {
    super.initState();
    _activeCategory = widget.initialCategory;
    DictionaryService.instance.loadDeckIndex();
  }

  String _trackTitle(String category) {
    switch (category) {
      case 'toeic':
        return 'NEW TOEIC';
      case 'basic':
        return 'TỪ VỰNG CƠ BẢN';
      default:
        return 'TIẾNG ANH NGÀNH NGHỀ';
    }
  }

  IconData _trackIcon(String category) {
    switch (category) {
      case 'toeic':
        return Icons.workspace_premium_rounded;
      case 'basic':
        return Icons.chat_bubble_outline_rounded;
      default:
        return Icons.public_rounded;
    }
  }

  Color _trackAccent(BuildContext context, String category) {
    final scheme = Theme.of(context).colorScheme;
    switch (category) {
      case 'toeic':
        return scheme.primary;
      case 'basic':
        return scheme.secondary;
      default:
        return const Color(0xFF059669);
    }
  }

  IconData _iconForDeck(String key) {
    switch (key) {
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
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final options = const [
          ('toeic', 'NEW TOEIC', 'Ôn luyện TOEIC chuẩn công sở', Icons.workspace_premium_rounded),
          ('basic', 'TỪ VỰNG CƠ BẢN', 'Nền tảng giao tiếp & đọc hiểu', Icons.chat_bubble_outline_rounded),
          ('career', 'TIẾNG ANH NGÀNH NGHỀ', 'Từ vựng chuyên sâu đa lĩnh vực', Icons.public_rounded),
          ('saved', 'SỔ TAY ĐỌC BÁO CỦA TÔI', 'Từ vựng bạn đã lưu từ báo song ngữ', Icons.bookmarks_rounded),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Chuyển nhanh lộ trình học',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map((opt) {
                  final id = opt.$1;
                  final title = opt.$2;
                  final desc = opt.$3;
                  final icon = opt.$4;
                  final bool isCurrent = id == _activeCategory;
                  final Color accent = id == 'saved'
                      ? const Color(0xFF059669)
                      : _trackAccent(sheetCtx, id);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: isCurrent
                          ? accent.withValues(alpha: 0.10)
                          : colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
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
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(icon, color: accent, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      desc,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isCurrent)
                                Icon(Icons.check_circle_rounded, color: accent, size: 22)
                              else
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: colorScheme.onSurfaceVariant,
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
    final colorScheme = Theme.of(context).colorScheme;
    return _TactileLessonCardShell(
      key: const ValueKey('track_starter_hero_card'),
      onTap: _startTrackWordMatch,
      backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.36),
      borderColor: accent.withValues(alpha: 0.45),
      lipColor: accent.withValues(alpha: 0.85),
      child: Stack(
        children: [
          Row(
            children: [
              Container(
                width: 68,
                height: 68,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.surface,
                    border: Border.all(color: accent.withValues(alpha: 0.16), width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: const WordMatchMascot(
                    mood: MascotMood.idle,
                    size: 54,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(
                      "Let's practice with AppEl",
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isLoadingTrackMatch
                          ? 'Đang chuẩn bị bộ từ luyện tập...'
                          : 'Khởi động nối từ nhanh cùng mảng này',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.play_circle_filled_rounded,
                color: accent,
                size: 32,
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Luyện nhanh',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicLessonCard(
    BuildContext context, {
    required VocabDeckMeta deck,
    required int number,
    required bool isNextRecommended,
    required Color accent,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final cachedWords = DictionaryService.instance.getCachedDeckWords(deck.id);
    final int total =
        cachedWords != null && cachedWords.isNotEmpty ? cachedWords.length : deck.wordCount;
    final int mastered =
        DictionaryService.instance.getDeckMasteredCount(deck.id, cachedWords);
    final double ratio = total == 0 ? 0.0 : (mastered / total).clamp(0.0, 1.0);
    final bool isCompleted = total > 0 && mastered >= total;

    return _TactileLessonCardShell(
      key: ValueKey('deck_card_${deck.id}'),
      onTap: () => _openDeckDetail(deck),
      backgroundColor: colorScheme.surface,
      borderColor: isNextRecommended
          ? accent
          : (isCompleted ? const Color(0xFF10B981).withValues(alpha: 0.55) : colorScheme.outlineVariant),
      borderWidth: isNextRecommended ? 2.0 : 1.2,
      lipColor: isNextRecommended
          ? accent.withValues(alpha: 0.85)
          : colorScheme.outlineVariant,
      glowColor: isNextRecommended ? accent.withValues(alpha: 0.14) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            // 56x56 Rounded-Square Thumbnail (1:1) with subtle border, shadow & fallback icon
            TopicThumbnail(
              imageAsset: deck.imageAsset,
              fallbackIcon: _iconForDeck(deck.icon),
              accentColor: accent,
              size: 56,
              borderRadius: 12,
              isCompleted: isCompleted,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    deck.englishTitle,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$number. ${deck.vietnameseTitle}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface.withValues(alpha: 0.82),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$mastered/$total từ đã thuộc · ${deck.level}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isCompleted
                                ? const Color(0xFF059669)
                                : colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 4.5,
                      backgroundColor: colorScheme.outlineVariant.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isCompleted ? const Color(0xFF059669) : accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color accent = _trackAccent(context, _activeCategory);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleSpacing: 4,
        title: InkWell(
          key: const ValueKey('track_switcher_button'),
          onTap: _openQuickTrackSwitcher,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(_trackIcon(_activeCategory), color: accent, size: 18),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _trackTitle(_activeCategory),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.3,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: colorScheme.onSurface,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: DictionaryService.instance,
        builder: (context, _) {
          final decks = DictionaryService.instance.getDecksByCategory(_activeCategory);
          int nextUncompletedIndex = -1;
          for (int i = 0; i < decks.length; i++) {
            final d = decks[i];
            final m = DictionaryService.instance.getDeckMasteredCount(d.id);
            if (m < d.wordCount) {
              nextUncompletedIndex = i;
              break;
            }
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            itemCount: decks.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildStarterHeroCard(context, accent),
                );
              }
              final deckIndex = index - 1;
              final deck = decks[deckIndex];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _buildTopicLessonCard(
                  context,
                  deck: deck,
                  number: deckIndex + 1,
                  isNextRecommended: deckIndex == nextUncompletedIndex,
                  accent: accent,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TactileLessonCardShell extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final Color lipColor;
  final Color? glowColor;

  const _TactileLessonCardShell({
    super.key,
    required this.child,
    required this.onTap,
    required this.backgroundColor,
    required this.borderColor,
    this.borderWidth = 1.2,
    required this.lipColor,
    this.glowColor,
  });

  @override
  State<_TactileLessonCardShell> createState() => _TactileLessonCardShellState();
}

class _TactileLessonCardShellState extends State<_TactileLessonCardShell> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final double lipHeight = _isPressed ? 1.0 : 4.0;
    final double translateY = _isPressed ? 3.0 : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0.0, translateY, 0.0),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: widget.borderColor, width: widget.borderWidth),
            boxShadow: [
              BoxShadow(
                color: widget.lipColor,
                offset: Offset(0, lipHeight),
                blurRadius: 0,
              ),
              if (widget.glowColor != null)
                BoxShadow(
                  color: widget.glowColor!,
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
