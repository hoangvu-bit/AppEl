import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../widgets/flashcard_review_dialog.dart';
import '../widgets/topic_thumbnail.dart';
import 'word_match_setup_screen.dart';

/// Màn hình chi tiết một bộ từ vựng theo chủ đề (TOEIC, Cơ bản, Ngành nghề):
/// - Dùng CustomScrollView + SliverAppBar + SliverList ảo hóa 60fps
/// - Phân trang lũy tiến 20 từ/lượt (20-item progressive pagination)
/// - Nạp lười dữ liệu JSON theo từng bộ và đồng bộ "Đã thuộc" tức thì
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

  Color _accentForCategory(BuildContext context, String category) {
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

  String _categoryLabel(String category) {
    switch (category) {
      case 'toeic':
        return 'TOEIC';
      case 'basic':
        return 'Cơ bản';
      default:
        return 'Ngành nghề';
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

  void _setFilter(String mode) {
    if (_filterMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filterMode = mode;
      _visibleCount = pageSize;
    });
  }

  Widget _buildWordCard(BuildContext context, WordDefinition item) {
    final colorScheme = Theme.of(context).colorScheme;
    final wordKey = item.word.trim().toLowerCase();
    final bool isMastered = DictionaryService.instance.isWordMastered(item.word);
    final bool isExpanded = _expandedExamples.contains(wordKey);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMastered
              ? const Color(0xFF10B981).withValues(alpha: 0.55)
              : colorScheme.outlineVariant,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                      item.word,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (item.partOfSpeech.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.partOfSpeech.toLowerCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    if (item.phonetic.isNotEmpty)
                      Text(
                        item.phonetic,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colorScheme.onSurfaceVariant,
                          fontFamily: 'Courier',
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(
                  Icons.volume_up_rounded,
                  size: 19,
                  color: colorScheme.primary,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _speakWord(item.word),
                tooltip: 'Phát âm',
              ),
              const SizedBox(width: 4),
              InkWell(
                key: ValueKey('mastered_toggle_${item.word}'),
                onTap: () {
                  HapticFeedback.lightImpact();
                  DictionaryService.instance.toggleWordMastered(item.word);
                },
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isMastered
                        ? const Color(0xFFECFDF5)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isMastered
                          ? const Color(0xFF10B981)
                          : colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMastered
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 15,
                        color: isMastered
                            ? const Color(0xFF059669)
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Đã thuộc',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isMastered
                              ? const Color(0xFF059669)
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.meaningVi,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF059669),
            ),
          ),
          if (item.exampleEn.isNotEmpty) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedExamples.remove(wordKey);
                  } else {
                    _expandedExamples.add(wordKey);
                  }
                });
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.7)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '"${item.exampleEn}"',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontStyle: FontStyle.italic,
                              color: colorScheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (item.exampleVi.isNotEmpty)
                          Icon(
                            isExpanded
                                ? Icons.expand_less_rounded
                                : Icons.translate_rounded,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                    if (isExpanded && item.exampleVi.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        item.exampleVi,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.secondary,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(BuildContext context, int displayedCount, int totalCount) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool hasMore = displayedCount < totalCount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: hasMore
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_isTestBinding)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(Icons.more_horiz_rounded, size: 16, color: colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Đang tải thêm ($displayedCount/$totalCount)...',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : Text(
                'Đã hiển thị tất cả $totalCount từ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color accent = _accentForCategory(context, widget.deck.category);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: AnimatedBuilder(
        animation: DictionaryService.instance,
        builder: (context, _) {
          final int totalWords =
              _words.isNotEmpty ? _words.length : widget.deck.wordCount;
          final int masteredCount = DictionaryService.instance
              .getDeckMasteredCount(widget.deck.id, _words);
          final double progress =
              totalWords == 0 ? 0.0 : (masteredCount / totalWords).clamp(0.0, 1.0);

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
                backgroundColor: colorScheme.surface,
                surfaceTintColor: colorScheme.surface,
                elevation: 0,
                scrolledUnderElevation: 1,
                title: Text(
                  widget.deck.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  width: double.infinity,
                  color: colorScheme.surface,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: colorScheme.outlineVariant),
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
                                  isCompleted:
                                      totalWords > 0 && masteredCount >= totalWords,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: accent.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              _categoryLabel(widget.deck.category),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: colorScheme.surfaceContainerHighest,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              widget.deck.level,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: colorScheme.onSurface,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        widget.deck.subtitle,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: colorScheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Tiến độ ghi nhớ',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  '$masteredCount/$totalWords từ đã thuộc',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0.0, end: progress),
                              duration: const Duration(milliseconds: 380),
                              curve: Curves.easeOutCubic,
                              builder: (context, animVal, _) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: animVal,
                                    minHeight: 8,
                                    backgroundColor: colorScheme.outlineVariant.withValues(alpha: 0.55),
                                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading || _words.isEmpty
                                  ? null
                                  : _openDeckFlashcards,
                              icon: const Icon(Icons.style_rounded, size: 18),
                              label: const Text(
                                'Học Flashcard bộ này',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading || _words.isEmpty
                                  ? null
                                  : _openDeckWordMatch,
                              icon: const Icon(Icons.extension_rounded, size: 18),
                              label: const Text(
                                'Chơi Nối từ bộ này',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _DeckFilterChip(
                            label: 'Tất cả ($totalWords)',
                            selected: _filterMode == 'all',
                            onTap: () => _setFilter('all'),
                          ),
                          const SizedBox(width: 8),
                          _DeckFilterChip(
                            label: 'Chưa thuộc',
                            selected: _filterMode == 'unmastered',
                            onTap: () => _setFilter('unmastered'),
                          ),
                          const SizedBox(width: 8),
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
              SliverToBoxAdapter(
                child: Divider(height: 1, color: colorScheme.outlineVariant),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filteredWords.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _filterMode == 'mastered'
                            ? 'Chưa có từ nào được đánh dấu đã thuộc.'
                            : 'Tuyệt vời! Bạn đã thuộc hết các từ trong bộ này.',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? colorScheme.primary : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? colorScheme.onPrimary : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
