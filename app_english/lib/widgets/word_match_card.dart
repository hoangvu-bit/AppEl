import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';

/// Thẻ từ vựng kiểu phím bấm 3D (Duolingo-style) hỗ trợ hiệu ứng nhấn lún,
/// pop phóng to + pháo tia sáng khi khớp đúng, rung ngang khi sai và mờ dần.
class WordMatchCard extends StatefulWidget {
  final WordDefinition wordDef;
  final bool isEnglishSide;
  final bool isSelected;
  final bool isMatched;
  final bool isFadingOut;
  final bool isWrong;
  final VoidCallback onTap;

  const WordMatchCard({
    super.key,
    required this.wordDef,
    required this.isEnglishSide,
    required this.isSelected,
    required this.isMatched,
    required this.isFadingOut,
    required this.isWrong,
    required this.onTap,
  });

  @override
  State<WordMatchCard> createState() => _WordMatchCardState();
}

class _WordMatchCardState extends State<WordMatchCard>
    with TickerProviderStateMixin {
  late final AnimationController _popController;
  late final AnimationController _shakeController;
  late final Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.06)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 55,
      ),
    ]).animate(_popController);

    if (widget.isMatched) {
      _popController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant WordMatchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isMatched && !oldWidget.isMatched) {
      _isPressed = false;
      _popController.forward(from: 0.0);
    }
    if (widget.isWrong && !oldWidget.isWrong) {
      _isPressed = false;
      _shakeController.forward(from: 0.0);
    }
    if (!widget.isMatched && oldWidget.isMatched) {
      _popController.reset();
    }
  }

  @override
  void dispose() {
    _popController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Khác biệt tông màu nhẹ giữa cột Tiếng Anh (xanh indigo nhạt) và Tiếng Việt (xanh mint nhạt)
    Color bgColor = widget.isEnglishSide
        ? const Color(0xFFF5F8FF)
        : const Color(0xFFF3FBF7);
    Color borderColor = widget.isEnglishSide
        ? const Color(0xFFC7D2FE)
        : const Color(0xFFA7F3D0);
    Color lipColor = widget.isEnglishSide
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6EE7B7);
    Color textColor = widget.isEnglishSide
        ? const Color(0xFF0F172A)
        : const Color(0xFF064E3B);
    double borderWidth = 1.6;

    if (widget.isMatched) {
      bgColor = const Color(0xFFDCFCE7);
      borderColor = const Color(0xFF10B981);
      lipColor = const Color(0xFF059669);
      textColor = const Color(0xFF065F46);
      borderWidth = 2.0;
    } else if (widget.isWrong) {
      bgColor = const Color(0xFFFEE2E2);
      borderColor = const Color(0xFFEF4444);
      lipColor = const Color(0xFFB91C1C);
      textColor = const Color(0xFF7F1D1D);
      borderWidth = 2.0;
    } else if (widget.isSelected) {
      bgColor = const Color(0xFFE0E7FF);
      borderColor = const Color(0xFF4F46E5);
      lipColor = const Color(0xFF3730A3);
      textColor = const Color(0xFF1E1B4B);
      borderWidth = 2.0;
    }

    final bool isDepressed =
        widget.isSelected || (_isPressed && !widget.isMatched && !widget.isWrong);
    final double lipHeight = isDepressed ? 1.0 : 4.0;
    final double translateY = isDepressed ? 3.0 : 0.0;

    final bool showPosTag = widget.isEnglishSide &&
        widget.wordDef.partOfSpeech.trim().isNotEmpty &&
        widget.wordDef.partOfSpeech.trim().toLowerCase() != 'word';

    final Widget keycap = IgnorePointer(
      ignoring: widget.isMatched,
      child: AnimatedOpacity(
        opacity: widget.isFadingOut ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        child: Padding(
          // Chừa đúng 4px cho phần gờ nổi đáy phím 3D để tổng chiều cao slot không đổi khi nhấn lún
          padding: const EdgeInsets.only(bottom: 4.0),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) {
              if (!widget.isMatched && mounted) {
                setState(() => _isPressed = true);
              }
            },
            onTapUp: (_) {
              if (_isPressed && mounted) {
                setState(() => _isPressed = false);
              }
            },
            onTapCancel: () {
              if (_isPressed && mounted) {
                setState(() => _isPressed = false);
              }
            },
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0.0, translateY, 0.0),
              width: double.infinity,
              height: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: borderWidth),
                boxShadow: [
                  BoxShadow(
                    color: lipColor,
                    offset: Offset(0.0, lipHeight),
                    blurRadius: 0.0,
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.isEnglishSide
                          ? widget.wordDef.word
                          : widget.wordDef.meaningVi,
                      textAlign: TextAlign.center,
                      maxLines: widget.isEnglishSide ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.isEnglishSide ? 15 : 13.5,
                        fontWeight:
                            widget.isEnglishSide ? FontWeight.w800 : FontWeight.w600,
                        color: textColor,
                        height: 1.22,
                      ),
                    ),
                    if (showPosTag) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: widget.isSelected
                              ? const Color(0xFFC7D2FE)
                              : (widget.isMatched
                                  ? const Color(0xFFBBF7D0)
                                  : const Color(0xFFE0E7FF)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.wordDef.partOfSpeech.trim().toLowerCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: widget.isSelected
                                ? const Color(0xFF312E81)
                                : (widget.isMatched
                                    ? const Color(0xFF047857)
                                    : const Color(0xFF4338CA)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_popController, _shakeController]),
      builder: (context, child) {
        final double dx = widget.isWrong
            ? math.sin(_shakeController.value * math.pi * 4) *
                8.0 *
                (1.0 - _shakeController.value)
            : 0.0;
        final double scale = widget.isMatched ? _scaleAnimation.value : 1.0;

        return Transform.translate(
          offset: Offset(dx, 0.0),
          child: Transform.scale(
            scale: scale,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                child!,
                if (widget.isMatched &&
                    _popController.value > 0.0 &&
                    _popController.value < 1.0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _MatchSparklePainter(progress: _popController.value),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      child: keycap,
    );
  }
}

class _MatchSparklePainter extends CustomPainter {
  final double progress;

  const _MatchSparklePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final double opacity = (1.0 - progress).clamp(0.0, 1.0);
    if (opacity <= 0.02) return;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double maxRadius = math.min(size.width, size.height) * 0.68;
    const int particleCount = 8;

    for (int i = 0; i < particleCount; i++) {
      final double angle = (i * 2 * math.pi / particleCount) + 0.3;
      final double dist = (0.28 + 0.72 * Curves.easeOut.transform(progress)) * maxRadius;
      final Offset pos = center + Offset(math.cos(angle) * dist * 1.35, math.sin(angle) * dist);
      final bool isGold = i.isEven;
      final Paint paint = Paint()
        ..color = (isGold ? const Color(0xFFF59E0B) : const Color(0xFF10B981))
            .withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      final double r = (1.0 - progress * 0.5) * (isGold ? 4.2 : 3.2);
      if (isGold) {
        _drawMiniStar(canvas, pos, r, paint);
      } else {
        canvas.drawCircle(pos, r, paint);
      }
    }
  }

  void _drawMiniStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final Path path = Path();
    const int points = 4;
    for (int i = 0; i < points * 2; i++) {
      final double r = i.isEven ? radius * 1.4 : radius * 0.55;
      final double angle = i * math.pi / points;
      final Offset p = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MatchSparklePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
