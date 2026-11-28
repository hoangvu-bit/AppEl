import 'dart:async';
import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/word_match_card.dart';
import '../widgets/word_match_mascot.dart';

class WordMatchGameScreen extends StatefulWidget {
  final WordMatchSource source;
  final int pairCount;
  final WordMatchDifficulty difficulty;
  final List<WordDefinition>? customWords;
  final String? customTitle;

  const WordMatchGameScreen({
    super.key,
    this.source = WordMatchSource.combined,
    this.pairCount = 10,
    this.difficulty = WordMatchDifficulty.standard,
    this.customWords,
    this.customTitle,
  });

  @override
  State<WordMatchGameScreen> createState() => _WordMatchGameScreenState();
}

class _WordMatchGameScreenState extends State<WordMatchGameScreen> {
  final math.Random _random = math.Random();
  late final ConfettiController _confettiController;
  FlutterTts? _flutterTts;
  bool _isMuted = false;

  bool _isLoading = true;
  String? _loadError;

  List<WordDefinition> _sessionPool = [];
  List<List<WordDefinition>> _rounds = [];
  int _currentRoundIndex = 0;

  List<WordDefinition> _leftItems = [];
  List<WordDefinition> _rightItems = [];

  int? _selectedLeftIndex;
  int? _selectedRightIndex;

  final Set<int> _matchedLeftIndices = {};
  final Set<int> _matchedRightIndices = {};
  final Set<int> _fadingLeftIndices = {};
  final Set<int> _fadingRightIndices = {};

  int? _wrongLeftIndex;
  int? _wrongRightIndex;

  bool _isTransitioningRound = false;
  bool _isMascotWrong = false;

  int _score = 0;
  int _correctMatches = 0;
  int _totalAttempts = 0;
  int _currentCombo = 0;
  int _bestCombo = 0;
  final List<WordDefinition> _wrongWords = [];

  final List<_FloatingComboEvent> _floatingPopups = [];
  int _popupIdCounter = 0;

  int _totalSeconds = 0;
  int _remainingSeconds = 0;
  Timer? _timer;
  Timer? _wrongResetTimer;
  Timer? _mascotWrongTimer;
  Timer? _roundTransitionTimer;
  final List<Timer> _fadeTimers = [];

