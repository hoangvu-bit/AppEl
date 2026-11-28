import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../widgets/flashcard_review_dialog.dart';
import '../widgets/word_lookup_bottom_sheet.dart';
import 'word_match_setup_screen.dart';

/// Màn hình danh sách từ vựng đã lưu khi đọc báo:
/// - Thanh tìm kiếm dạng pill kèm debounce 250ms
/// - Phân trang lũy tiến 20 từ/lượt qua ScrollController
/// - Lọc Đã thuộc / Chưa thuộc, phát âm offline, xóa từ & ôn Flashcard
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

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sổ Tay Đọc Báo',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
                letterSpacing: -0.4,
              ),
            ),
            AnimatedBuilder(
              animation: DictionaryService.instance,
              builder: (context, _) {
                return Text(
                  '${DictionaryService.instance.savedWords.length} từ đã lưu bền vững',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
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
                padding: const EdgeInsets.only(right: 8.0),
                child: TextButton.icon(
                  onPressed: () =>
                      _openFlashcardDialog(DictionaryService.instance.savedWords),
                  icon: const Icon(Icons.style_rounded, size: 18, color: Color(0xFF059669)),
                  label: const Text(
                    'Ôn Flashcard',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF059669),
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

          if (allWords.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: const BoxDecoration(
                        color: Color(0xFFECFDF5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.bookmark_border_rounded,
                        size: 56,
                        color: Color(0xFF059669),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Sổ tay đọc báo đang trống',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Khi đọc báo ở tab Khám phá hoặc Dịch URL, bạn hãy chạm vào bất kỳ từ nào rồi bấm "Lưu vào Sổ tay từ vựng" để ôn tập tại đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              // Thanh tìm kiếm dạng pill (debounce 250ms) + bộ lọc
              Container(
                color: colorScheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Tìm kiếm từ hoặc nghĩa tiếng Việt...',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: _clearSearch,
                                tooltip: 'Xóa tìm kiếm',
                              )
                            : null,
                        filled: true,
                        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _FilterChipItem(
                          label: 'Tất cả (${allWords.length})',
                          selected: _filterMode == 'all',
                          onTap: () => _setFilter('all'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipItem(
                          label: 'Chưa thuộc',
                          selected: _filterMode == 'unmastered',
                          onTap: () => _setFilter('unmastered'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipItem(
                          label: 'Đã thuộc',
                          selected: _filterMode == 'mastered',
                          onTap: () => _setFilter('mastered'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openFlashcardDialog(allWords),
                            icon: const Icon(Icons.style_rounded, size: 17),
                            label: const Text(
                              'Flashcard',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              side: BorderSide(
                                color: const Color(0xFF059669).withValues(alpha: 0.45),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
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
                            label: const Text(
                              'Chơi Nối từ',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: colorScheme.onPrimary,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colorScheme.outlineVariant),

              // Danh sách từ vựng phân trang 20 từ/lượt
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'Không tìm thấy từ vựng phù hợp.',
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: displayCount + 1,
                        itemBuilder: (context, index) {
                          if (index == displayCount) {
                            return _buildPaginationFooter(
                              context,
                              displayCount,
                              filtered.length,
                            );
                          }

                          final item = filtered[index];
                          final isMastered =
                              DictionaryService.instance.isWordMastered(item.word);
                          final exampleText = item.exampleEn.isNotEmpty
                              ? item.exampleEn
                              : item.contextSentence;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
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
                            child: InkWell(
                              onTap: () => WordLookupBottomSheet.show(context, item),
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.all(14.0),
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
                                                  fontSize: 17.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: colorScheme.onSurface,
                                                ),
                                              ),
                                              if (item.partOfSpeech.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 8, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: colorScheme.primaryContainer
                                                        .withValues(alpha: 0.65),
                                                    borderRadius: BorderRadius.circular(10),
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
                                        const SizedBox(width: 4),
                                        IconButton(
                                          icon: Icon(
                                            Icons.volume_up_rounded,
                                            size: 19,
                                            color: colorScheme.primary,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                              minWidth: 32, minHeight: 32),
                                          onPressed: () => _speakWord(item.word),
                                          tooltip: 'Phát âm',
                                        ),
                                        InkWell(
                                          key: ValueKey('saved_mastered_toggle_${item.word}'),
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            DictionaryService.instance
                                                .toggleWordMastered(item.word);
                                          },
                                          borderRadius: BorderRadius.circular(999),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isMastered
                                                  ? const Color(0xFFECFDF5)
                                                  : colorScheme.surfaceContainerHighest,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isMastered
                                                      ? Icons.check_circle_rounded
                                                      : Icons.radio_button_unchecked_rounded,
                                                  size: 14,
                                                  color: isMastered
                                                      ? const Color(0xFF059669)
                                                      : colorScheme.onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Đã thuộc',
                                                  style: TextStyle(
                                                    fontSize: 11,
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
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                              minWidth: 30, minHeight: 30),
                                          onPressed: () {
                                            DictionaryService.instance
                                                .removeSavedWord(item.word);
                                          },
                                          tooltip: 'Xóa từ',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.meaningVi,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                    if (exampleText.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: colorScheme.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: colorScheme.outlineVariant
                                                .withValues(alpha: 0.7),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '"$exampleText"',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontStyle: FontStyle.italic,
                                                color: colorScheme.onSurfaceVariant,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (item.exampleVi.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                item.exampleVi,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: colorScheme.secondary,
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
                                  ],
                                ),
                              ),
                            ),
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

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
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
