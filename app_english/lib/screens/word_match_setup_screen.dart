import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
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
    HapticFeedback.selectionClick();
    setState(() {
      _source = newSource;
      _requestedQuickPairs = null;
      _clampSelectedPairsToSource();
    });
  }

  void _onSelectQuickPairs(int target) {
    HapticFeedback.selectionClick();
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
    HapticFeedback.selectionClick();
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
    HapticFeedback.selectionClick();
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
    HapticFeedback.lightImpact();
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

  Widget _buildSectionHeader(String stepLabel, String title, IconData icon) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: AppRadius.control,
            border: Border.all(color: AppColors.accentBorder, width: AppElevation.hairlineWidth),
          ),
          child: Icon(icon, size: 16, color: AppColors.accent),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stepLabel.toUpperCase(),
                style: AppTypography.metaLabel.copyWith(
                  fontSize: 10.5,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
              Text(
                title,
                style: AppTypography.sectionTitle.copyWith(fontSize: 15.5),
              ),
            ],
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
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: AppSpacing.cardPaddingCompact,
      decoration: AppElevation.tonalPanel(
        color: AppColors.warningSoft,
        borderColor: AppColors.warningBorder,
        borderRadius: AppRadius.panel,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  message,
                  style: AppTypography.bodyUi.copyWith(
                    fontSize: 12.5,
                    color: AppColors.inkSecondary,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          if (bankCount > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _switchToCombined(targetPairs: fillTarget),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: Text(
                    fillTarget != null ? 'Tự động bù đủ $fillTarget cặp' : 'Tự động bù từ Kho từ vựng',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.warning,
                    foregroundColor: Colors.white,
                    elevation: AppElevation.none,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
                  ),
                ),
                if (hasZero)
                  OutlinedButton(
                    onPressed: () => _switchToBank(targetPairs: fillTarget ?? 10),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.warning,
                      side: const BorderSide(color: AppColors.warningBorder),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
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
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        leading: Navigator.canPop(context)
            ? const BackButton(color: AppColors.ink)
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Luyện Nối Từ (Word Match)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.cardHeadline.copyWith(fontSize: 17.5),
            ),
            Text(
              'Thiết lập nguồn từ vựng, số cặp và thời gian thử thách',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pageAll,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. NGUỒN TỪ VỰNG (Interactive Visual Selector Cards)
                        Container(
                          width: double.infinity,
                          padding: AppSpacing.cardPadding,
                          decoration: AppElevation.editorialCard(withSubtleLift: true),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionHeader(
                                'Bước 1',
                                _hasCustomDeck ? 'Bộ từ vựng đã chọn' : 'Chọn nguồn từ vựng',
                                Icons.library_books_rounded,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (_hasCustomDeck) ...[
                                Container(
                                  width: double.infinity,
                                  padding: AppSpacing.cardPaddingCompact,
                                  decoration: AppElevation.tonalPanel(
                                    color: AppColors.successSoft,
                                    borderColor: AppColors.successBorder,
                                    borderRadius: AppRadius.panel,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.menu_book_rounded,
                                        color: AppColors.success,
                                        size: 22,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.customTitle ?? 'Bộ từ vựng chuyên đề',
                                              style: AppTypography.cardHeadline.copyWith(
                                                fontSize: 15,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${_sanitizedCustomWords.length} từ vựng sẵn sàng luyện tập',
                                              style: AppTypography.metaLabel.copyWith(
                                                color: AppColors.success,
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
                                _SourceSelectorTile(
                                  title: 'Từ đã lưu ($savedCount)',
                                  description: 'Ôn tập chuyên sâu các từ bạn đã lưu khi đọc báo.',
                                  icon: Icons.bookmark_rounded,
                                  selected: _source == WordMatchSource.saved,
                                  onTap: () => _onSelectSource(WordMatchSource.saved),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _SourceSelectorTile(
                                  title: 'Kho từ vựng ($bankCount)',
                                  description: 'Chọn ngẫu nhiên từ kho từ vựng chuẩn (100% offline).',
                                  icon: Icons.auto_stories_rounded,
                                  selected: _source == WordMatchSource.bank,
                                  onTap: () => _onSelectSource(WordMatchSource.bank),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _SourceSelectorTile(
                                  title: 'Kết hợp ($combinedCount)',
                                  description: 'Ưu tiên từ đã lưu trước và tự động bù phần còn thiếu.',
                                  icon: Icons.merge_type_rounded,
                                  selected: _source == WordMatchSource.combined,
                                  onTap: () => _onSelectSource(WordMatchSource.combined),
                                ),
                                _buildSavedSourceNotice(savedCount, bankCount),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 2. SỐ LƯỢNG CẶP TỪ (Tactile Pill Selectors + Slider)
                        Container(
                          width: double.infinity,
                          padding: AppSpacing.cardPadding,
                          decoration: AppElevation.editorialCard(withSubtleLift: true),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildSectionHeader(
                                      'Bước 2',
                                      'Số lượng cặp từ',
                                      Icons.grid_view_rounded,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentSoft,
                                      borderRadius: AppRadius.fullPill,
                                      border: Border.all(
                                        color: AppColors.accentBorder,
                                        width: AppElevation.hairlineWidth,
                                      ),
                                    ),
                                    child: Text(
                                      '$effectivePairs cặp',
                                      style: AppTypography.tabularNumeric.copyWith(
                                        fontSize: 13,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                children: _quickPairOptions.map((count) {
                                  final isSelected =
                                      effectivePairs == count && _requestedQuickPairs == null;
                                  final isExceeding = maxPairs < count;
                                  return _QuickPairPill(
                                    label: '$count cặp',
                                    selected: isSelected,
                                    muted: isExceeding,
                                    onTap: () => _onSelectQuickPairs(count),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (maxPairs > 5) ...[
                                Row(
                                  children: [
                                    Text(
                                      '5',
                                      style: AppTypography.tabularNumeric.copyWith(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: AppColors.accent,
                                          inactiveTrackColor: AppColors.hairline,
                                          thumbColor: AppColors.accent,
                                          overlayColor: AppColors.accent.withValues(alpha: 0.14),
                                          trackHeight: 4,
                                        ),
                                        child: Slider(
                                          value: effectivePairs.toDouble().clamp(5.0, maxPairs.toDouble()),
                                          min: 5,
                                          max: maxPairs.toDouble(),
                                          divisions: maxPairs - 5,
                                          label: '$effectivePairs cặp',
                                          onChanged: (val) {
                                            setState(() {
                                              _requestedQuickPairs = null;
                                              _selectedPairs = val.round();
                                            });
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$maxPairs',
                                      style: AppTypography.tabularNumeric.copyWith(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (maxPairs >= 2) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: AppElevation.tonalPanel(),
                                  child: Text(
                                    'Nguồn hiện tại có tối đa $maxPairs từ hợp lệ — tự động chọn đủ $effectivePairs cặp.',
                                    style: AppTypography.metaLabel.copyWith(fontSize: 12.5),
                                  ),
                                ),
                              ],
                              if (roundCount > 0) ...[
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  'Chia thành $roundCount màn chơi tuần tự (tối đa 5 cặp mỗi màn).',
                                  style: AppTypography.metaLabel.copyWith(fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 3. ĐỘ KHÓ & GIỚI HẠN THỜI GIAN (Interactive Visual Difficulty Cards)
                        Container(
                          width: double.infinity,
                          padding: AppSpacing.cardPadding,
                          decoration: AppElevation.editorialCard(withSubtleLift: true),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionHeader(
                                'Bước 3',
                                'Mức độ thời gian',
                                Icons.timer_outlined,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              ...WordMatchDifficulty.values.map((diff) {
                                final isSelected = _difficulty == diff;
                                final previewSec = effectivePairs >= 2
                                    ? diff.computeTimeLimitSeconds(effectivePairs)
                                    : 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                                  child: _TactilePressWrapper(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _difficulty = diff);
                                    },
                                    borderRadius: AppRadius.panel,
                                    child: AnimatedContainer(
                                      duration: AppMotion.fast,
                                      curve: AppMotion.tactile,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: AppSpacing.sm,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.accentSoft
                                            : AppColors.paperAlt.withValues(alpha: 0.55),
                                        borderRadius: AppRadius.panel,
                                        border: Border.all(
                                          color: isSelected ? AppColors.accent : AppColors.hairline,
                                          width: isSelected ? 1.5 : AppElevation.hairlineWidth,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          AnimatedContainer(
                                            duration: AppMotion.fast,
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isSelected
                                                  ? AppColors.accent
                                                  : Colors.transparent,
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.accent
                                                    : AppColors.mutedLight,
                                                width: 1.6,
                                              ),
                                            ),
                                            child: isSelected
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 13,
                                                    color: Colors.white,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: AppSpacing.sm),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  diff.labelVi,
                                                  style: AppTypography.labelStrong.copyWith(
                                                    fontSize: 14.5,
                                                    color: isSelected
                                                        ? AppColors.accentHover
                                                        : AppColors.ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 1),
                                                Text(
                                                  diff.subtitleVi,
                                                  style: AppTypography.metaLabel.copyWith(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.xs),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? AppColors.accent
                                                  : AppColors.surface,
                                              borderRadius: AppRadius.control,
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.accent
                                                    : AppColors.hairline,
                                                width: AppElevation.hairlineWidth,
                                              ),
                                            ),
                                            child: Text(
                                              '$previewSec giây',
                                              style: AppTypography.tabularNumeric.copyWith(
                                                fontSize: 12,
                                                color: isSelected
                                                    ? Colors.white
                                                    : AppColors.inkSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(height: AppSpacing.xxs),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: AppElevation.tonalPanel(
                                  color: AppColors.paperAlt,
                                  borderColor: AppColors.hairlineStrong,
                                  borderRadius: AppRadius.panel,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.schedule_rounded,
                                      color: AppColors.accent,
                                      size: 19,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        'Tổng thời gian giới hạn:',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelStrong.copyWith(
                                          fontSize: 13.5,
                                          color: AppColors.inkSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Flexible(
                                      flex: 2,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          effectivePairs >= 2
                                              ? '${formatWordMatchSeconds(totalTimeSeconds)} ($totalTimeSeconds giây)'
                                              : '--:--',
                                          maxLines: 1,
                                          style: AppTypography.tabularNumeric.copyWith(
                                            fontSize: 14.5,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ),
                  ),
                ),

                // FOCUSED PRIMARY CTA BAR
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      top: BorderSide(
                        color: AppColors.hairline,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: effectivePairs >= 2 ? _startGame : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.hairlineStrong,
                          disabledForegroundColor: Colors.white,
                          elevation: AppElevation.none,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.card,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded, size: 22),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                effectivePairs >= 2
                                    ? 'Bắt đầu kiểm tra ($effectivePairs cặp)'
                                    : 'Cần tối thiểu 2 cặp từ để bắt đầu',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                          ],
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

class _TactilePressWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;

  const _TactilePressWrapper({
    required this.child,
    required this.onTap,
    required this.borderRadius,
  });

  @override
  State<_TactilePressWrapper> createState() => _TactilePressWrapperState();
}

class _TactilePressWrapperState extends State<_TactilePressWrapper> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    return AnimatedScale(
      scale: enabled && _pressed ? 0.98 : 1.0,
      duration: AppMotion.micro,
      curve: AppMotion.tactile,
      child: Material(
        color: Colors.transparent,
        borderRadius: widget.borderRadius,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: enabled
              ? (val) {
                  if (mounted) setState(() => _pressed = val);
                }
              : null,
          borderRadius: widget.borderRadius,
          child: widget.child,
        ),
      ),
    );
  }
}

class _SourceSelectorTile extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SourceSelectorTile({
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _TactilePressWrapper(
      onTap: onTap,
      borderRadius: AppRadius.panel,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.tactile,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accentSoft
              : AppColors.paperAlt.withValues(alpha: 0.55),
          borderRadius: AppRadius.panel,
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.hairline,
            width: selected ? 1.5 : AppElevation.hairlineWidth,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: AppMotion.fast,
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? AppColors.accent : AppColors.surface,
                borderRadius: AppRadius.control,
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.hairline,
                  width: AppElevation.hairlineWidth,
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : AppColors.accent,
              ),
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
                    style: AppTypography.labelStrong.copyWith(
                      fontSize: 14,
                      color: selected ? AppColors.accentHover : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metaLabel.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: selected ? AppColors.accent : AppColors.mutedLight,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPairPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool muted;
  final VoidCallback onTap;

  const _QuickPairPill({
    required this.label,
    required this.selected,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _TactilePressWrapper(
      onTap: onTap,
      borderRadius: AppRadius.fullPill,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.tactile,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.paperAlt,
          borderRadius: AppRadius.fullPill,
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.hairline,
            width: AppElevation.hairlineWidth,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.tabularNumeric.copyWith(
            fontSize: 13,
            color: selected
                ? Colors.white
                : (muted ? AppColors.mutedLight : AppColors.inkSecondary),
          ),
        ),
      ),
    );
  }
}
