import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/dictionary_service.dart';
import '../services/vocab_matcher_service.dart';
import '../theme/app_theme.dart';
import 'home_news_screen.dart';
import 'saved_articles_screen.dart';
import 'saved_words_screen.dart';
import 'url_translator_screen.dart';

/// Tên thương hiệu hiển thị ở đáy màn hình khởi động (chỉnh sửa nhanh tại một nơi).
const String kAppBrandName = 'NEWSFOX';
const String kAppBrandSubtitle = 'Đọc báo tiếng Anh mỗi ngày';

/// Màn hình khởi động & xác thực hợp nhất trên MỘT canvas duy nhất:
/// - Giữ ĐÚNG 1 hình cáo Scoop (`fox_splash.png`, gaplessPlayback: true) hiện diện liên tục từ frame 1
/// - Giai đoạn 1 (0ms): vầng sáng kem ấm nở sáng dần phía sau cáo trên nền #F9D976
/// - Giai đoạn 2 (morph liên tục): nền chuyển dịu sang #FAF7F0, chính chú cáo đó lướt & thu nhỏ
///   lên phần đầu màn hình Đăng nhập/Đăng ký mà không hủy route hay chớp màn hình.
class SplashScreen extends StatefulWidget {
  static const String splashAssetPath = 'assets/image/mascot/fox_splash.png';
  static const int mascotCacheWidth = 500;

  static ImageProvider get mascotImageProvider =>
      ResizeImage.resizeIfNeeded(mascotCacheWidth, null, const AssetImage(splashAssetPath));

  final Duration minimumDuration;
  final Duration morphDuration;
  final Future<void> Function()? onInitialize;
  final Widget Function()? nextScreenBuilder;

