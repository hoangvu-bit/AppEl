import 'dart:async';
import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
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
    required this.source,
    required this.pairCount,
    required this.difficulty,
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
      _wrongResetTimer = Timer(const Duration(milliseconds: 350), () {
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Thoát bài kiểm tra?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
        content: const Text(
          'Tiến độ ghép từ của lượt chơi hiện tại sẽ không được lưu lại. Bạn có chắc chắn muốn thoát?',
          style: TextStyle(fontSize: 14, color: Color(0xFF475569), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tiếp tục chơi', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 54,
      leading: IconButton(
        onPressed: _confirmExit,
        icon: const Icon(Icons.close_rounded, color: Color(0xFF475569), size: 24),
        tooltip: 'Thoát',
      ),
      title: Row(
        children: [
          AnimatedScale(
            scale: isLowTime ? 1.06 : 1.0,
            duration: const Duration(milliseconds: 220),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isLowTime ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLowTime ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                  width: isLowTime ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_rounded,
                    size: 16,
                    color: isLowTime ? const Color(0xFFDC2626) : const Color(0xFF475569),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formatWordMatchSeconds(_remainingSeconds),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: isLowTime ? const Color(0xFFDC2626) : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$_score đ',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4F46E5),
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
            color: _isMuted ? const Color(0xFF94A3B8) : const Color(0xFF4F46E5),
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildStatusStrip() {
    final int total = _sessionPool.length;
    final double progress = total == 0 ? 0.0 : (_correctMatches / total).clamp(0.0, 1.0);
    final bool isBlazing = _currentCombo >= 3;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              WordMatchMascot(
                mood: _currentMascotMood,
                size: 46,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$_correctMatches / $total cặp',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isBlazing
                                ? const Color(0xFFEA580C)
                                : const Color(0xFF059669),
                          ),
                        ),
                        Text(
                          'Màn ${_currentRoundIndex + 1}/${_rounds.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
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
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Chạm cặp từ tiếng Anh và nghĩa tiếng Việt tương ứng',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: _currentCombo >= 2 ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: AnimatedScale(
                  scale: _currentCombo >= 2 ? 1.0 : 0.8,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33EA580C),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_fire_department_rounded,
                            size: 14, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          'Combo x$_currentCombo',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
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
              const double spacing = 12.0;
              const double verticalPadding = 28.0;
              final double usableHeight =
                  (constraints.maxHeight - verticalPadding).clamp(240.0, 720.0);
              final double cardHeight =
                  ((usableHeight - spacing * (count - 1)) / math.max(1, count))
                      .clamp(64.0, 92.0);
              final double boardHeight =
                  count * cardHeight + math.max(0, count - 1) * spacing;

              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.08, 0),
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
                                      bottom: i == count - 1 ? 0 : spacing),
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
                          const SizedBox(width: 12),
                          // CỘT PHẢI: NGHĨA TIẾNG VIỆT
                          Expanded(
                            child: Column(
                              children: List.generate(count, (i) {
                                return Padding(
                                  padding: EdgeInsets.only(
                                      bottom: i == count - 1 ? 0 : spacing),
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
          bgColor: Color(0xFFECFDF5),
          borderColor: Color(0xFF6EE7B7),
          textColor: Color(0xFF065F46),
        ),
      );
    }

    if (_didWin && _totalSeconds > 0 && (_remainingSeconds * 2 > _totalSeconds)) {
      badges.add(
        const _EarnedBadge(
          title: '⚡ Tia Chớp',
          subtitle: 'Còn trên 50% tổng thời gian',
          bgColor: Color(0xFFEFF6FF),
          borderColor: Color(0xFF93C5FD),
          textColor: Color(0xFF1E40AF),
        ),
      );
    }

    if (_bestCombo >= 5) {
      badges.add(
        const _EarnedBadge(
          title: '🔥 Bàn Tay Vàng',
          subtitle: 'Đạt chuỗi Combo từ x5 trở lên',
          bgColor: Color(0xFFFFF7ED),
          borderColor: Color(0xFFFDBA74),
          textColor: Color(0xFF9A3412),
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Color(0xFF475569)),
          onPressed: () => Navigator.pop(context, false),
        ),
        title: const Text(
          'Kết Quả Luyện Nối Từ',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // HEADER KẾT QUẢ KÈM LINH VẬT CHIẾN THẮNG
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _didWin
                                ? const [Color(0xFF059669), Color(0xFF10B981)]
                                : const [Color(0xFFEA580C), Color(0xFFDC2626)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: (_didWin
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFDC2626))
                                  .withValues(alpha: 0.25),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: WordMatchMascot(
                                mood: _didWin ? MascotMood.victory : MascotMood.wrong,
                                size: 68,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _didWin ? 'Xuất sắc! Hoàn thành' : 'Hết giờ!',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _didWin
                                  ? 'Bạn đã ghép chính xác toàn bộ $totalPairs cặp từ vựng.'
                                  : 'Bạn đã nối được $_correctMatches/$totalPairs cặp trước khi hết giờ.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.white.withValues(alpha: 0.92),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ĐIỂM SỐ TỔNG ĐẾM TĂNG DẦN + THỐNG KÊ
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: _isTestBinding ? _score.toDouble() : 0.0,
                          end: _score.toDouble(),
                        ),
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOutCubic,
                        builder: (context, val, _) {
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE0E7FF)),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x06000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.stars_rounded,
                                    color: Color(0xFF4F46E5),
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tổng điểm đạt được',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                      Text(
                                        'Tính theo độ dài chuỗi Combo liên tiếp',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${val.round()} điểm',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF4F46E5),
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
                              color: const Color(0xFF059669),
                              label: 'Cặp đã nối',
                              value: '$_correctMatches / $totalPairs',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.timer_rounded,
                              color: const Color(0xFF4F46E5),
                              label: 'Thời gian đã dùng',
                              value: '${formatWordMatchSeconds(elapsed)} ($elapsed giây)',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: _isTestBinding ? accuracy.toDouble() : 0.0,
                                end: accuracy.toDouble(),
                              ),
                              duration: const Duration(milliseconds: 750),
                              curve: Curves.easeOutCubic,
                              builder: (context, val, _) => _StatCard(
                                icon: Icons.track_changes_rounded,
                                color: const Color(0xFF0284C7),
                                label: 'Độ chính xác',
                                value: '${val.round()}%',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: _isTestBinding ? _bestCombo.toDouble() : 0.0,
                                end: _bestCombo.toDouble(),
                              ),
                              duration: const Duration(milliseconds: 750),
                              curve: Curves.easeOutCubic,
                              builder: (context, val, _) => _StatCard(
                                icon: Icons.local_fire_department_rounded,
                                color: const Color(0xFFEA580C),
                                label: 'Combo cao nhất',
                                value: 'x${val.round()}',
                              ),
                            ),
                          ),
                        ],
                      ),

                      // HUY HIỆU THÀNH TÍCH ĐỘNG
                      if (badges.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const Text(
                          'Huy hiệu thành tích',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: badges.map((b) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: b.bgColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: b.borderColor, width: 1.4),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    b.title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: b.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    b.subtitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: b.textColor.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 20),

                      // TỪ CẦN ÔN LẠI
                      const Text(
                        'Từ cần ôn lại',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_wrongWords.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_rounded,
                                  color: Color(0xFF059669), size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _didWin
                                      ? 'Tuyệt vời! Bạn không chọn sai bất kỳ cặp từ nào trong lượt chơi này.'
                                      : 'Bạn không chọn sai cặp nào trước khi hết thời gian.',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF065F46),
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
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      w.word,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    if (hasPos) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEEF2FF),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          w.partOfSpeech.toLowerCase(),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF4F46E5),
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (w.phonetic.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        w.phonetic,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Colors.grey.shade600,
                                          fontFamily: 'Courier',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  w.meaningVi,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF059669),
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _startNewGame,
                          icon: const Icon(Icons.replay_rounded, size: 20),
                          label: const Text(
                            'Chơi lại',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context, false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF4F46E5),
                                side: const BorderSide(color: Color(0xFFC7D2FE)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Đổi cài đặt',
                                  style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF475569),
                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Quay về',
                                  style: TextStyle(fontWeight: FontWeight.w700)),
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
                  Color(0xFF10B981),
                  Color(0xFF4F46E5),
                  Color(0xFFF59E0B),
                  Color(0xFFEF4444),
                  Color(0xFF06B6D4),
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
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: (_isLoading || _loadError != null) ? null : _buildGameAppBar(),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF059669)),
              )
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline_rounded,
                              size: 48, color: Color(0xFFEF4444)),
                          const SizedBox(height: 12),
                          Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15, color: Color(0xFF475569)),
                          ),
                          const SizedBox(height: 16),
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
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      _buildGameBoard(),
                    ],
                  ),
      ),
    );
  }
}

/// Thanh tiến trình bùng cháy khi đạt Combo x3 trở lên với hiệu ứng ánh sáng quét ngang.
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
      height: 11,
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(8),
        boxShadow: widget.isBlazing
            ? const [
                BoxShadow(
                  color: Color(0x4DF97316),
                  blurRadius: 8,
                  offset: Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double targetWidth =
                constraints.maxWidth * widget.progress.clamp(0.0, 1.0);
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                width: targetWidth,
                height: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.isBlazing
                        ? const [
                            Color(0xFFF59E0B),
                            Color(0xFFEA580C),
                            Color(0xFFFACC15),
                          ]
                        : const [
                            Color(0xFF10B981),
                            Color(0xFF059669),
                          ],
                  ),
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
                                        Colors.white.withValues(alpha: 0.55),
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
    _dy = Tween<double>(begin: 18.0, end: -28.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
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
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: widget.event.isCombo
              ? const Color(0xFFFFF7ED)
              : const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: widget.event.isCombo
                ? const Color(0xFFF97316)
                : const Color(0xFF10B981),
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F0F172A),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          widget.event.text,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
            color: widget.event.isCombo
                ? const Color(0xFFEA580C)
                : const Color(0xFF059669),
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
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}