  bool _isFinished = false;
  bool _didWin = false;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _initTts();
    _startNewGame();
  }

  Future<void> _initTts() async {
    if (_isTestBinding) return;
    try {
      final tts = FlutterTts();
      _flutterTts = tts;
      await tts.setLanguage('en-US');
      await tts.setSpeechRate(0.48);
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);
    } catch (_) {
      _flutterTts = null;
    }
  }

  Future<void> _speakWord(String word) async {
    if (_isMuted || _isTestBinding || _flutterTts == null) return;
    final clean = word.trim();
    if (clean.isEmpty) return;
    try {
      await _flutterTts?.stop();
      await _flutterTts?.speak(clean);
    } catch (_) {}
  }

  void _toggleMute() {
    HapticFeedback.selectionClick();
    setState(() {
      _isMuted = !_isMuted;
    });
    if (_isMuted) {
      try {
        _flutterTts?.stop();
      } catch (_) {}
    }
  }

  void _cancelTransientTimers() {
    _wrongResetTimer?.cancel();
    _wrongResetTimer = null;
    _mascotWrongTimer?.cancel();
    _mascotWrongTimer = null;
    _roundTransitionTimer?.cancel();
    _roundTransitionTimer = null;
    for (final t in _fadeTimers) {
      t.cancel();
    }
    _fadeTimers.clear();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cancelTransientTimers();
    _confettiController.dispose();
    try {
      _flutterTts?.stop();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _startNewGame() async {
    _timer?.cancel();
    _cancelTransientTimers();
    _confettiController.stop();
    setState(() {
      _isLoading = true;
      _loadError = null;
      _isFinished = false;
      _didWin = false;
      _floatingPopups.clear();
      _isMascotWrong = false;
    });

    final pool = await DictionaryService.instance.buildWordMatchPool(
      source: widget.source,
      pairCount: widget.pairCount,
      customWords: widget.customWords,
    );

    if (!mounted) return;

    if (pool.length < 2) {
      setState(() {
        _isLoading = false;
        _loadError = 'Không đủ từ vựng hợp lệ để tạo màn chơi nối từ.';
      });
      return;
    }

    final rounds = DictionaryService.instance.partitionWordMatchRounds(pool, maxPerRound: 5);
    final totalSecs = widget.difficulty.computeTimeLimitSeconds(pool.length);

    setState(() {
      _sessionPool = pool;
      _rounds = rounds;
      _score = 0;
      _correctMatches = 0;
      _totalAttempts = 0;
      _currentCombo = 0;
      _bestCombo = 0;
      _wrongWords.clear();
      _totalSeconds = totalSecs;
      _remainingSeconds = totalSecs;
      _setupRound(0);
      _isLoading = false;
    });

    _startTimer();
  }

  void _setupRound(int roundIndex) {
    _cancelTransientTimers();
    final roundWords = _rounds[roundIndex];
    _currentRoundIndex = roundIndex;
    _leftItems = List<WordDefinition>.from(roundWords)..shuffle(_random);
    _rightItems = List<WordDefinition>.from(roundWords)..shuffle(_random);

    _selectedLeftIndex = null;
    _selectedRightIndex = null;
    _matchedLeftIndices.clear();
    _matchedRightIndices.clear();
    _fadingLeftIndices.clear();
    _fadingRightIndices.clear();
    _wrongLeftIndex = null;
    _wrongRightIndex = null;
    _isMascotWrong = false;
    _isTransitioningRound = false;
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _isFinished) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _cancelTransientTimers();
        _finishSession(didWin: false);
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void _finishSession({required bool didWin}) {
    final int accuracy =
        _totalAttempts == 0 ? 0 : ((_correctMatches / _totalAttempts) * 100).round();

    setState(() {
      if (!didWin) {
        _remainingSeconds = 0;
      }
      _isFinished = true;
      _didWin = didWin;
      _isTransitioningRound = false;
      _isMascotWrong = false;
    });

    if (accuracy >= 80 && _correctMatches > 0) {
      _confettiController.play();
    }
  }

  void _onTapLeft(int index) {
    if (_isFinished || _isTransitioningRound || _matchedLeftIndices.contains(index)) return;

    setState(() {
      // Hủy hiệu ứng rung sai cũ ngay nếu người chơi chạm nhanh sang cặp mới.
      if (_wrongLeftIndex != null || _wrongRightIndex != null) {
        _wrongResetTimer?.cancel();
        _wrongLeftIndex = null;
        _wrongRightIndex = null;
      }

      if (_selectedLeftIndex == index) {
        _selectedLeftIndex = null;
        return;
      }

      _selectedLeftIndex = index;
      HapticFeedback.lightImpact();
      _speakWord(_leftItems[index].word);

      if (_selectedRightIndex != null) {
        _evaluatePair(index, _selectedRightIndex!);
      }
    });
  }

  void _onTapRight(int index) {
    if (_isFinished || _isTransitioningRound || _matchedRightIndices.contains(index)) return;

    setState(() {
      if (_wrongLeftIndex != null || _wrongRightIndex != null) {
        _wrongResetTimer?.cancel();
        _wrongLeftIndex = null;
        _wrongRightIndex = null;
      }

      if (_selectedRightIndex == index) {
        _selectedRightIndex = null;
        return;
      }

      _selectedRightIndex = index;
      HapticFeedback.lightImpact();

      if (_selectedLeftIndex != null) {
        _evaluatePair(_selectedLeftIndex!, index);
      }
    });
  }

  void _spawnFloatingPopup({required int combo, required int pointsEarned}) {
    final int id = ++_popupIdCounter;
    final String label = combo >= 2 ? '🔥 Combo x$combo! +$pointsEarned' : '+$pointsEarned';
    _floatingPopups.add(
      _FloatingComboEvent(
        id: id,
        text: label,
        isCombo: combo >= 2,
      ),
    );
  }

  void _evaluatePair(int leftIdx, int rightIdx) {
    final leftWord = _leftItems[leftIdx];
    final rightWord = _rightItems[rightIdx];

    _selectedLeftIndex = null;
    _selectedRightIndex = null;
    _totalAttempts++;

    final bool isMatch = leftWord.word.toLowerCase() == rightWord.word.toLowerCase() ||
        leftWord.meaningVi.trim().toLowerCase() == rightWord.meaningVi.trim().toLowerCase();

    if (isMatch) {
      HapticFeedback.mediumImpact();
      _correctMatches++;
      _currentCombo++;
      if (_currentCombo > _bestCombo) {
        _bestCombo = _currentCombo;
      }
      final int pointsEarned = 10 * _currentCombo;
      _score += pointsEarned;
      _isMascotWrong = false;
      _mascotWrongTimer?.cancel();
      _spawnFloatingPopup(combo: _currentCombo, pointsEarned: pointsEarned);

      _matchedLeftIndices.add(leftIdx);
      _matchedRightIndices.add(rightIdx);

      final int capturedRound = _currentRoundIndex;
      late final Timer fadeTimer;
      fadeTimer = Timer(const Duration(milliseconds: 160), () {
        _fadeTimers.remove(fadeTimer);
        if (!mounted || _isFinished || _currentRoundIndex != capturedRound) return;
        setState(() {
          _fadingLeftIndices.add(leftIdx);
          _fadingRightIndices.add(rightIdx);
        });
      });
      _fadeTimers.add(fadeTimer);

      if (_matchedLeftIndices.length == _leftItems.length) {
        _isTransitioningRound = true;
        final bool isFinalRound = _currentRoundIndex >= _rounds.length - 1;

        if (isFinalRound) {
          // Chốt ngay bộ đếm thời gian tại thời điểm khớp xong cặp cuối cùng.
          _timer?.cancel();
          _roundTransitionTimer?.cancel();
          _roundTransitionTimer = Timer(const Duration(milliseconds: 420), () {
            if (!mounted) return;
            _cancelTransientTimers();
            _finishSession(didWin: true);
          });
        } else {
          _roundTransitionTimer?.cancel();
          _roundTransitionTimer = Timer(const Duration(milliseconds: 420), () {
            if (!mounted || _isFinished) return;
            setState(() {
              _setupRound(_currentRoundIndex + 1);
            });
          });
        }
      }
    } else {
      HapticFeedback.heavyImpact();
      _currentCombo = 0;
      if (!_wrongWords.any((w) => w.word.toLowerCase() == leftWord.word.toLowerCase())) {
        _wrongWords.add(leftWord);
      }

      _wrongLeftIndex = leftIdx;
      _wrongRightIndex = rightIdx;
      _isMascotWrong = true;

      _wrongResetTimer?.cancel();
      _wrongResetTimer = Timer(AppMotion.feedbackShake, () {
        if (mounted && !_isFinished) {
          setState(() {
            _wrongLeftIndex = null;
            _wrongRightIndex = null;
          });
        }
      });

      _mascotWrongTimer?.cancel();
      _mascotWrongTimer = Timer(const Duration(milliseconds: 800), () {
        if (mounted && !_isFinished) {
          setState(() {
            _isMascotWrong = false;
          });
        }
      });
    }
  }

  Future<void> _confirmExit() async {
    if (_isFinished || _isLoading || _loadError != null) {
      Navigator.pop(context, false);
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.featureCard,
          side: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
        title: Row(
          children: [
            const Icon(Icons.logout_rounded, color: AppColors.error, size: 22),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Thoát bài kiểm tra?',
                style: AppTypography.cardHeadline.copyWith(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Text(
          'Tiến độ ghép từ của lượt chơi hiện tại sẽ không được lưu lại. Bạn có chắc chắn muốn thoát?',
          style: AppTypography.bodyUi,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Tiếp tục chơi',
              style: AppTypography.labelStrong.copyWith(color: AppColors.accent),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: AppElevation.none,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.panel),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Thoát', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (shouldExit == true && mounted) {
      _timer?.cancel();
      Navigator.pop(context, false);
    }
  }

  MascotMood get _currentMascotMood {
    if (_isMascotWrong) return MascotMood.wrong;
    if (_remainingSeconds < 10) return MascotMood.urgent;
    if (_currentCombo >= 3) return MascotMood.combo;
    return MascotMood.idle;
  }

  PreferredSizeWidget _buildGameAppBar() {
    final bool isLowTime = _remainingSeconds < 10;

    return AppBar(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.none,
      scrolledUnderElevation: AppElevation.none,
      toolbarHeight: 54,
      leading: IconButton(
        onPressed: _confirmExit,
        icon: const Icon(Icons.close_rounded, color: AppColors.inkSecondary, size: 22),
        tooltip: 'Thoát',
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: isLowTime ? 1.05 : 1.0,
            duration: AppMotion.fast,
            curve: AppMotion.tactile,
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isLowTime ? AppColors.errorSoft : AppColors.paperAlt,
                borderRadius: AppRadius.fullPill,
                border: Border.all(
                  color: isLowTime ? AppColors.error : AppColors.hairline,
                  width: isLowTime ? 1.4 : AppElevation.hairlineWidth,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 15,
                    color: isLowTime ? AppColors.error : AppColors.inkSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    formatWordMatchSeconds(_remainingSeconds),
                    style: AppTypography.tabularNumeric.copyWith(
                      fontSize: 13.5,
                      color: isLowTime ? AppColors.error : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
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
              '$_score đ',
              style: AppTypography.tabularNumeric.copyWith(
                fontSize: 13,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          key: const ValueKey('tts_mute_button'),
          onPressed: _toggleMute,
          tooltip: _isMuted ? 'Bật phát âm' : 'Tắt phát âm',
          icon: Icon(
            _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            size: 22,
            color: _isMuted ? AppColors.mutedLight : AppColors.accent,
          ),
        ),
        const SizedBox(width: AppSpacing.xxs),
      ],
    );
  }

  Widget _buildStatusStrip() {
    final int total = _sessionPool.length;
    final double progress = total == 0 ? 0.0 : (_correctMatches / total).clamp(0.0, 1.0);
    final bool isBlazing = _currentCombo >= 3;

    return Container(
      color: AppColors.paper,
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 2, AppSpacing.md, AppSpacing.sm),
      child: Column(
        children: [
          Row(
            children: [
              WordMatchMascot(
                mood: _currentMascotMood,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$_correctMatches / $total cặp',
                          style: AppTypography.tabularNumeric.copyWith(
                            fontSize: 12.5,
                            color: isBlazing ? AppColors.warning : AppColors.accent,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_currentCombo >= 2) ...[
                              AnimatedScale(
                                scale: 1.0,
                                duration: AppMotion.fast,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningSoft,
                                    borderRadius: AppRadius.fullPill,
                                    border: Border.all(
                                      color: AppColors.warningBorder,
                                      width: AppElevation.hairlineWidth,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.local_fire_department_rounded,
                                        size: 13,
                                        color: AppColors.warning,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        'Combo x$_currentCombo',
                                        style: AppTypography.tabularNumeric.copyWith(
                                          fontSize: 11,
                                          color: AppColors.warning,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                            Text(
                              'Màn ${_currentRoundIndex + 1}/${_rounds.length}',
                              style: AppTypography.metaLabel.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _BlazingProgressBar(
                      progress: progress,
                      isBlazing: isBlazing,
                      isTestBinding: _isTestBinding,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGameBoard() {
    return Expanded(
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final int count = _leftItems.length;
              const double spacing = AppSpacing.sm;
              const double verticalPadding = AppSpacing.lg;
              final double usableHeight =
                  (constraints.maxHeight - verticalPadding).clamp(240.0, 720.0);
              final double cardHeight =
                  ((usableHeight - spacing * (count - 1)) / math.max(1, count))
                      .clamp(64.0, 92.0);
              final double boardHeight =
                  count * cardHeight + math.max(0, count - 1) * spacing;

              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: AnimatedSwitcher(
                    duration: AppMotion.normal,
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: AppMotion.exit,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: SizedBox(
                      key: ValueKey<int>(_currentRoundIndex),
                      height: boardHeight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // CỘT TRÁI: TỪ TIẾNG ANH
                          Expanded(
                            child: Column(
                              children: List.generate(count, (i) {
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: i == count - 1 ? 0 : spacing,
                                  ),
                                  child: SizedBox(
                                    height: cardHeight,
                                    child: WordMatchCard(
                                      wordDef: _leftItems[i],
                                      isEnglishSide: true,
                                      isSelected: _selectedLeftIndex == i,
                                      isMatched: _matchedLeftIndices.contains(i),
                                      isFadingOut: _fadingLeftIndices.contains(i),
                                      isWrong: _wrongLeftIndex == i,
                                      onTap: () => _onTapLeft(i),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // CỘT PHẢI: NGHĨA TIẾNG VIỆT
                          Expanded(
                            child: Column(
                              children: List.generate(count, (i) {
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: i == count - 1 ? 0 : spacing,
                                  ),
                                  child: SizedBox(
                                    height: cardHeight,
                                    child: WordMatchCard(
                                      wordDef: _rightItems[i],
                                      isEnglishSide: false,
                                      isSelected: _selectedRightIndex == i,
                                      isMatched: _matchedRightIndices.contains(i),
                                      isFadingOut: _fadingRightIndices.contains(i),
                                      isWrong: _wrongRightIndex == i,
                                      onTap: () => _onTapRight(i),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // LỚP HIỂN THỊ CHỮ COMBO / ĐIỂM BAY LÊN KHÔNG GÂY DỊCH BỐ CỤC
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                alignment: Alignment.topCenter,
                children: _floatingPopups
                    .map(
                      (popup) => _FloatingComboBanner(
                        key: ValueKey<int>(popup.id),
                        event: popup,
                        onComplete: () {
                          if (!mounted) return;
                          setState(() {
                            _floatingPopups.removeWhere((p) => p.id == popup.id);
                          });
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_EarnedBadge> _computeEarnedBadges(int totalPairs) {
    final List<_EarnedBadge> badges = [];

    if (_didWin &&
        _correctMatches == totalPairs &&
        _wrongWords.isEmpty &&
        _totalAttempts == _correctMatches) {
      badges.add(
        const _EarnedBadge(
          title: '🛡️ Không Tì Vết',
          subtitle: 'Đúng 100% không sai cặp nào',
          bgColor: AppColors.successSoft,
          borderColor: AppColors.successBorder,
          textColor: AppColors.success,
        ),
      );
    }

    if (_didWin && _totalSeconds > 0 && (_remainingSeconds * 2 > _totalSeconds)) {
      badges.add(
        const _EarnedBadge(
          title: '⚡ Tia Chớp',
          subtitle: 'Còn trên 50% tổng thời gian',
          bgColor: AppColors.accentSoft,
          borderColor: AppColors.accentBorder,
          textColor: AppColors.accentHover,
        ),
      );
    }

    if (_bestCombo >= 5) {
      badges.add(
        const _EarnedBadge(
          title: '🔥 Bàn Tay Vàng',
          subtitle: 'Đạt chuỗi Combo từ x5 trở lên',
          bgColor: AppColors.warningSoft,
          borderColor: AppColors.warningBorder,
          textColor: AppColors.warning,
        ),
      );
    }

    return badges;
  }

  Widget _buildResultView() {
    final int totalPairs = _sessionPool.length;
    final int elapsed = (_totalSeconds - _remainingSeconds).clamp(0, _totalSeconds);
    final int accuracy =
        _totalAttempts == 0 ? 0 : ((_correctMatches / _totalAttempts) * 100).round();
    final List<_EarnedBadge> badges = _computeEarnedBadges(totalPairs);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppColors.inkSecondary),
          onPressed: () => Navigator.pop(context, false),
        ),
        title: Text(
          'Kết Quả Luyện Nối Từ',
          style: AppTypography.cardHeadline.copyWith(fontSize: 18),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: AppSpacing.pageAll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // HEADER KẾT QUẢ KÈM LINH VẬT
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: _didWin ? AppColors.successSoft : AppColors.errorSoft,
                          borderRadius: AppRadius.featureCard,
                          border: Border.all(
                            color: _didWin ? AppColors.successBorder : AppColors.errorBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          children: [
                            _didWin
                                ? SizedBox(
                                    width: 164,
                                    height: 116,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 96,
                                          height: 96,
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.successBorder,
                                              width: AppElevation.hairlineWidth,
                                            ),
                                            boxShadow: AppElevation.subtleAmbient,
                                          ),
                                        ),
                                        const Positioned(
                                          left: 12,
                                          top: 14,
                                          child: Icon(
                                            Icons.auto_awesome_rounded,
                                            size: 16,
                                            color: AppColors.mascotTerracotta,
                                          ),
                                        ),
                                        const Positioned(
                                          right: 10,
                                          top: 18,
                                          child: Icon(
                                            Icons.auto_awesome_rounded,
                                            size: 13,
                                            color: AppColors.mascotHighlighter,
                                          ),
                                        ),
                                        const Positioned(
                                          left: 20,
                                          bottom: 14,
                                          child: Icon(
                                            Icons.star_rounded,
                                            size: 12,
                                            color: AppColors.mascotHighlighter,
                                          ),
                                        ),
                                        const Positioned(
                                          right: 16,
                                          bottom: 12,
                                          child: Icon(
                                            Icons.star_rounded,
                                            size: 14,
                                            color: AppColors.mascotTerracotta,
                                          ),
                                        ),
                                        const MascotWidget(
                                          key: ValueKey('word_match_result_scoop_celebrate'),
                                          pose: ScoopPose.celebrate,
                                          mode: MascotMotionMode.float,
                                          size: 108,
                                          floatAmplitude: 5.0,
                                          animateEntrance: true,
                                          semanticLabel: 'Scoop nhảy ăn mừng chiến thắng',
                                        ),
                                      ],
                                    ),
                                  )
                                : Container(
                                    width: 104,
                                    height: 104,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.errorBorder,
                                        width: AppElevation.hairlineWidth,
                                      ),
                                    ),
                                    child: const MascotWidget(
                                      key: ValueKey('word_match_result_scoop_idle'),
                                      pose: ScoopPose.idle,
                                      mode: MascotMotionMode.float,
                                      size: 92,
                                      floatAmplitude: 4.0,
                                      animateEntrance: true,
                                      semanticLabel: 'Scoop khích lệ tiếp tục luyện tập',
                                    ),
                                  ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _didWin ? 'Xuất sắc! Hoàn thành' : 'Hết giờ!',
                              style: AppTypography.readerHeadline.copyWith(
                                fontSize: 22,
                                color: _didWin ? AppColors.success : AppColors.error,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _didWin
                                  ? 'Bạn đã ghép chính xác toàn bộ $totalPairs cặp từ vựng.'
                                  : 'Bạn đã nối được $_correctMatches/$totalPairs cặp trước khi hết giờ.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyUi.copyWith(
                                fontSize: 13.5,
                                color: AppColors.inkSecondary,
                              ),
                            ),
                            if (widget.customTitle != null && widget.customTitle!.trim().isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.surface.withValues(alpha: 0.9),
                                  borderRadius: AppRadius.fullPill,
                                  border: Border.all(color: AppColors.hairline),
                                ),
                                child: Text(
                                  widget.customTitle!.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.metaLabel.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ĐIỂM SỐ TỔNG ĐẾM TĂNG DẦN
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: _isTestBinding ? _score.toDouble() : 0.0,
                          end: _score.toDouble(),
                        ),
                        duration: const Duration(milliseconds: 800),
                        curve: AppMotion.enter,
                        builder: (context, val, _) {
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 14,
                            ),
                            decoration: AppElevation.editorialCard(
                              borderColor: AppColors.accentBorder,
                              withSubtleLift: true,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentSoft,
                                    borderRadius: AppRadius.panel,
                                  ),
                                  child: const Icon(
                                    Icons.stars_rounded,
                                    color: AppColors.accent,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tổng điểm đạt được',
                                        style: AppTypography.labelStrong.copyWith(fontSize: 13.5),
                                      ),
                                      Text(
                                        'Tính theo độ dài chuỗi Combo liên tiếp',
                                        style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${val.round()} điểm',
                                  style: AppTypography.tabularNumeric.copyWith(
                                    fontSize: 19,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.check_circle_rounded,
                              color: AppColors.success,
                              label: 'Cặp đã nối',
                              value: '$_correctMatches / $totalPairs',
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.timer_outlined,
                              color: AppColors.accent,
                              label: 'Thời gian đã dùng',
                              value: '${formatWordMatchSeconds(elapsed)} ($elapsed giây)',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: _isTestBinding ? accuracy.toDouble() : 0.0,
                                end: accuracy.toDouble(),
                              ),
                              duration: const Duration(milliseconds: 750),
                              curve: AppMotion.enter,
                              builder: (context, val, _) => _StatCard(
                                icon: Icons.track_changes_rounded,
                                color: AppColors.categoryScience,
                                label: 'Độ chính xác',
                                value: '${val.round()}%',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: _isTestBinding ? _bestCombo.toDouble() : 0.0,
                                end: _bestCombo.toDouble(),
                              ),
                              duration: const Duration(milliseconds: 750),
                              curve: AppMotion.enter,
                              builder: (context, val, _) => _StatCard(
                                icon: Icons.local_fire_department_rounded,
                                color: AppColors.warning,
                                label: 'Combo cao nhất',
                                value: 'x${val.round()}',
                              ),
                            ),
                          ),
                        ],
                      ),

                      // HUY HIỆU THÀNH TÍCH ĐỘNG
                      if (badges.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Huy hiệu thành tích',
                          style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: badges.map((b) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 10,
                              ),
                              decoration: AppElevation.tonalPanel(
                                color: b.bgColor,
                                borderColor: b.borderColor,
                                borderRadius: AppRadius.panel,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    b.title,
                                    style: AppTypography.labelStrong.copyWith(
                                      fontSize: 13.5,
                                      color: b.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    b.subtitle,
                                    style: AppTypography.metaLabel.copyWith(
                                      fontSize: 11.5,
                                      color: b.textColor.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      // TỪ CẦN ÔN LẠI
                      Text(
                        'Từ cần ôn lại',
                        style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (_wrongWords.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: AppSpacing.cardPadding,
                          decoration: AppElevation.tonalPanel(
                            color: AppColors.successSoft,
                            borderColor: AppColors.successBorder,
                            borderRadius: AppRadius.card,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: AppColors.success,
                                size: 22,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  _didWin
                                      ? 'Tuyệt vời! Bạn không chọn sai bất kỳ cặp từ nào trong lượt chơi này.'
                                      : 'Bạn không chọn sai cặp nào trước khi hết thời gian.',
                                  style: AppTypography.bodyUi.copyWith(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ..._wrongWords.map((w) {
                          final bool hasPos = w.partOfSpeech.trim().isNotEmpty &&
                              w.partOfSpeech.trim().toLowerCase() != 'word';
                          return Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                            padding: const EdgeInsets.all(14),
                            decoration: AppElevation.editorialCard(
                              borderColor: AppColors.errorBorder,
                              borderRadius: AppRadius.panel,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xxs,
                                  children: [
                                    Text(
                                      w.word,
                                      style: AppTypography.cardHeadline.copyWith(fontSize: 16.5),
                                    ),
                                    if (hasPos)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.accentSoft,
                                          borderRadius: AppRadius.control,
                                        ),
                                        child: Text(
                                          w.partOfSpeech.toLowerCase(),
                                          style: AppTypography.metaLabel.copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      ),
                                    if (w.phonetic.isNotEmpty)
                                      Text(
                                        w.phonetic,
                                        style: AppTypography.phonetic.copyWith(
                                          fontSize: 12.5,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  w.meaningVi,
                                  style: AppTypography.bodyUi.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),

              // CÁC NÚT HÀNH ĐỘNG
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _startNewGame,
                          icon: const Icon(Icons.replay_rounded, size: 20),
                          label: const Text(
                            'Chơi lại',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.white,
                            elevation: AppElevation.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.card,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context, false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.accent,
                                side: const BorderSide(color: AppColors.accentBorder),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.panel,
                                ),
                              ),
                              child: const Text(
                                'Đổi cài đặt',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.inkSecondary,
                                side: const BorderSide(color: AppColors.hairlineStrong),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.panel,
                                ),
                              ),
                              child: const Text(
                                'Quay về',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // PHÁO GIẤY CHÚC MỪNG KHI ĐẠT ĐỘ CHÍNH XÁC >= 80%
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                emissionFrequency: 0.06,
                numberOfParticles: 24,
                maxBlastForce: 22,
                minBlastForce: 8,
                gravity: 0.25,
                colors: const [
                  AppColors.success,
                  AppColors.accent,
                  AppColors.warning,
                  AppColors.error,
                  AppColors.categoryScience,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isFinished) {
      return _buildResultView();
    }

    return PopScope(
      canPop: _isFinished || _isLoading || _loadError != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmExit();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.paper,
        appBar: (_isLoading || _loadError != null) ? null : _buildGameAppBar(),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              )
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 48,
                            color: AppColors.error,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyUi,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Quay về'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      _buildStatusStrip(),
                      const Divider(height: 1, color: AppColors.hairline),
                      _buildGameBoard(),
                    ],
                  ),
      ),
    );
  }
}

/// Thanh tiến trình tinh gọn chuyển sắc ấm khi đạt Combo x3 trở lên.
class _BlazingProgressBar extends StatefulWidget {
  final double progress;
  final bool isBlazing;
  final bool isTestBinding;

  const _BlazingProgressBar({
    required this.progress,
    required this.isBlazing,
    required this.isTestBinding,
  });

  @override
  State<_BlazingProgressBar> createState() => _BlazingProgressBarState();
}

class _BlazingProgressBarState extends State<_BlazingProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _updateAnimation();
  }

  void _updateAnimation() {
    if (widget.isBlazing) {
      if (widget.isTestBinding) {
        _shimmerController.forward(from: 0.0);
      } else if (!_shimmerController.isAnimating) {
        _shimmerController.repeat();
      }
    } else {
      _shimmerController.stop();
      _shimmerController.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant _BlazingProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isBlazing != widget.isBlazing) {
      _updateAnimation();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 7,
      decoration: BoxDecoration(
        color: AppColors.hairline,
        borderRadius: AppRadius.fullPill,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.fullPill,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double targetWidth =
                constraints.maxWidth * widget.progress.clamp(0.0, 1.0);
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.tactile,
                width: targetWidth,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: widget.isBlazing ? AppColors.warning : AppColors.accent,
                ),
                child: widget.isBlazing
                    ? AnimatedBuilder(
                        animation: _shimmerController,
                        builder: (context, _) {
                          final double dx =
                              (_shimmerController.value * 2.0 - 1.0) * targetWidth;
                          return Stack(
                            children: [
                              Positioned(
                                left: dx,
                                top: 0,
                                bottom: 0,
                                width: math.max(24.0, targetWidth * 0.35),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.white.withValues(alpha: 0.0),
                                        Colors.white.withValues(alpha: 0.5),
                                        Colors.white.withValues(alpha: 0.0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    : null,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FloatingComboEvent {
  final int id;
  final String text;
  final bool isCombo;

  const _FloatingComboEvent({
    required this.id,
    required this.text,
    required this.isCombo,
  });
}

class _FloatingComboBanner extends StatefulWidget {
  final _FloatingComboEvent event;
  final VoidCallback onComplete;

  const _FloatingComboBanner({
    super.key,
    required this.event,
    required this.onComplete,
  });

  @override
  State<_FloatingComboBanner> createState() => _FloatingComboBannerState();
}

class _FloatingComboBannerState extends State<_FloatingComboBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _dy;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _dy = Tween<double>(begin: 16.0, end: -24.0)
        .animate(CurvedAnimation(parent: _controller, curve: AppMotion.enter));
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 18),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 42),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 40),
    ]).animate(_controller);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0.0, _dy.value),
          child: Opacity(
            opacity: _opacity.value,
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: widget.event.isCombo ? AppColors.warningSoft : AppColors.successSoft,
          borderRadius: AppRadius.fullPill,
          border: Border.all(
            color: widget.event.isCombo ? AppColors.warning : AppColors.success,
            width: 1.4,
          ),
          boxShadow: AppElevation.subtleAmbient,
        ),
        child: Text(
          widget.event.text,
          style: AppTypography.tabularNumeric.copyWith(
            fontSize: 13.5,
            color: widget.event.isCombo ? AppColors.warning : AppColors.success,
          ),
        ),
      ),
    );
  }
}

class _EarnedBadge {
  final String title;
  final String subtitle;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;

  const _EarnedBadge({
    required this.title,
    required this.subtitle,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
  });
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppElevation.editorialCard(withSubtleLift: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.metaLabel.copyWith(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabularNumeric.copyWith(
              fontSize: 16.5,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