  const SplashScreen({
    super.key,
    this.minimumDuration = const Duration(milliseconds: 1150),
    this.morphDuration = const Duration(milliseconds: 700),
    this.onInitialize,
    this.nextScreenBuilder,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const String _prefAuthEmailKey = 'user_auth_email';

  late final AnimationController _glowController;
  late final Animation<double> _glowOpacity;
  late final Animation<double> _glowScale;

  late final AnimationController _morphController;
  late final Animation<double> _morphCurve;

  late final Future<void> _startupFuture;
  Future<void>? _precacheFuture;
  bool _hasStartedMorph = false;
  bool _hasNavigated = false;

  // Trạng thái Form Đăng nhập / Đăng ký (Giai đoạn 2 trên cùng canvas)
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();

    // Khởi chạy nạp từ điển, deck và email đã lưu song song với Splash
    _startupFuture = (widget.onInitialize?.call() ?? _defaultStartupInitialize())
        .catchError((_) {});
    unawaited(_loadSavedEmail());

    // Bộ đếm Stage 1: chú cáo ĐÃ PHÁT SÁNG SẴN ở opacity 1.0 ngay từ frame đầu + nhịp thở hào quang dịu mắt
    _glowController = AnimationController(
      vsync: this,
      duration: widget.minimumDuration,
    );
    _glowOpacity = const AlwaysStoppedAnimation<double>(1.0);
    _glowScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.04, end: 1.14)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.14, end: 1.06)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 50,
      ),
    ]).animate(_glowController);

    // Bộ đếm Stage 2: morph mượt từ Splash -> Login trên cùng 1 canvas
    _morphController = AnimationController(
      vsync: this,
      duration: widget.morphDuration,
    );
    _morphCurve = CurvedAnimation(
      parent: _morphController,
      curve: Curves.easeInOutCubic,
    );

    _glowController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        unawaited(_startMorphWhenDecoded());
      }
    });

    _glowController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precacheFuture == null) {
      if (_isTestBinding) {
        unawaited(
          precacheImage(SplashScreen.mascotImageProvider, context)
              .catchError((_) {}),
        );
        _precacheFuture = Future<void>.value();
      } else {
        _precacheFuture = precacheImage(SplashScreen.mascotImageProvider, context)
            .timeout(const Duration(milliseconds: 600), onTimeout: () {})
            .catchError((_) {});
      }
    }
  }

  Future<void> _defaultStartupInitialize() async {
    // Nhường Frame 1 hoàn tất để linh vật và vầng sáng lên GPU trước khi parse JSON từ điển / deck
    final firstFrameRendered = Completer<void>();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!firstFrameRendered.isCompleted) firstFrameRendered.complete();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
    await firstFrameRendered.future;

    await DictionaryService.instance.init();
    await VocabMatcherService.instance.ensureNewsDecksIndexed();
  }

  Future<void> _loadSavedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString(_prefAuthEmailKey);
      if (mounted &&
          savedEmail != null &&
          savedEmail.isNotEmpty &&
          _emailController.text.isEmpty) {
        _emailController.text = savedEmail;
      }
    } catch (_) {}
  }

  Future<void> _startMorphWhenDecoded() async {
    if (!mounted || _hasStartedMorph) return;
    await (_precacheFuture ?? Future<void>.value());
    if (!mounted || _hasStartedMorph) return;
    _hasStartedMorph = true;
    _morphController.forward();
  }

  void _toggleAuthMode(bool signUp) {
    if (_isSignUp == signUp || _isSubmitting) return;
    setState(() {
      _isSignUp = signUp;
      _errorMessage = null;
    });
  }

  Future<void> _submitCredentials() async {
    if (_isSubmitting || _hasNavigated) return;
    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() {
        _errorMessage = 'Vui lòng nhập địa chỉ email hợp lệ.';
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _errorMessage = 'Mật khẩu cần tối thiểu 6 ký tự.';
      });
      return;
    }
    if (_isSignUp && confirmPassword != password) {
      setState(() {
        _errorMessage = 'Mật khẩu xác nhận chưa trùng khớp.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefAuthEmailKey, email);
    } catch (_) {}

    await _enterMainApp();
  }

  Future<void> _continueWithGoogle() async {
    if (_isSubmitting || _hasNavigated) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });
    await _enterMainApp();
  }

  Future<void> _continueAsGuest() async {
    if (_isSubmitting || _hasNavigated) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });
    await _enterMainApp();
  }

  Future<void> _enterMainApp() async {
    await _startupFuture;
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    final Widget targetScreen =
        widget.nextScreenBuilder?.call() ?? const MainNavigationScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => targetScreen,
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _glowController.dispose();
    _morphController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final bool keyboardOpen = media.viewInsets.bottom > 0;
    final bool isCompactHeight = size.height < 660;

    final double splashFoxSize = (size.width * 0.52)
        .clamp(172.0, 260.0)
        .clamp(132.0, size.height * 0.42);
    final double haloBaseSize = splashFoxSize * 1.56;

    final double targetLoginFoxSize =
        keyboardOpen ? 62.0 : (isCompactHeight ? 78.0 : 98.0);
    final double targetLoginTop = media.padding.top +
        (keyboardOpen ? 6.0 : (isCompactHeight ? 10.0 : 20.0));
    final double splashCenterY = size.height / 2.0;

    // Xây đúng 1 lần widget ảnh cáo cố định để Element không bao giờ bị hủy hay dựng lại
    final Widget persistentFoxImage = RepaintBoundary(
      key: const ValueKey('splash_mascot_repaint_boundary'),
      child: Image.asset(
        SplashScreen.splashAssetPath,
        key: const ValueKey('splash_fox_mascot'),
        width: splashFoxSize,
        height: splashFoxSize,
        fit: BoxFit.contain,
        cacheWidth: SplashScreen.mascotCacheWidth,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Linh vật Scoop của $kAppBrandName',
        errorBuilder: (context, error, stackTrace) {
          return Container(
            key: const ValueKey('splash_fox_error_fallback'),
            width: splashFoxSize,
            height: splashFoxSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.splashNavy.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.splashNavy.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pets_rounded, size: 52, color: AppColors.splashNavy),
                SizedBox(height: 8),
                Text(
                  kAppBrandName,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.splashNavy,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: AnimatedBuilder(
        animation: _morphController,
        builder: (context, foxChild) {
          final double t = _morphCurve.value.clamp(0.0, 1.0);
          final Color canvasColor = Color.lerp(
            AppColors.splashCanvas,
            AppColors.authPaperCream,
            t,
          )!;
          final double stage1FadeOut = (1.0 - (t / 0.50)).clamp(0.0, 1.0);
          final double loginReveal = ((t - 0.30) / 0.70).clamp(0.0, 1.0);

          final double loginCenterY = targetLoginTop + (targetLoginFoxSize / 2.0);
          final double currentCenterY =
              lerpDouble(splashCenterY, loginCenterY, t)!;
          final double currentScale =
              lerpDouble(1.0, targetLoginFoxSize / splashFoxSize, t)!;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: canvasColor,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              backgroundColor: canvasColor,
              body: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  // 1. Ánh vàng bơ nhẹ phía đỉnh cho trạng thái Login (#F9D976 hòa vào #FAF7F0)
                  Positioned(
                    key: const ValueKey('auth_top_glow_layer'),
                    top: -120,
                    left: -60,
                    right: -60,
                    height: 360,
                    child: Visibility(
                      visible: t > 0.01,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: (0.34 * t).clamp(0.0, 1.0),
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(0.0, -0.3),
                                radius: 0.95,
                                colors: [
                                  AppColors.splashCanvas,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2. Wordmark NEWSFOX sát đáy SafeArea trong Stage 1 (ẩn mượt khi morph lên Login)
                  Positioned(
                    key: const ValueKey('splash_wordmark_layer'),
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    bottom: media.padding.bottom + 28,
                    child: Visibility(
                      visible: stage1FadeOut > 0.0,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: stage1FadeOut,
                          child: Transform.translate(
                            offset: Offset(0, 14 * (1.0 - stage1FadeOut)),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  kAppBrandName,
                                  key: const ValueKey('splash_brand_wordmark'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: AppTypography.sansFamily,
                                    fontFamilyFallback:
                                        AppTypography.sansFallback,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.9,
                                    height: 1.05,
                                    color: AppColors.splashNavy,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  kAppBrandSubtitle,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: AppTypography.sansFamily,
                                    fontFamilyFallback:
                                        AppTypography.sansFallback,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.2,
                                    color: AppColors.splashNavy
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 3. Form Đăng nhập / Đăng ký (Stage 2) trượt & hiện dần dưới header cáo
                  Positioned.fill(
                    key: const ValueKey('auth_form_layer'),
                    child: Visibility(
                      visible: loginReveal > 0.0,
                      child: IgnorePointer(
                        ignoring: t < 0.72,
                        child: Opacity(
                          key: const ValueKey('auth_form_opacity'),
                          opacity: loginReveal,
                          child: Transform.translate(
                            offset: Offset(0, 22 * (1.0 - loginReveal)),
                            child: SingleChildScrollView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: EdgeInsets.only(
                                top: targetLoginTop +
                                    targetLoginFoxSize +
                                    (keyboardOpen ? 6.0 : 10.0),
                                left: 20.0,
                                right: 20.0,
                                bottom: math.max(
                                  media.padding.bottom + 18.0,
                                  media.viewInsets.bottom + 16.0,
                                ),
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 430),
                                  child: _EditorialAuthForm(
                                    isSignUp: _isSignUp,
                                    obscurePassword: _obscurePassword,
                                    obscureConfirmPassword:
                                        _obscureConfirmPassword,
                                    isSubmitting: _isSubmitting,
                                    errorMessage: _errorMessage,
                                    emailController: _emailController,
                                    passwordController: _passwordController,
                                    confirmPasswordController:
                                        _confirmPasswordController,
                                    onToggleMode: _toggleAuthMode,
                                    onToggleObscurePassword: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                    onToggleObscureConfirmPassword: () {
                                      setState(() {
                                        _obscureConfirmPassword =
                                            !_obscureConfirmPassword;
                                      });
                                    },
                                    onSubmit: _submitCredentials,
                                    onGoogleTap: _continueWithGoogle,
                                    onGuestTap: _continueAsGuest,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 4. Lớp trên cùng: Cáo + Vầng hào quang phát sáng bám theo phía sau cùng đẩy lên header Đăng nhập
                  Positioned.fill(
                    key: const ValueKey('splash_fox_layer'),
                    child: IgnorePointer(
                      child: Center(
                        child: Transform.translate(
                          key: const ValueKey('splash_mascot_translate'),
                          offset: Offset(0, currentCenterY - splashCenterY),
                          child: Transform.scale(
                            key: const ValueKey('splash_mascot_scale'),
                            scale: currentScale,
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                Opacity(
                                  opacity: lerpDouble(1.0, 0.88, t)!,
                                  child: RepaintBoundary(
                                    key: const ValueKey(
                                      'splash_halo_repaint_boundary',
                                    ),
                                    child: FadeTransition(
                                      key: const ValueKey('splash_halo_opacity'),
                                      opacity: _glowOpacity,
                                      child: ScaleTransition(
                                        key: const ValueKey(
                                          'splash_halo_scale',
                                        ),
                                        scale: _glowScale,
                                        child: RepaintBoundary(
                                          child: SizedBox.square(
                                            dimension: haloBaseSize,
                                            child: const DecoratedBox(
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: RadialGradient(
                                                  colors: [
                                                    AppColors.splashHaloCore,
                                                    AppColors.splashHaloInner,
                                                    AppColors.splashHaloOuter,
                                                    AppColors.splashHaloWarmEdge,
                                                    Colors.transparent,
                                                  ],
                                                  stops: [
                                                    0.0,
                                                    0.24,
                                                    0.50,
                                                    0.74,
                                                    1.0,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                foxChild!,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: persistentFoxImage,
      ),
    );
  }
}

class _EditorialAuthForm extends StatelessWidget {
  final bool isSignUp;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final bool isSubmitting;
  final String? errorMessage;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final ValueChanged<bool> onToggleMode;
  final VoidCallback onToggleObscurePassword;
  final VoidCallback onToggleObscureConfirmPassword;
  final VoidCallback onSubmit;
  final VoidCallback onGoogleTap;
  final VoidCallback onGuestTap;

  const _EditorialAuthForm({
    required this.isSignUp,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.isSubmitting,
    required this.errorMessage,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.onToggleMode,
    required this.onToggleObscurePassword,
    required this.onToggleObscureConfirmPassword,
    required this.onSubmit,
    required this.onGoogleTap,
    required this.onGuestTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            isSignUp ? 'Tạo tài khoản $kAppBrandName' : 'Chào bạn đến với $kAppBrandName',
            key: ValueKey('auth_heading_$isSignUp'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTypography.sansFamily,
              fontFamilyFallback: AppTypography.sansFallback,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: AppColors.splashNavy,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Đọc báo song ngữ & tích lũy từ vựng mỗi ngày',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.sansFamily,
            fontFamilyFallback: AppTypography.sansFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.splashNavy.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 18),

        // Thanh chuyển Đăng nhập / Đăng ký dạng Segmented Pill mượt
        Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.paperAlt,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppColors.hairline,
              width: AppElevation.hairlineWidth,
            ),
          ),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment:
                    isSignUp ? Alignment.centerRight : Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.hairline,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('auth_tab_sign_in'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => onToggleMode(false),
                      child: Center(
                        child: Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                !isSignUp ? FontWeight.w700 : FontWeight.w600,
                            color: !isSignUp
                                ? AppColors.splashNavy
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('auth_tab_sign_up'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => onToggleMode(true),
                      child: Center(
                        child: Text(
                          'Đăng ký',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isSignUp ? FontWeight.w700 : FontWeight.w600,
                            color: isSignUp
                                ? AppColors.splashNavy
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _SoftAuthInput(
          fieldKey: const ValueKey('auth_email_field'),
          controller: emailController,
          label: 'Email',
          hintText: 'ban@example.com',
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),

        _SoftAuthInput(
          fieldKey: const ValueKey('auth_password_field'),
          controller: passwordController,
          label: 'Mật khẩu',
          hintText: 'Tối thiểu 6 ký tự',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: obscurePassword,
          textInputAction:
              isSignUp ? TextInputAction.next : TextInputAction.done,
          onSubmitted: isSignUp ? null : (_) => onSubmit(),
          suffixIcon: IconButton(
            onPressed: onToggleObscurePassword,
            tooltip: obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
            icon: Icon(
              obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: AppColors.muted,
            ),
          ),
        ),

        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isSignUp
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _SoftAuthInput(
                    fieldKey: const ValueKey('auth_confirm_password_field'),
                    controller: confirmPasswordController,
                    label: 'Xác nhận mật khẩu',
                    hintText: 'Nhập lại mật khẩu',
                    prefixIcon: Icons.verified_user_outlined,
                    obscureText: obscureConfirmPassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => onSubmit(),
                    suffixIcon: IconButton(
                      onPressed: onToggleObscureConfirmPassword,
                      tooltip: obscureConfirmPassword
                          ? 'Hiện mật khẩu'
                          : 'Ẩn mật khẩu',
                      icon: Icon(
                        obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: errorMessage != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.errorBorder),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: 14),

        // Nút chính dạng Pill với phản hồi nhấn & spinner tích hợp bên trong
        _TactilePillButton(
          buttonKey: const ValueKey('auth_primary_submit_button'),
          isLoading: isSubmitting,
          onPressed: isSubmitting ? null : onSubmit,
          backgroundColor: AppColors.splashNavy,
          foregroundColor: AppColors.authPaperCream,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: isSubmitting
                ? const SizedBox.square(
                    key: ValueKey('auth_submit_spinner'),
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.authPaperCream,
                    ),
                  )
                : Text(
                    isSignUp ? 'Tạo tài khoản' : 'Đăng nhập',
                    key: ValueKey('auth_submit_label_$isSignUp'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.authPaperCream,
                    ),
                  ),
          ),
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            const Expanded(
              child: Divider(color: AppColors.hairline, thickness: 1),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'hoặc',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted.withValues(alpha: 0.9),
                ),
              ),
            ),
            const Expanded(
              child: Divider(color: AppColors.hairline, thickness: 1),
            ),
          ],
        ),

        const SizedBox(height: 10),

        _TactilePillButton(
          buttonKey: const ValueKey('auth_google_button'),
          isLoading: false,
          onPressed: isSubmitting ? null : onGoogleTap,
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.splashNavy,
          borderColor: AppColors.hairline,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accentBorder),
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.splashNavy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Tiếp tục với Google',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.splashNavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 4),

        Center(
          child: TextButton(
            key: const ValueKey('auth_guest_button'),
            onPressed: isSubmitting ? null : onGuestTap,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.splashNavy,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text(
              'Khám phá báo trước (dùng thử)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.splashNavy.withValues(alpha: 0.35),
                color: AppColors.splashNavy.withValues(alpha: 0.85),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SoftAuthInput extends StatefulWidget {
  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData prefixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffixIcon;

  const _SoftAuthInput({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.hintText,
    required this.prefixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.suffixIcon,
  });

  @override
  State<_SoftAuthInput> createState() => _SoftAuthInputState();
}

class _SoftAuthInputState extends State<_SoftAuthInput> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() {
        _hasFocus = _focusNode.hasFocus;
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _hasFocus ? AppColors.splashNavy : AppColors.hairline,
          width: _hasFocus ? 1.5 : AppElevation.hairlineWidth,
        ),
        boxShadow: _hasFocus
            ? [
                BoxShadow(
                  color: AppColors.splashNavy.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: TextField(
        key: widget.fieldKey,
        focusNode: _focusNode,
        controller: widget.controller,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.ink,
        ),
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hintText,
          labelStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _hasFocus ? AppColors.splashNavy : AppColors.muted,
          ),
          hintStyle: const TextStyle(
            fontSize: 14,
            color: AppColors.mutedLight,
          ),
          prefixIcon: Icon(
            widget.prefixIcon,
            size: 20,
            color: _hasFocus ? AppColors.splashNavy : AppColors.muted,
          ),
          suffixIcon: widget.suffixIcon,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}

class _TactilePillButton extends StatefulWidget {
  final Key buttonKey;
  final bool isLoading;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final Widget child;

  const _TactilePillButton({
    required this.buttonKey,
    required this.isLoading,
    required this.onPressed,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    required this.child,
  });

  @override
  State<_TactilePillButton> createState() => _TactilePillButtonState();
}

class _TactilePillButtonState extends State<_TactilePillButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null && !widget.isLoading;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _isPressed = false) : null,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          height: 48,
          child: Material(
            color: widget.backgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
              side: widget.borderColor != null
                  ? BorderSide(
                      color: widget.borderColor!,
                      width: AppElevation.hairlineWidth,
                    )
                  : BorderSide.none,
            ),
            child: InkWell(
              key: widget.buttonKey,
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onPressed,
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn hình khung điều hướng chính 4 tab của ứng dụng sau khi thoát Splash Screen.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  int _handledNavVersion = 0;

  void _navigateToTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _onCoordinatorRequest() {
    final coordinator = HomeNewsTabCoordinator.instance;
    if (!mounted || coordinator.requestVersion == _handledNavVersion) return;
    _handledNavVersion = coordinator.requestVersion;
    if (_currentIndex != 0) {
      setState(() {
        _currentIndex = 0;
      });
    }
  }

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    HomeNewsTabCoordinator.instance.attachShell();
    _handledNavVersion = HomeNewsTabCoordinator.instance.requestVersion;
    HomeNewsTabCoordinator.instance.addListener(_onCoordinatorRequest);
    _screens = [
      const HomeNewsScreen(),
      SavedArticlesScreen(
        onNavigateToExplore: () => _navigateToTab(0),
      ),
      const UrlTranslatorScreen(),
      const SavedWordsScreen(),
    ];
  }

  @override
  void dispose() {
    HomeNewsTabCoordinator.instance.removeListener(_onCoordinatorRequest);
    HomeNewsTabCoordinator.instance.detachShell();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              top: BorderSide(
                color: AppColors.hairline,
                width: AppElevation.hairlineWidth,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: AppColors.accentSoft,
            elevation: 0,
            onDestinationSelected: (idx) {
              setState(() {
                _currentIndex = idx;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.newspaper_outlined, color: AppColors.muted),
                selectedIcon: Icon(Icons.newspaper_rounded, color: AppColors.accent),
                label: 'Khám phá',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmark_border_rounded, color: AppColors.muted),
                selectedIcon: Icon(Icons.bookmark_rounded, color: AppColors.warning),
                label: 'Bài đã lưu',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined, color: AppColors.muted),
                selectedIcon: Icon(Icons.auto_awesome, color: AppColors.categoryScience),
                label: 'Dịch URL',
              ),
              NavigationDestination(
                icon: Icon(Icons.style_outlined, color: AppColors.muted),
                selectedIcon: Icon(Icons.style_rounded, color: AppColors.success),
                label: 'Từ vựng',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
