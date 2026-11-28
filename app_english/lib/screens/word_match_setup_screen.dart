import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import 'word_match_game_screen.dart';

class WordMatchSetupScreen extends StatefulWidget {
  final WordMatchSource? initialSource;
  final List<WordDefinition>? customWords;
  final String? customTitle;

  const WordMatchSetupScreen({
    super.key,
    this.initialSource,
    this.customWords,
    this.customTitle,
  });

  @override
  State<WordMatchSetupScreen> createState() => _WordMatchSetupScreenState();
}

class _WordMatchSetupScreenState extends State<WordMatchSetupScreen> {
  static const List<int> _quickPairOptions = [5, 10, 15, 20];

  bool _isLoading = true;
  WordMatchSource _source = WordMatchSource.combined;
  WordMatchDifficulty _difficulty = WordMatchDifficulty.standard;
  int _selectedPairs = 10;
  int? _requestedQuickPairs;
  List<WordDefinition> _sanitizedCustomWords = [];

  bool get _hasCustomDeck => widget.customWords != null;

  @override
  void initState() {
    super.initState();
    _initVocabularyCounts();
  }

  Future<void> _initVocabularyCounts() async {
    await DictionaryService.instance.getQuizVocabBankWords();
    if (!mounted) return;

    final savedCount = DictionaryService.instance.getAvailableWordMatchCount(WordMatchSource.saved);
    final bankCount = DictionaryService.instance.getAvailableWordMatchCount(WordMatchSource.bank);

    setState(() {
      if (_hasCustomDeck) {
        _sanitizedCustomWords =
            DictionaryService.instance.sanitizeQuizWords(widget.customWords!);
      } else if (widget.initialSource != null) {
        _source = widget.initialSource!;
      } else if (savedCount >= 5) {
        _source = WordMatchSource.saved;
      } else if (savedCount > 0) {
        _source = WordMatchSource.combined;
      } else if (bankCount > 0) {
        _source = WordMatchSource.bank;
      }
      _clampSelectedPairsToSource();
      _isLoading = false;
    });
  }

  int get _availableCount => _hasCustomDeck
      ? _sanitizedCustomWords.length
      : DictionaryService.instance.getAvailableWordMatchCount(_source);

  int get _maxSelectablePairs => _availableCount <= 0 ? 0 : math.min(30, _availableCount);

  void _clampSelectedPairsToSource() {
    final maxPairs = _maxSelectablePairs;
    if (maxPairs == 0) {
      _selectedPairs = 0;
      return;
    }
    final minPairs = math.min(5, maxPairs);
    if (_selectedPairs < minPairs) {
      _selectedPairs = math.min(10, maxPairs);
    }
    if (_selectedPairs > maxPairs) {
      _selectedPairs = maxPairs;
    }
  }

  void _onSelectSource(WordMatchSource newSource) {
    setState(() {
      _source = newSource;
      _requestedQuickPairs = null;
      _clampSelectedPairsToSource();
    });
  }

  void _onSelectQuickPairs(int target) {
    final maxPairs = _maxSelectablePairs;
    setState(() {
      if (maxPairs == 0) {
        _requestedQuickPairs = target;
        _selectedPairs = 0;
      } else if (target > maxPairs) {
        _requestedQuickPairs = target;
        _selectedPairs = maxPairs;
      } else {
        _requestedQuickPairs = null;
        _selectedPairs = target;
      }
    });
  }

  void _switchToCombined({int? targetPairs}) {
    setState(() {
      _source = WordMatchSource.combined;
      final maxPairs = _maxSelectablePairs;
      if (targetPairs != null && maxPairs > 0) {
        _selectedPairs = targetPairs.clamp(math.min(5, maxPairs), maxPairs);
      } else {
        _clampSelectedPairsToSource();
      }
      _requestedQuickPairs = null;
    });
  }

  void _switchToBank({int? targetPairs}) {
    setState(() {
      _source = WordMatchSource.bank;
      final maxPairs = _maxSelectablePairs;
      if (targetPairs != null && maxPairs > 0) {
        _selectedPairs = targetPairs.clamp(math.min(5, maxPairs), maxPairs);
      } else {
        _clampSelectedPairsToSource();
      }
      _requestedQuickPairs = null;
    });
  }

