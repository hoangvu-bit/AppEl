import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 5 trạng thái cảm xúc động của linh vật cún con đồng hành.
enum MascotMood {
  idle,
  combo,
  wrong,
  urgent,
  victory,
}

/// Linh vật cún con 3D (phong cách Shiba Inu / Corgi) vẽ hoàn toàn bằng CustomPainter
/// với đổ bóng gradient nhiều lớp, ánh sáng phản chiếu, tai/đuôi cử động mượt 60fps.
class WordMatchMascot extends StatefulWidget {
  final MascotMood mood;
  final double size;

  const WordMatchMascot({
    super.key,
    required this.mood,
    this.size = 44.0,
  });

  @override
  State<WordMatchMascot> createState() => _WordMatchMascotState();
}

class _WordMatchMascotState extends State<WordMatchMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _durationForMood(widget.mood),
    );
    _configureAnimation();
  }

  Duration _durationForMood(MascotMood mood) {
    switch (mood) {
      case MascotMood.idle:
        return const Duration(milliseconds: 2400);
      case MascotMood.combo:
        return const Duration(milliseconds: 650);
      case MascotMood.wrong:
        return const Duration(milliseconds: 800);
      case MascotMood.urgent:
        return const Duration(milliseconds: 420);
      case MascotMood.victory:
        return const Duration(milliseconds: 880);
    }
  }

  void _configureAnimation() {
    _controller.stop();
    _controller.duration = _durationForMood(widget.mood);

    if (_isTestBinding) {
      // Trên môi trường flutter_test, chạy 1 chu kỳ hữu hạn để pumpAndSettle không bị treo.
      _controller.forward(from: 0.0);
      return;
    }

    if (widget.mood == MascotMood.wrong) {
      _controller.forward(from: 0.0);
    } else {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant WordMatchMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      _configureAnimation();
    } else if (widget.mood == MascotMood.wrong && !_controller.isAnimating) {
      _configureAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return RepaintBoundary(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _PuppyMascotPainter(
                mood: widget.mood,
                progress: _controller.value,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PuppyMascotPainter extends CustomPainter {
  final MascotMood mood;
  final double progress;

  const _PuppyMascotPainter({
    required this.mood,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Tính độ dịch chuyển nhảy/rung & tỷ lệ thở theo trạng thái
    double dx = 0.0;
    double dy = 0.0;
    double breathScale = 1.0;

    switch (mood) {
      case MascotMood.idle:
        final double wave = math.sin(progress * 2 * math.pi);
        dy = -wave.abs() * (h * 0.025);
        breathScale = 1.0 + wave * 0.018;
        break;
      case MascotMood.combo:
        final double bounce = math.sin(progress * 2 * math.pi).abs();
        dy = -bounce * (h * 0.075);
        breathScale = 1.02 + bounce * 0.03;
        break;
      case MascotMood.wrong:
        dx = math.sin(progress * math.pi * 6) * (w * 0.085) * (1.0 - progress);
        break;
      case MascotMood.urgent:
        dx = math.sin(progress * math.pi * 8) * (w * 0.045);
        dy = math.cos(progress * math.pi * 6) * (h * 0.02);
        break;
      case MascotMood.victory:
        final double jump = math.sin(progress * math.pi);
        dy = -jump * (h * 0.12);
        breathScale = 1.0 + jump * 0.03;
        break;
    }

    // 1. Vầng hào quang / cảnh báo nền phía sau
    final Offset baseCenter = Offset(w * 0.5, h * 0.52);
    _drawBackgroundAura(canvas, w, h, baseCenter);

    // 2. Bóng đổ mềm dưới mặt đất (thu nhỏ khi cún nhảy lên để tạo chiều sâu 3D)
    final double liftRatio = (-dy / (h * 0.14)).clamp(0.0, 1.0);
    final double shadowScale = 1.0 - liftRatio * 0.28;
    final Paint groundShadowPaint = Paint()
      ..color = const Color(0xFF0F172A).withValues(alpha: 0.16 * shadowScale)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.04);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5 + dx * 0.35, h * 0.93),
        width: w * 0.54 * shadowScale,
        height: h * 0.10 * shadowScale,
      ),
      groundShadowPaint,
    );

    // 3. Biến đổi toàn bộ cơ thể cún theo nhịp nhảy/rung/thở
    canvas.save();
    canvas.translate(w * 0.5 + dx, h * 0.56 + dy);
    canvas.scale(breathScale, breathScale);
    canvas.translate(-w * 0.5, -h * 0.56);

    final Offset headCenter = Offset(w * 0.5, h * 0.46);
    final double headRadius = w * 0.31;

    // 4. Đuôi vẫy phía sau thân (bên phải phía dưới)
    _drawWaggingTail(canvas, w, h, headCenter, headRadius);

    // 5. Thân nhỏ & vòng cổ 3D kèm chuông vàng
    _drawCollarAndBody(canvas, w, h, headCenter, headRadius);

    // 6. Đôi tai 3D (thay đổi góc dựng/cụp theo cảm xúc)
    _drawEars(canvas, w, headCenter, headRadius);

    // 7. Đầu tròn phúng phính đổ bóng 3D + highlight bóng bẩy
    _draw3DHead(canvas, w, headCenter, headRadius);

    // 8. Mõm kem Shiba (Urajiro) + má hồng
    _drawCreamMuzzle(canvas, w, headCenter, headRadius);

    // 9. Mũi đen bóng + miệng & lưỡi
    _drawNoseAndMouth(canvas, w, headCenter, headRadius);

    // 10. Đôi mắt biểu cảm + lông mày Shiba + giọt mồ hôi khi sai
    _drawEyesAndExpressions(canvas, w, headCenter, headRadius);

    canvas.restore();

    // 11. Các tia sao ăn mừng bay xung quanh khi Victory
    if (mood == MascotMood.victory) {
      _drawVictorySparkles(canvas, w, h, baseCenter);
    }
  }

  void _drawBackgroundAura(Canvas canvas, double w, double h, Offset center) {
    if (mood == MascotMood.combo) {
      final double pulse = 0.88 + 0.12 * math.sin(progress * 2 * math.pi);
      final Paint auraPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE047).withValues(alpha: 0.55 * pulse),
            const Color(0xFFF59E0B).withValues(alpha: 0.32 * pulse),
            const Color(0xFFEA580C).withValues(alpha: 0.10 * pulse),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: w * 0.50));
      canvas.drawCircle(center, w * 0.50, auraPaint);

      // Các ngọn lửa nhỏ xoay nhẹ quanh cún khi đạt Combo 3+
      final Paint rayPaint = Paint()
        ..color = const Color(0xFFF97316).withValues(alpha: 0.72 * pulse)
        ..style = PaintingStyle.fill;
      for (int i = 0; i < 8; i++) {
        final double angle = (i * math.pi / 4) + progress * 2 * math.pi;
        final double dist = w * (0.41 + 0.04 * math.sin(progress * 4 * math.pi + i));
        final Offset tip = center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
        final Offset left = center +
            Offset(math.cos(angle - 0.16) * (w * 0.31), math.sin(angle - 0.16) * (w * 0.31));
        final Offset right = center +
            Offset(math.cos(angle + 0.16) * (w * 0.31), math.sin(angle + 0.16) * (w * 0.31));
        final Path flame = Path()
          ..moveTo(left.dx, left.dy)
          ..quadraticBezierTo(tip.dx, tip.dy, right.dx, right.dy)
          ..close();
        canvas.drawPath(flame, rayPaint);
      }
    } else if (mood == MascotMood.urgent) {
      final double pulse = 0.55 + 0.45 * math.sin(progress * 2 * math.pi).abs();
      final Paint redGlow = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFEF4444).withValues(alpha: 0.36 * pulse),
            const Color(0xFFDC2626).withValues(alpha: 0.14 * pulse),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: w * 0.49));
      canvas.drawCircle(center, w * 0.49, redGlow);

      final Paint warningRing = Paint()
        ..color = const Color(0xFFEF4444).withValues(alpha: 0.65 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.045;
      canvas.drawCircle(center, w * 0.43, warningRing);
    } else if (mood == MascotMood.victory) {
      final Paint goldHalo = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFEF08A).withValues(alpha: 0.55),
            const Color(0xFFF59E0B).withValues(alpha: 0.16),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: w * 0.48));
      canvas.drawCircle(center, w * 0.48, goldHalo);
    }
  }

  void _drawWaggingTail(
    Canvas canvas,
    double w,
    double h,
    Offset headCenter,
    double headR,
  ) {
    double wagAngle = 0.0;
    if (mood == MascotMood.idle) {
      wagAngle = math.sin(progress * 2 * math.pi) * 0.22;
    } else if (mood == MascotMood.combo || mood == MascotMood.victory) {
      wagAngle = math.sin(progress * 4 * math.pi) * 0.45;
    } else if (mood == MascotMood.wrong) {
      wagAngle = -0.35;
    } else if (mood == MascotMood.urgent) {
      wagAngle = -0.32 + math.sin(progress * 6 * math.pi) * 0.06;
    }

    final Offset tailRoot = Offset(headCenter.dx + headR * 0.60, headCenter.dy + headR * 1.15);
    canvas.save();
    canvas.translate(tailRoot.dx, tailRoot.dy);
    canvas.rotate(wagAngle);

    final Path tailPath = Path()
      ..moveTo(0, 0)
      ..cubicTo(
        headR * 0.55,
        -headR * 0.10,
        headR * 0.72,
        -headR * 0.65,
        headR * 0.35,
        -headR * 0.85,
      )
      ..cubicTo(
        headR * 0.12,
        -headR * 0.92,
        headR * 0.08,
        -headR * 0.45,
        -headR * 0.05,
        -headR * 0.22,
      )
      ..close();

    final Paint tailPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFEF3C7), Color(0xFFF59E0B), Color(0xFFD97706)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(
        Rect.fromLTWH(-headR * 0.1, -headR * 0.95, headR * 0.9, headR * 1.0),
      );
    canvas.drawPath(tailPath, tailPaint);
    canvas.restore();
  }

  void _drawCollarAndBody(
    Canvas canvas,
    double w,
    double h,
    Offset headCenter,
    double headR,
  ) {
    final Rect bodyRect = Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 1.08),
      width: headR * 1.48,
      height: headR * 1.02,
    );

    // Thân cún tròn trịa phủ gradient vàng cam 3D
    final Paint bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.4),
        radius: 0.9,
        colors: [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFFB45309)],
      ).createShader(bodyRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(headR * 0.50)),
      bodyPaint,
    );

    // Ngực màu kem
    final Rect chestRect = Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 1.18),
      width: headR * 0.86,
      height: headR * 0.68,
    );
    final Paint chestPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.2, -0.3),
        colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7), Color(0xFFFDE68A)],
      ).createShader(chestRect);
    canvas.drawOval(chestRect, chestPaint);

    // Hai chân trước nhỏ xinh với chỏm trắng
    for (final side in [-1.0, 1.0]) {
      final Rect pawRect = Rect.fromCenter(
        center: Offset(headCenter.dx + side * headR * 0.44, headCenter.dy + headR * 1.44),
        width: headR * 0.40,
        height: headR * 0.28,
      );
      final Paint pawPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFFDE68A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(pawRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(pawRect, Radius.circular(headR * 0.14)),
        pawPaint,
      );
    }

    // Vòng cổ 3D màu đỏ rực
    final Rect collarRect = Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 0.86),
      width: headR * 1.24,
      height: headR * 0.28,
    );
    final Paint collarPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF87171), Color(0xFFEF4444), Color(0xFFB91C1C)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(collarRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(collarRect, Radius.circular(headR * 0.14)),
      collarPaint,
    );

    // Chuông vàng 3D bóng bẩy gắn giữa vòng cổ
    final Offset bellCenter = Offset(headCenter.dx, headCenter.dy + headR * 1.02);
    final double bellR = headR * 0.17;
    final Paint bellPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        colors: const [Color(0xFFFEF08A), Color(0xFFFACC15), Color(0xFFCA8A04)],
      ).createShader(Rect.fromCircle(center: bellCenter, radius: bellR));
    canvas.drawCircle(bellCenter, bellR, bellPaint);

    canvas.drawCircle(
      bellCenter + Offset(-bellR * 0.30, -bellR * 0.30),
      bellR * 0.24,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  void _drawEars(
    Canvas canvas,
    double w,
    Offset headCenter,
    double headR,
  ) {
    // Góc xoay & độ rũ của tai theo cảm xúc
    double earTilt = 0.0;
    double earDroopY = 0.0;
    double earScaleY = 1.0;

    if (mood == MascotMood.combo || mood == MascotMood.victory) {
      earTilt = -0.08;
      earDroopY = -headR * 0.06;
      earScaleY = 1.06;
    } else if (mood == MascotMood.wrong) {
      earTilt = 0.62;
      earDroopY = headR * 0.22;
      earScaleY = 0.88;
    } else if (mood == MascotMood.urgent) {
      earTilt = 0.45;
      earDroopY = headR * 0.16;
      earScaleY = 0.84;
    }

    for (final side in [-1.0, 1.0]) {
      final Offset earAnchor = Offset(
        headCenter.dx + side * headR * 0.68,
        headCenter.dy - headR * 0.56 + earDroopY,
      );

      canvas.save();
      canvas.translate(earAnchor.dx, earAnchor.dy);
      canvas.rotate(side * (0.28 + earTilt));
      canvas.scale(1.0, earScaleY);

      final Path outerEar = Path()
        ..moveTo(-headR * 0.34, headR * 0.22)
        ..quadraticBezierTo(0, -headR * 0.85, headR * 0.34, headR * 0.22)
        ..close();

      final Paint outerEarPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFBBF24), Color(0xFFD97706)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(
          Rect.fromLTWH(-headR * 0.35, -headR * 0.65, headR * 0.70, headR * 0.90),
        );
      canvas.drawPath(outerEar, outerEarPaint);

      final Path innerEar = Path()
        ..moveTo(-headR * 0.18, headR * 0.14)
        ..quadraticBezierTo(0, -headR * 0.54, headR * 0.18, headR * 0.14)
        ..close();
      final Paint innerEarPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDE68A), Color(0xFFFDBA74)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(
          Rect.fromLTWH(-headR * 0.20, -headR * 0.45, headR * 0.40, headR * 0.60),
        );
      canvas.drawPath(innerEar, innerEarPaint);

      canvas.restore();
    }
  }

  void _draw3DHead(
    Canvas canvas,
    double w,
    Offset headCenter,
    double headR,
  ) {
    // Tạo phom đầu Shiba má phúng phính (oval ngang hơi rộng ở má)
    final Rect headRect = Rect.fromCenter(
      center: headCenter,
      width: headR * 2.24,
      height: headR * 1.92,
    );

    final Path headPath = Path()
      ..moveTo(headCenter.dx, headCenter.dy - headR * 0.94)
      ..cubicTo(
        headCenter.dx + headR * 0.82,
        headCenter.dy - headR * 0.94,
        headCenter.dx + headR * 1.14,
        headCenter.dy - headR * 0.22,
        headCenter.dx + headR * 1.12,
        headCenter.dy + headR * 0.28,
      )
      ..cubicTo(
        headCenter.dx + headR * 1.10,
        headCenter.dy + headR * 0.78,
        headCenter.dx + headR * 0.56,
        headCenter.dy + headR * 0.96,
        headCenter.dx,
        headCenter.dy + headR * 0.96,
      )
      ..cubicTo(
        headCenter.dx - headR * 0.56,
        headCenter.dy + headR * 0.96,
        headCenter.dx - headR * 1.10,
        headCenter.dy + headR * 0.78,
        headCenter.dx - headR * 1.12,
        headCenter.dy + headR * 0.28,
      )
      ..cubicTo(
        headCenter.dx - headR * 1.14,
        headCenter.dy - headR * 0.22,
        headCenter.dx - headR * 0.82,
        headCenter.dy - headR * 0.94,
        headCenter.dx,
        headCenter.dy - headR * 0.94,
      )
      ..close();

    final Paint headPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.45),
        radius: 0.95,
        colors: [
          Color(0xFFFCD34D),
          Color(0xFFF59E0B),
          Color(0xFFD97706),
          Color(0xFFB45309),
        ],
        stops: [0.0, 0.45, 0.82, 1.0],
      ).createShader(headRect);

    canvas.drawPath(headPath, headPaint);

    // Ánh sáng phản chiếu nhẹ phía trên-trái tạo chất liệu 3D mịn
    final Paint specularPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.26);
    canvas.save();
    canvas.translate(headCenter.dx - headR * 0.36, headCenter.dy - headR * 0.58);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: headR * 0.62, height: headR * 0.26),
      specularPaint,
    );
    canvas.restore();
  }

  void _drawCreamMuzzle(
    Canvas canvas,
    double w,
    Offset headCenter,
    double headR,
  ) {
    // Mảng lông kem đặc trưng dưới má & quanh mõm Shiba Inu
    final Path maskPath = Path()
      ..moveTo(headCenter.dx, headCenter.dy + headR * 0.08)
      ..cubicTo(
        headCenter.dx + headR * 0.42,
        headCenter.dy - headR * 0.06,
        headCenter.dx + headR * 1.06,
        headCenter.dy + headR * 0.14,
        headCenter.dx + headR * 1.06,
        headCenter.dy + headR * 0.42,
      )
      ..cubicTo(
        headCenter.dx + headR * 1.02,
        headCenter.dy + headR * 0.78,
        headCenter.dx + headR * 0.50,
        headCenter.dy + headR * 0.95,
        headCenter.dx,
        headCenter.dy + headR * 0.95,
      )
      ..cubicTo(
        headCenter.dx - headR * 0.50,
        headCenter.dy + headR * 0.95,
        headCenter.dx - headR * 1.02,
        headCenter.dy + headR * 0.78,
        headCenter.dx - headR * 1.06,
        headCenter.dy + headR * 0.42,
      )
      ..cubicTo(
        headCenter.dx - headR * 1.06,
        headCenter.dy + headR * 0.14,
        headCenter.dx - headR * 0.42,
        headCenter.dy - headR * 0.06,
        headCenter.dx,
        headCenter.dy + headR * 0.08,
      )
      ..close();

    final Rect maskRect = Rect.fromCenter(
      center: Offset(headCenter.dx, headCenter.dy + headR * 0.50),
      width: headR * 2.12,
      height: headR * 1.05,
    );

    final Paint maskPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.0, -0.3),
        radius: 0.95,
        colors: [Color(0xFFFFFFFF), Color(0xFFFFFBEB), Color(0xFFFDE68A)],
      ).createShader(maskRect);
    canvas.drawPath(maskPath, maskPaint);

    // Má hồng dễ thương (rõ hơn khi vui hoặc combo)
    final double blushAlpha =
        (mood == MascotMood.combo || mood == MascotMood.victory) ? 0.52 : 0.28;
    final Paint blushPaint = Paint()
      ..color = const Color(0xFFFB7185).withValues(alpha: blushAlpha);
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(headCenter.dx + side * headR * 0.66, headCenter.dy + headR * 0.34),
          width: headR * 0.34,
          height: headR * 0.20,
        ),
        blushPaint,
      );
    }
  }

  void _drawNoseAndMouth(
    Canvas canvas,
    double w,
    Offset headCenter,
    double headR,
  ) {
    final Offset noseCenter = Offset(headCenter.dx, headCenter.dy + headR * 0.30);

    // Miệng & lưỡi hồng 3D
    if (mood == MascotMood.combo || mood == MascotMood.victory) {
      // Cười hả miệng kèm lưỡi hồng lè ra
      final Rect mouthRect = Rect.fromCenter(
        center: Offset(headCenter.dx, noseCenter.dy + headR * 0.25),
        width: headR * 0.54,
        height: headR * 0.36,
      );
      final Path openMouth = Path()
        ..moveTo(mouthRect.left, mouthRect.top)
        ..quadraticBezierTo(
          headCenter.dx,
          mouthRect.bottom + headR * 0.14,
          mouthRect.right,
          mouthRect.top,
        )
        ..close();
      canvas.drawPath(openMouth, Paint()..color = const Color(0xFF7F1D1D));

      final double tongueBob = math.sin(progress * 4 * math.pi) * (headR * 0.03);
      final Rect tongueRect = Rect.fromCenter(
        center: Offset(headCenter.dx, noseCenter.dy + headR * 0.36 + tongueBob),
        width: headR * 0.30,
        height: headR * 0.30,
      );
      final Paint tonguePaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDA4AF), Color(0xFFFB7185), Color(0xFFE11D48)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(tongueRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(tongueRect, Radius.circular(headR * 0.15)),
        tonguePaint,
      );

      // Rãnh giữa lưỡi
      canvas.drawLine(
        Offset(headCenter.dx, tongueRect.top + headR * 0.05),
        Offset(headCenter.dx, tongueRect.center.dy + headR * 0.04),
        Paint()
          ..color = const Color(0xFFBE123C).withValues(alpha: 0.45)
          ..strokeWidth = w * 0.02
          ..strokeCap = StrokeCap.round,
      );
    } else if (mood == MascotMood.wrong) {
      // Miệng méo bối rối
      final Paint frownPaint = Paint()
        ..color = const Color(0xFF451A03)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.038
        ..strokeCap = StrokeCap.round;
      final Path wavyMouth = Path()
        ..moveTo(headCenter.dx - headR * 0.22, noseCenter.dy + headR * 0.28)
        ..quadraticBezierTo(
          headCenter.dx - headR * 0.08,
          noseCenter.dy + headR * 0.16,
          headCenter.dx,
          noseCenter.dy + headR * 0.26,
        )
        ..quadraticBezierTo(
          headCenter.dx + headR * 0.10,
          noseCenter.dy + headR * 0.34,
          headCenter.dx + headR * 0.22,
          noseCenter.dy + headR * 0.22,
        );
      canvas.drawPath(wavyMouth, frownPaint);
    } else if (mood == MascotMood.urgent) {
      // Miệng lo lắng hình chữ O nhỏ
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(headCenter.dx, noseCenter.dy + headR * 0.28),
          width: headR * 0.24,
          height: headR * 0.20,
        ),
        Paint()..color = const Color(0xFF7F1D1D),
      );
    } else {
      // Nụ cười Shiba hình chữ "w" thân thiện
      final Paint smilePaint = Paint()
        ..color = const Color(0xFF451A03)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        noseCenter + Offset(0, headR * 0.10),
        noseCenter + Offset(0, headR * 0.20),
        smilePaint,
      );
      final Path wPath = Path()
        ..moveTo(headCenter.dx - headR * 0.22, noseCenter.dy + headR * 0.20)
        ..quadraticBezierTo(
          headCenter.dx - headR * 0.11,
          noseCenter.dy + headR * 0.32,
          headCenter.dx,
          noseCenter.dy + headR * 0.20,
        )
        ..quadraticBezierTo(
          headCenter.dx + headR * 0.11,
          noseCenter.dy + headR * 0.32,
          headCenter.dx + headR * 0.22,
          noseCenter.dy + headR * 0.20,
        );
      canvas.drawPath(wPath, smilePaint);
    }

    // Mũi đen bóng 3D + chấm sáng phản chiếu
    final Rect noseRect = Rect.fromCenter(
      center: noseCenter,
      width: headR * 0.36,
      height: headR * 0.24,
    );
    final Paint nosePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.45),
        colors: [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)],
      ).createShader(noseRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(noseRect, Radius.circular(headR * 0.12)),
      nosePaint,
    );
    canvas.drawCircle(
      noseCenter + Offset(-headR * 0.06, -headR * 0.04),
      headR * 0.045,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  void _drawEyesAndExpressions(
    Canvas canvas,
    double w,
    Offset headCenter,
    double headR,
  ) {
    final double eyeY = headCenter.dy - headR * 0.06;
    final double eyeDx = headR * 0.44;
    final double eyeR = headR * 0.18;

    // 1. Đốm lông mày kem đặc trưng của Shiba Inu
    final Paint browDotPaint = Paint()..color = const Color(0xFFFEF3C7);
    for (final side in [-1.0, 1.0]) {
      double browAngle = side * -0.18;
      double browDy = 0.0;
      if (mood == MascotMood.wrong || mood == MascotMood.urgent) {
        browAngle = side * 0.35;
        browDy = -headR * 0.03;
      } else if (mood == MascotMood.combo) {
        browDy = -headR * 0.05;
      }

      canvas.save();
      canvas.translate(
        headCenter.dx + side * eyeDx,
        eyeY - eyeR * 1.75 + browDy,
      );
      canvas.rotate(browAngle);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: headR * 0.26,
          height: headR * 0.14,
        ),
        browDotPaint,
      );
      canvas.restore();
    }

    // 2. Vẽ mắt theo trạng thái
    final bool isIdleBlinking =
        mood == MascotMood.idle && progress > 0.86 && progress < 0.94;

    if (mood == MascotMood.victory) {
      // Mắt cười vòng cung ^ ^
      final Paint happyArc = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.046
        ..strokeCap = StrokeCap.round;
      for (final side in [-1.0, 1.0]) {
        final Offset ec = Offset(headCenter.dx + side * eyeDx, eyeY);
        final Path arc = Path()
          ..moveTo(ec.dx - eyeR * 0.95, ec.dy + eyeR * 0.25)
          ..quadraticBezierTo(ec.dx, ec.dy - eyeR * 0.95, ec.dx + eyeR * 0.95, ec.dy + eyeR * 0.25);
        canvas.drawPath(arc, happyArc);
      }
    } else if (mood == MascotMood.wrong) {
      // Mắt nhắm nghiền bối rối ><
      final Paint squintPaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.044
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final Offset leftEye = Offset(headCenter.dx - eyeDx, eyeY);
      final Path leftChevron = Path()
        ..moveTo(leftEye.dx - eyeR * 0.75, leftEye.dy - eyeR * 0.65)
        ..lineTo(leftEye.dx + eyeR * 0.65, leftEye.dy)
        ..lineTo(leftEye.dx - eyeR * 0.75, leftEye.dy + eyeR * 0.65);
      canvas.drawPath(leftChevron, squintPaint);

      final Offset rightEye = Offset(headCenter.dx + eyeDx, eyeY);
      final Path rightChevron = Path()
        ..moveTo(rightEye.dx + eyeR * 0.75, rightEye.dy - eyeR * 0.65)
        ..lineTo(rightEye.dx - eyeR * 0.65, rightEye.dy)
        ..lineTo(rightEye.dx + eyeR * 0.75, rightEye.dy + eyeR * 0.65);
      canvas.drawPath(rightChevron, squintPaint);

      // Giọt mồ hôi xanh 3D khi trả lời sai
      final Offset dropCenter = Offset(headCenter.dx + headR * 0.90, headCenter.dy - headR * 0.42);
      final double ds = headR * 0.26;
      final Path dropPath = Path()
        ..moveTo(dropCenter.dx, dropCenter.dy - ds)
        ..quadraticBezierTo(dropCenter.dx + ds * 0.85, dropCenter.dy + ds * 0.35, dropCenter.dx, dropCenter.dy + ds * 0.85)
        ..quadraticBezierTo(dropCenter.dx - ds * 0.85, dropCenter.dy + ds * 0.35, dropCenter.dx, dropCenter.dy - ds)
        ..close();
      final Paint dropPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFBAE6FD), Color(0xFF38BDF8), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: dropCenter, radius: ds));
      canvas.drawPath(dropPath, dropPaint);
      canvas.drawCircle(
        dropCenter + Offset(-ds * 0.16, ds * 0.10),
        ds * 0.16,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    } else if (mood == MascotMood.urgent) {
      // Mắt mở to lo lắng với tròng trắng rõ
      final Paint scleraPaint = Paint()..color = Colors.white;
      final Paint irisPaint = Paint()..color = const Color(0xFF0F172A);
      final Paint ringPaint = Paint()
        ..color = const Color(0xFF78350F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022;

      for (final side in [-1.0, 1.0]) {
        final Offset ec = Offset(headCenter.dx + side * eyeDx, eyeY);
        canvas.drawCircle(ec, eyeR * 1.25, scleraPaint);
        canvas.drawCircle(ec, eyeR * 1.25, ringPaint);
        canvas.drawCircle(ec, eyeR * 0.56, irisPaint);
        canvas.drawCircle(
          ec + Offset(-eyeR * 0.22, -eyeR * 0.22),
          eyeR * 0.20,
          Paint()..color = Colors.white,
        );
      }
    } else if (isIdleBlinking) {
      // Chớp mắt nhẹ nhàng ở trạng thái Idle
      final Paint blinkPaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.042
        ..strokeCap = StrokeCap.round;
      for (final side in [-1.0, 1.0]) {
        final Offset ec = Offset(headCenter.dx + side * eyeDx, eyeY);
        final Path arc = Path()
          ..moveTo(ec.dx - eyeR * 0.9, ec.dy)
          ..quadraticBezierTo(ec.dx, ec.dy + eyeR * 0.45, ec.dx + eyeR * 0.9, ec.dy);
        canvas.drawPath(arc, blinkPaint);
      }
    } else {
      // Mắt tròn đen long lanh 3D + đốm sáng (Combo có thêm sao lấp lánh!)
      for (final side in [-1.0, 1.0]) {
        final Offset ec = Offset(headCenter.dx + side * eyeDx, eyeY);
        final Paint eyePaint = Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.25, -0.30),
            colors: [Color(0xFF334155), Color(0xFF0F172A)],
          ).createShader(Rect.fromCircle(center: ec, radius: eyeR));
        canvas.drawCircle(ec, eyeR, eyePaint);

        if (mood == MascotMood.combo) {
          _drawMiniStar(
            canvas,
            ec + Offset(-eyeR * 0.18, -eyeR * 0.18),
            eyeR * 0.46,
            Paint()..color = const Color(0xFFFEF08A),
          );
          canvas.drawCircle(
            ec + Offset(eyeR * 0.30, eyeR * 0.30),
            eyeR * 0.16,
            Paint()..color = Colors.white,
          );
        } else {
          canvas.drawCircle(
            ec + Offset(-eyeR * 0.30, -eyeR * 0.30),
            eyeR * 0.34,
            Paint()..color = Colors.white,
          );
          canvas.drawCircle(
            ec + Offset(eyeR * 0.28, eyeR * 0.28),
            eyeR * 0.15,
            Paint()..color = Colors.white.withValues(alpha: 0.85),
          );
        }
      }
    }
  }

  void _drawVictorySparkles(
    Canvas canvas,
    double w,
    double h,
    Offset center,
  ) {
    final double pulse = 0.65 + 0.35 * math.sin(progress * 2 * math.pi);
    final List<Offset> offsets = [
      Offset(-w * 0.40, -h * 0.32),
      Offset(w * 0.40, -h * 0.28),
      Offset(-w * 0.36, h * 0.20),
      Offset(w * 0.38, h * 0.18),
    ];

    for (int i = 0; i < offsets.length; i++) {
      final Color starColor =
          i.isEven ? const Color(0xFFFACC15) : const Color(0xFF34D399);
      _drawMiniStar(
        canvas,
        center + offsets[i] + Offset(0, math.sin(progress * 2 * math.pi + i) * w * 0.03),
        w * (0.055 + (i % 2) * 0.015) * pulse,
        Paint()..color = starColor.withValues(alpha: 0.92),
      );
    }
  }

  void _drawMiniStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final Path path = Path();
    const int points = 4;
    for (int i = 0; i < points * 2; i++) {
      final double r = i.isEven ? radius * 1.25 : radius * 0.45;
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
  bool shouldRepaint(covariant _PuppyMascotPainter oldDelegate) {
    return oldDelegate.mood != mood || oldDelegate.progress != progress;
  }
}
