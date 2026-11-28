import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../widgets/flashcard_review_dialog.dart';
import 'saved_words_list_screen.dart';
import 'vocab_track_topics_screen.dart';
import 'word_match_setup_screen.dart';

export '../widgets/flashcard_review_dialog.dart';

/// Màn hình Level 1 — Lộ trình Từ vựng (Course Track Overview):
/// - Chỉ đọc `decks_index.json` + bộ đếm nhẹ trong SharedPreferences (lazy-loading cấp tệp)
/// - 5 Lộ trình học lớn: NEW TOEIC, TỪ VỰNG CƠ BẢN, TIẾNG ANH NGÀNH NGHỀ,
///   SỔ TAY ĐỌC BÁO CỦA TÔI và PHÒNG LUYỆN TẬP & TRÒ CHƠI
/// - Thẻ 3D tactile dùng 100% ColorScheme của AppEl
class SavedWordsScreen extends StatefulWidget {
  const SavedWordsScreen({super.key});

  @override
  State<SavedWordsScreen> createState() => _SavedWordsScreenState();
}

class _SavedWordsScreenState extends State<SavedWordsScreen> {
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
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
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
                  'Phòng Luyện Tập & Trò Chơi',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  tileColor: colorScheme.primaryContainer.withValues(alpha: 0.4),
                  leading: Icon(Icons.extension_rounded, color: colorScheme.primary, size: 28),
                  title: const Text(
                    'Nối từ 3D (Word Match)',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('Ghép cặp từ phản xạ nhanh 5 thẻ mỗi màn'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _openWordMatchSetup();
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  tileColor: const Color(0xFFECFDF5),
                  leading: const Icon(Icons.style_rounded, color: Color(0xFF059669), size: 28),
                  title: const Text(
                    'Lật thẻ Flashcard ngữ cảnh',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('Ôn từ kèm câu ví dụ song ngữ lật 3D'),
                  trailing: const Icon(Icons.chevron_right_rounded),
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
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.primaryContainer.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          _openWordMatchSetup();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.primary.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.extension_rounded,
                  color: colorScheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Luyện Nối Từ (Word Match)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Chơi ngay',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final service = DictionaryService.instance;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: service,
          builder: (context, _) {
            final savedWords = service.savedWords;
            final int savedMastered = savedWords
                .where((w) => service.isWordMastered(w.word))
                .length;

            final toeicDecks = service.getDecksByCategory('toeic');
            final toeicTotal = service.getTrackTotalWords('toeic');
            final toeicMastered = service.getTrackMasteredCount('toeic');

            final basicDecks = service.getDecksByCategory('basic');
            final basicTotal = service.getTrackTotalWords('basic');
            final basicMastered = service.getTrackMasteredCount('basic');

            final careerDecks = service.getDecksByCategory('career');
            final careerTotal = service.getTrackTotalWords('career');
            final careerMastered = service.getTrackMasteredCount('career');

            final int totalAllWords = math.max(
              service.totalTrackableVocabularyCount,
              toeicTotal + basicTotal + careerTotal,
            );

            final String activeTrackId = service.lastOpenedTrackId;

            final tracks = <_TrackItemData>[
              _TrackItemData(
                id: 'toeic',
                title: 'NEW TOEIC',
                goal: 'Ôn luyện TOEIC Reading & Listening chuẩn công sở',
                scope: '${toeicDecks.length} chủ đề · $toeicTotal từ TOEIC',
                mastered: toeicMastered,
                total: toeicTotal,
                progressLabel: '$toeicMastered/$toeicTotal từ đã thuộc',
                icon: Icons.workspace_premium_rounded,
                accentColor: colorScheme.primary,
                onTap: () => _openCourseTrack('toeic'),
              ),
              _TrackItemData(
                id: 'basic',
                title: 'TỪ VỰNG CƠ BẢN',
                goal: 'Củng cố nền tảng giao tiếp & đọc hiểu hằng ngày',
                scope: '${basicDecks.length} chủ đề · $basicTotal từ cơ bản',
                mastered: basicMastered,
                total: basicTotal,
                progressLabel: '$basicMastered/$basicTotal từ đã thuộc',
                icon: Icons.chat_bubble_outline_rounded,
                accentColor: colorScheme.secondary,
                onTap: () => _openCourseTrack('basic'),
              ),
              _TrackItemData(
                id: 'career',
                title: 'TIẾNG ANH NGÀNH NGHỀ',
                goal: 'Từ vựng chuyên sâu theo lĩnh vực báo chí quốc tế',
                scope: '${careerDecks.length} chủ đề · $careerTotal từ chuyên ngành',
                mastered: careerMastered,
                total: careerTotal,
                progressLabel: '$careerMastered/$careerTotal từ đã thuộc',
                icon: Icons.public_rounded,
                accentColor: const Color(0xFF059669),
                onTap: () => _openCourseTrack('career'),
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
                accentColor: colorScheme.primary,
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
                accentColor: colorScheme.secondary,
                onTap: _openArcadePicker,
              ),
            ];

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.map_rounded,
                                color: colorScheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'LỘ TRÌNH TỪ VỰNG',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: colorScheme.onSurface,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Chọn mảng từ vựng bạn muốn chinh phục',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildQuickMatchBanner(context),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final track = tracks[index];
                        final bool isFeatured = track.id == activeTrackId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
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
    final colorScheme = Theme.of(context).colorScheme;
    final data = widget.data;
    final bool isFeatured = widget.isFeatured;
    final double ratio =
        data.total <= 0 ? 0.0 : (data.mastered / data.total).clamp(0.0, 1.0);

    final Color bgColor = isFeatured
        ? colorScheme.primaryContainer.withValues(alpha: 0.55)
        : colorScheme.surface;
    final Color borderColor =
        isFeatured ? colorScheme.primary : colorScheme.outlineVariant;
    final Color lipColor =
        isFeatured ? colorScheme.primary : colorScheme.outlineVariant;

    final double lipHeight = _isPressed ? 1.0 : 4.0;
    final double translateY = _isPressed ? 3.0 : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isFeatured)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 2),
            child: _SpeechBubbleBadge(
              label: 'BẮT ĐẦU!',
              color: colorScheme.primary,
              textColor: colorScheme.onPrimary,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _isPressed = true),
            onTapUp: (_) => setState(() => _isPressed = false),
            onTapCancel: () => setState(() => _isPressed = false),
            onTap: () {
              HapticFeedback.lightImpact();
              data.onTap();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, translateY, 0),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: borderColor,
                  width: isFeatured ? 1.8 : 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: lipColor,
                    offset: Offset(0, lipHeight),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isFeatured
                              ? colorScheme.surface
                              : data.accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          data.icon,
                          color: data.accentColor,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          data.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: colorScheme.onSurface,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isFeatured
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.track_changes_rounded,
                        size: 16,
                        color: data.accentColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          data.goal,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.school_rounded,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          data.scope,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        data.progressLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: data.accentColor,
                        ),
                      ),
                      if (data.total > 0 && data.id != 'arcade')
                        Text(
                          '${(ratio * 100).round()}%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: data.id == 'arcade' ? 1.0 : ratio,
                      minHeight: 6,
                      backgroundColor: isFeatured
                          ? colorScheme.surface.withValues(alpha: 0.75)
                          : colorScheme.outlineVariant.withValues(alpha: 0.5),
                      valueColor: AlwaysStoppedAnimation<Color>(data.accentColor),
                    ),
                  ),
                ],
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
            borderRadius: BorderRadius.circular(999),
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
