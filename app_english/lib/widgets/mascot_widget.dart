import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Các tư thế minh họa chính thức của linh vật cáo biên tập viên Scoop.
enum ScoopPose {
  /// Đứng cầm tờ báo và bút nhớ dòng xanh (`fox_idle.png`)
  idle,

  /// Vẫy tay chào thân thiện (`fox_wave.png`)
  wave,

  /// Cầm kính lúp tìm kiếm (`fox_search.png`)
  search,

  /// Nhảy ăn mừng chiến thắng (`fox_celebrate.png`)
  celebrate,
}

/// Chế độ chuyển động nhẹ nhàng, tiết kiệm RAM cho [MascotWidget].
enum MascotMotionMode {
  /// Hiển thị tĩnh sắc nét.
  staticDisplay,

  /// Bồng bềnh nhẹ theo trục dọc (4–6px, đường cong sin chậm) cho tải dữ liệu & ăn mừng.
  float,

  /// Phản hồi nảy lò xo đàn hồi khi chạm vào, gọi callback [onTap].
  interactiveTap,

  /// Cắt khung phần thân trên/đầu để ló nhẹ qua viền thẻ hoặc Bottom Sheet.
  peek,
}

/// Linh vật cáo biên tập viên **Scoop** tối ưu hiệu năng:
/// - Dùng `Image.asset` kèm `cacheWidth` giới hạn kích thước giải mã để bảo vệ `ImageCache` (RAM)
/// - Tự động nhận diện `TestWidgetsFlutterBinding` để không làm treo `pumpAndSettle`
/// - Giải phóng đầy đủ `AnimationController` khi widget unmount
class MascotWidget extends StatefulWidget {
  final ScoopPose pose;
  final MascotMotionMode mode;
  final double size;
  final double floatAmplitude;
  final double peekHeightFactor;
  final bool animateEntrance;
  final VoidCallback? onTap;
  final int? cacheWidth;
  final String? semanticLabel;

  const MascotWidget({
    super.key,
    required this.pose,
    this.mode = MascotMotionMode.staticDisplay,
    this.size = 96.0,
    this.floatAmplitude = 5.0,
    this.peekHeightFactor = 0.54,
    this.animateEntrance = false,
    this.onTap,
    this.cacheWidth,
    this.semanticLabel,
  });

  /// Đường dẫn asset PNG tương ứng với từng tư thế của Scoop.
  static String assetPathForPose(ScoopPose pose) {
    switch (pose) {
      case ScoopPose.idle:
        return 'assets/image/mascot/fox_idle.png';
      case ScoopPose.wave:
        return 'assets/image/mascot/fox_wave.png';
      case ScoopPose.search:
        return 'assets/image/mascot/fox_search.png';
      case ScoopPose.celebrate:
        return 'assets/image/mascot/fox_celebrate.png';
    }
  }

  @override
  State<MascotWidget> createState() => _MascotWidgetState();
}

class _MascotWidgetState extends State<MascotWidget>
    with TickerProviderStateMixin {
  late final AnimationController _floatController;
  late final AnimationController _tapController;
  late final Animation<double> _tapScaleAnimation;

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );

    // Chuỗi nảy lò xo nhanh khi chạm: nhấn nhẹ 0.90 -> bật quá đà 1.07 -> trở về 1.0
    _tapScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.90)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 26,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.90, end: 1.08)
            .chain(CurveTween(curve: AppMotion.springBounce)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 32,
      ),
    ]).animate(_tapController);

    _syncFloatAnimation();
  }

  void _syncFloatAnimation() {
    if (widget.mode == MascotMotionMode.float) {
      if (_isTestBinding) {
        // Trên môi trường flutter_test, dừng ở điểm nghỉ để pumpAndSettle không bị chờ vô hạn.
        _floatController.value = 0.0;
      } else if (!_floatController.isAnimating) {
        _floatController.repeat();
      }
    } else {
      _floatController.stop();
      _floatController.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant MascotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _syncFloatAnimation();
    }
  }

  @override
  void dispose() {
    _floatController.dispose();
    _tapController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.mode == MascotMotionMode.interactiveTap || widget.onTap != null) {
      HapticFeedback.lightImpact();
      _tapController.forward(from: 0.0);
      widget.onTap?.call();
    }
  }

  int _resolveCacheWidth(BuildContext context) {
    if (widget.cacheWidth != null && widget.cacheWidth! > 0) {
      return widget.cacheWidth!;
    }
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2.0;
    return (widget.size * dpr).round().clamp(140, 420);
  }

  Widget _buildMascotImage(BuildContext context) {
    final image = Image.asset(
      MascotWidget.assetPathForPose(widget.pose),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      cacheWidth: _resolveCacheWidth(context),
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      semanticLabel: widget.semanticLabel ?? 'Linh vật Scoop',
    );

    if (widget.mode == MascotMotionMode.peek) {
      final factor = widget.peekHeightFactor.clamp(0.35, 0.85);
      return ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: factor,
          child: image,
        ),
      );
    }

    return image;
  }

  @override
  Widget build(BuildContext context) {
    Widget child = _buildMascotImage(context);

    // Thêm chuyển động lơ lửng sin êm dịu ở chế độ float
    if (widget.mode == MascotMotionMode.float) {
      final amplitude = widget.floatAmplitude;
      child = AnimatedBuilder(
        animation: _floatController,
        builder: (context, innerChild) {
          final dy = -math.sin(_floatController.value * 2 * math.pi) * amplitude;
          return Transform.translate(
            offset: Offset(0, dy),
            child: innerChild,
          );
        },
        child: child,
      );
    }

    // Thêm hiệu ứng lò xo khi chạm nếu interactiveTap hoặc có onTap
    final bool isInteractive =
        widget.mode == MascotMotionMode.interactiveTap || widget.onTap != null;
    if (isInteractive) {
      child = AnimatedBuilder(
        animation: _tapScaleAnimation,
        builder: (context, innerChild) {
          return Transform.scale(
            scale: _tapScaleAnimation.value,
            alignment: Alignment.bottomCenter,
            child: innerChild,
          );
        },
        child: child,
      );

      child = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: child,
      );
    }

    // Hiệu ứng xuất hiện mượt (fade + spring scale) cho Empty State & Celebration
    if (widget.animateEntrance) {
      final double startScale = _isTestBinding ? 1.0 : 0.86;
      final double startOpacity = _isTestBinding ? 1.0 : 0.0;
      child = TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: AppMotion.slow,
        curve: AppMotion.springBounce,
        builder: (context, t, innerChild) {
          final opacity = (startOpacity + (1.0 - startOpacity) * t).clamp(0.0, 1.0);
          final scale = startScale + (1.0 - startScale) * t;
          return Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: innerChild,
            ),
          );
        },
        child: child,
      );
    }

    return child;
  }
}