  Future<void> _startGame() async {
    if (_selectedPairs < 2) return;
    final shouldPopToRoot = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => WordMatchGameScreen(
          source: _source,
          pairCount: _selectedPairs,
          difficulty: _difficulty,
          customWords: _hasCustomDeck ? _sanitizedCustomWords : null,
          customTitle: widget.customTitle,
        ),
      ),
    );
    if (shouldPopToRoot == true && mounted) {
      Navigator.pop(context);
    } else if (mounted) {
      setState(() {
        _clampSelectedPairsToSource();
      });
    }
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildSavedSourceNotice(int savedCount, int bankCount) {
    if (_source != WordMatchSource.saved) return const SizedBox.shrink();

    final bool hasZero = savedCount == 0;
    final bool fewerThanFive = savedCount > 0 && savedCount < 5;
    final bool fewerThanRequested = _requestedQuickPairs != null && savedCount < _requestedQuickPairs!;

    if (!hasZero && !fewerThanFive && !fewerThanRequested) {
      return const SizedBox.shrink();
    }

    String message;
    final int? fillTarget = _requestedQuickPairs ?? (fewerThanFive ? 5 : null);

    if (hasZero) {
      message = 'Bạn chưa có từ vựng nào hợp lệ trong Sổ tay. Hãy chuyển sang Kho từ vựng ($bankCount từ có sẵn) hoặc chế độ Kết hợp để bắt đầu ngay!';
    } else if (fewerThanFive) {
      message = 'Bạn hiện có $savedCount từ đã lưu hợp lệ (ít hơn mức chuẩn 5 cặp). ${savedCount >= 2 ? "Bạn vẫn có thể chơi ngay với $savedCount cặp hoặc tự động bù thêm từ Kho từ vựng." : "Cần tối thiểu 2 cặp từ để ghép nối — hãy tự động bù thêm từ Kho từ vựng."}';
    } else {
      message = 'Sổ tay hiện có $savedCount từ hợp lệ (ít hơn $_requestedQuickPairs cặp đã chọn). Số cặp đã được giới hạn tối đa ở mức $savedCount, hoặc bạn có thể tự động bù thêm từ Kho từ vựng.';
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFFD97706)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF92400E),
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (bankCount > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _switchToCombined(targetPairs: fillTarget),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                  label: Text(
                    fillTarget != null ? 'Tự động bù đủ $fillTarget cặp' : 'Tự động bù từ Kho từ vựng',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (hasZero)
                  OutlinedButton(
                    onPressed: () => _switchToBank(targetPairs: fillTarget ?? 10),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF92400E),
                      side: const BorderSide(color: Color(0xFFF59E0B)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text(
                      'Dùng Kho từ vựng',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final savedCount = DictionaryService.instance.getAvailableWordMatchCount(WordMatchSource.saved);
    final bankCount = DictionaryService.instance.getAvailableWordMatchCount(WordMatchSource.bank);
    final combinedCount = DictionaryService.instance.getAvailableWordMatchCount(WordMatchSource.combined);

    final maxPairs = _maxSelectablePairs;
    final int sliderMin = maxPairs >= 5 ? 5 : (maxPairs >= 2 ? 2 : 1);
    final int effectivePairs = maxPairs >= 2 ? _selectedPairs.clamp(sliderMin, maxPairs) : 0;
    final int totalTimeSeconds = effectivePairs >= 2 ? _difficulty.computeTimeLimitSeconds(effectivePairs) : 0;
    final int roundCount = effectivePairs > 0 ? (effectivePairs / 5).ceil() : 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Luyện Nối Từ (Word Match)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.4,
              ),
            ),
            Text(
              'Thiết lập nguồn từ vựng, số cặp và thời gian thử thách',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF059669)),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. NGUỒN TỪ VỰNG
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x06000000),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionTitle(
                                _hasCustomDeck ? '1. Bộ từ vựng đã chọn' : '1. Chọn nguồn từ vựng',
                                Icons.library_books_rounded,
                                const Color(0xFF059669),
                              ),
                              const SizedBox(height: 12),
                              if (_hasCustomDeck) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: const Color(0xFFA7F3D0)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.menu_book_rounded, color: Color(0xFF059669), size: 22),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.customTitle ?? 'Bộ từ vựng chuyên đề',
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF065F46),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${_sanitizedCustomWords.length} từ vựng sẵn sàng luyện tập',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: Color(0xFF047857),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _SourceChip(
                                      label: 'Từ đã lưu ($savedCount)',
                                      icon: Icons.bookmark_rounded,
                                      selected: _source == WordMatchSource.saved,
                                      onTap: () => _onSelectSource(WordMatchSource.saved),
                                    ),
                                    _SourceChip(
                                      label: 'Kho từ vựng ($bankCount)',
                                      icon: Icons.auto_stories_rounded,
                                      selected: _source == WordMatchSource.bank,
                                      onTap: () => _onSelectSource(WordMatchSource.bank),
                                    ),
                                    _SourceChip(
                                      label: 'Kết hợp ($combinedCount)',
                                      icon: Icons.merge_type_rounded,
                                      selected: _source == WordMatchSource.combined,
                                      onTap: () => _onSelectSource(WordMatchSource.combined),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _source == WordMatchSource.saved
                                      ? 'Ôn tập chuyên sâu đúng các từ bạn đã lưu khi đọc báo.'
                                      : _source == WordMatchSource.bank
                                          ? 'Chọn ngẫu nhiên từ kho $bankCount từ vựng chuẩn tích hợp sẵn (hoạt động 100% offline).'
                                          : 'Ưu tiên các từ bạn đã lưu trước và tự động bù phần còn thiếu từ Kho từ vựng.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF64748B),
                                    height: 1.4,
                                  ),
                                ),
                                _buildSavedSourceNotice(savedCount, bankCount),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. SỐ LƯỢNG CẶP TỪ
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x06000000),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildSectionTitle(
                                      '2. Số lượng cặp từ',
                                      Icons.view_module_rounded,
                                      const Color(0xFF4F46E5),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '$effectivePairs cặp',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF4F46E5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _quickPairOptions.map((count) {
                                  final isSelected = effectivePairs == count && _requestedQuickPairs == null;
                                  final isExceeding = maxPairs < count;
                                  return ChoiceChip(
                                    label: Text('$count cặp'),
                                    selected: isSelected,
                                    onSelected: (_) => _onSelectQuickPairs(count),
                                    selectedColor: const Color(0xFF4F46E5),
                                    backgroundColor: const Color(0xFFF1F5F9),
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? Colors.white
                                          : (isExceeding ? const Color(0xFF94A3B8) : const Color(0xFF334155)),
                                    ),
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 12),
                              if (maxPairs > 5) ...[
                                Row(
                                  children: [
                                    const Text(
                                      '5',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                    ),
                                    Expanded(
                                      child: Slider(
                                        value: effectivePairs.toDouble().clamp(5.0, maxPairs.toDouble()),
                                        min: 5,
                                        max: maxPairs.toDouble(),
                                        divisions: maxPairs - 5,
                                        label: '$effectivePairs cặp',
                                        activeColor: const Color(0xFF4F46E5),
                                        inactiveColor: const Color(0xFFE2E8F0),
                                        onChanged: (val) {
                                          setState(() {
                                            _requestedQuickPairs = null;
                                            _selectedPairs = val.round();
                                          });
                                        },
                                      ),
                                    ),
                                    Text(
                                      '$maxPairs',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ] else if (maxPairs >= 2) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Text(
                                    'Nguồn hiện tại có tối đa $maxPairs từ hợp lệ — hệ thống tự động chọn đủ $effectivePairs cặp.',
                                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                  ),
                                ),
                              ],
                              if (roundCount > 0) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Chia thành $roundCount màn chơi tuần tự (tối đa 5 cặp mỗi màn giống Duolingo).',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. ĐỘ KHÓ & GIỚI HẠN THỜI GIAN
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x06000000),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionTitle(
                                '3. Mức độ thời gian',
                                Icons.timer_rounded,
                                const Color(0xFFD97706),
                              ),
                              const SizedBox(height: 12),
                              ...WordMatchDifficulty.values.map((diff) {
                                final isSelected = _difficulty == diff;
                                final previewSec = effectivePairs >= 2 ? diff.computeTimeLimitSeconds(effectivePairs) : 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    onTap: () => setState(() => _difficulty = diff),
                                    borderRadius: BorderRadius.circular(14),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: isSelected ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSelected ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                                          width: isSelected ? 1.6 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                                            size: 20,
                                            color: isSelected ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  diff.labelVi,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: isSelected ? const Color(0xFF065F46) : const Color(0xFF0F172A),
                                                  ),
                                                ),
                                                Text(
                                                  diff.subtitleVi,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: isSelected ? const Color(0xFF059669) : const Color(0xFFE2E8F0),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$previewSec giây',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: isSelected ? Colors.white : const Color(0xFF475569),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFEEF2FF), Color(0xFFECFDF5)],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFC7D2FE)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.schedule_rounded, color: Color(0xFF4F46E5), size: 20),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      child: Text(
                                        'Tổng thời gian giới hạn:',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1E293B),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      effectivePairs >= 2
                                          ? '${formatWordMatchSeconds(totalTimeSeconds)} ($totalTimeSeconds giây)'
                                          : '--:--',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF4F46E5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                // CTA BẮT ĐẦU KIỂM TRA
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: effectivePairs >= 2 ? _startGame : null,
                        icon: const Icon(Icons.play_arrow_rounded, size: 24),
                        label: Text(
                          effectivePairs >= 2
                              ? 'Bắt đầu kiểm tra ($effectivePairs cặp)'
                              : 'Cần tối thiểu 2 cặp từ để bắt đầu',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFCBD5E1),
                          disabledForegroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SourceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? Colors.white : const Color(0xFF059669),
      ),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFF059669),
      backgroundColor: const Color(0xFFF1F5F9),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : const Color(0xFF334155),
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
