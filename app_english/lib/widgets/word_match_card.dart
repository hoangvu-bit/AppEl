import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';

/// Thẻ từ vựng xúc giác (Tactile Editorial Tile) với các vi tương tác mượt mà:
/// - Nhấn & chọn: đàn hồi nhẹ kiểu lò xo (spring scale bounce) + viền nhấn Oxford Cobalt
/// - Khớp sai: rung ngang dịu mắt + viền đỏ trầm
/// - Khớp đúng: tỏa sáng dịu rồi thu nhỏ + mờ dần mượt mà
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
  late final AnimationController _selectController;
  late final AnimationController _popController;
  late final AnimationController _shakeController;
  late final Animation<double> _selectBounceScale;
  late final Animation<double> _matchPopScale;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _selectController = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
    );
    _popController = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: AppMotion.feedbackShake,
    );

    _selectBounceScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.95, end: 1.045)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 46,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.045, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 54,
      ),
    ]).animate(_selectController);

    _matchPopScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.055)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.055, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
    ]).animate(_popController);

    if (widget.isSelected) {
      _selectController.value = 1.0;
    }
    if (widget.isMatched) {
      _popController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant WordMatchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected && !widget.isMatched) {
      _selectController.forward(from: 0.0);
    } else if (!widget.isSelected && oldWidget.isSelected) {
      _selectController.value = 1.0;
    }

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
    _selectController.dispose();
    _popController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color bgColor = widget.isEnglishSide ? AppColors.surface : AppColors.surfaceSubtle;
    Color borderColor = AppColors.hairline;
    Color textColor = widget.isEnglishSide ? AppColors.ink : AppColors.inkSecondary;
    double borderWidth = AppElevation.hairlineWidth;
    List<BoxShadow>? shadows = [
      const BoxShadow(
        color: Color(0x09141413),
        blurRadius: 6,
        offset: Offset(0, 2),
      ),
    ];

    if (widget.isMatched) {
      bgColor = AppColors.successSoft;
      borderColor = AppColors.success;
      textColor = AppColors.success;
      borderWidth = 1.6;
      shadows = [
        BoxShadow(
          color: AppColors.success.withValues(alpha: 0.26),
          blurRadius: 16,
          spreadRadius: 2,
          offset: const Offset(0, 2),
        ),
      ];
    } else if (widget.isWrong) {
      bgColor = AppColors.errorSoft;
      borderColor = AppColors.error;
      textColor = AppColors.error;
      borderWidth = 1.6;
      shadows = [
        BoxShadow(
          color: AppColors.error.withValues(alpha: 0.16),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ];
    } else if (widget.isSelected) {
      bgColor = AppColors.accentSoft;
      borderColor = AppColors.accent;
      textColor = AppColors.accentHover;
      borderWidth = 1.6;
      shadows = [
        BoxShadow(
          color: AppColors.accent.withValues(alpha: 0.16),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ];
    }

    final bool isDepressed =
        _isPressed && !widget.isMatched && !widget.isWrong;

    final bool showPosTag = widget.isEnglishSide &&
        widget.wordDef.partOfSpeech.trim().isNotEmpty &&
        widget.wordDef.partOfSpeech.trim().toLowerCase() != 'word';

    final Widget tileContent = IgnorePointer(
      ignoring: widget.isMatched,
      child: AnimatedOpacity(
        opacity: widget.isFadingOut ? 0.0 : 1.0,
        duration: AppMotion.normal,
        curve: AppMotion.exit,
        child: AnimatedScale(
          scale: widget.isFadingOut ? 0.88 : (isDepressed ? 0.965 : 1.0),
          duration: widget.isFadingOut ? AppMotion.normal : AppMotion.micro,
          curve: widget.isFadingOut ? AppMotion.exit : AppMotion.tactile,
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
              duration: AppMotion.fast,
              curve: AppMotion.tactile,
              width: double.infinity,
              height: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: AppRadius.card,
                border: Border.all(color: borderColor, width: borderWidth),
                boxShadow: shadows,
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
                      style: widget.isEnglishSide
                          ? AppTypography.cardHeadline.copyWith(
                              fontSize: 15.5,
                              height: 1.22,
                              color: textColor,
                            )
                          : AppTypography.bodyUi.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.24,
                              color: textColor,
                            ),
                    ),
                    if (showPosTag) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isSelected
                              ? AppColors.accent.withValues(alpha: 0.12)
                              : (widget.isMatched
                                  ? AppColors.successBorder.withValues(alpha: 0.65)
                                  : AppColors.paperAlt),
                          borderRadius: AppRadius.control,
                        ),
                        child: Text(
                          widget.wordDef.partOfSpeech.trim().toLowerCase(),
                          style: AppTypography.metaLabel.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: widget.isSelected
                                ? AppColors.accentHover
                                : (widget.isMatched
                                    ? AppColors.success
                                    : AppColors.muted),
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
      animation: Listenable.merge([
        _selectController,
        _popController,
        _shakeController,
      ]),
      builder: (context, child) {
        final double dx = widget.isWrong
            ? math.sin(_shakeController.value * math.pi * 4) *
                7.0 *
                (1.0 - _shakeController.value)
            : 0.0;

        double dynamicScale = 1.0;
        if (widget.isMatched) {
          dynamicScale = _matchPopScale.value;
        } else if (widget.isSelected && _selectController.isAnimating) {
          dynamicScale = _selectBounceScale.value;
        }

        return Transform.translate(
          offset: Offset(dx, 0.0),
          child: Transform.scale(
            scale: dynamicScale,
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
                        painter: _MatchSparklePainter(
                          progress: _popController.value,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      child: tileContent,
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
    final double maxRadius = math.min(size.width, size.height) * 0.65;
    const int particleCount = 8;

    for (int i = 0; i < particleCount; i++) {
      final double angle = (i * 2 * math.pi / particleCount) + 0.3;
      final double dist =
          (0.28 + 0.72 * Curves.easeOut.transform(progress)) * maxRadius;
      final Offset pos = center +
          Offset(math.cos(angle) * dist * 1.32, math.sin(angle) * dist);
      final bool isAmber = i.isEven;
      final Paint paint = Paint()
        ..color = (isAmber ? AppColors.warning : AppColors.success)
            .withValues(alpha: opacity * 0.85)
        ..style = PaintingStyle.fill;

      final double r = (1.0 - progress * 0.5) * (isAmber ? 3.8 : 2.8);
      if (isAmber) {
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
      final double r = i.isEven ? radius * 1.35 : radius * 0.52;
      final double angle = i * math.pi / points;
      final Offset p =
          center + Offset(math.cos(angle) * r, math.sin(angle) * r);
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
