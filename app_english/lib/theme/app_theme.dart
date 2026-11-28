import 'package:flutter/material.dart';

/// Hệ thống màu sắc theo phong cách "Modern Editorial + Minimalist Education":
/// - 90–95% nền giấy đọc sách ấm áp (warm off-white paper) với độ tương phản cao
/// - Bề mặt thẻ trắng sắc nét kết hợp đường viền 1px hairline thay cho đổ bóng nặng
/// - Một màu nhấn biên tập chủ đạo (Deep Editorial Ink Blue)
/// - Nhóm màu ngữ nghĩa rõ ràng cho trạng thái học từ vựng & phản hồi trò chơi
abstract final class AppColors {
  // 1. Nền & Bề mặt (Surfaces & Grounds)
  static const Color paper = Color(0xFFFAF8F4);         // Warm off-white paper canvas
  static const Color paperAlt = Color(0xFFF3EFE7);      // Tonal alternate surface (search/chips/tracks)
  static const Color surface = Color(0xFFFFFFFF);       // Elevated crisp white card surface
  static const Color surfaceSubtle = Color(0xFFFDFCF9); // Ultra-subtle reading / list surface

  // 2. Chữ & Đường viền 1px (Ink & 1px Hairlines)
  static const Color ink = Color(0xFF141413);           // Warm near-black ink (high readability)
  static const Color inkSecondary = Color(0xFF3D3B37);  // Comfortable reading secondary ink
  static const Color muted = Color(0xFF6B6760);         // Metadata, labels, timestamps (>= 4.5:1)
  static const Color mutedLight = Color(0xFF8C877E);    // Placeholders & subtle hints
  static const Color hairline = Color(0xFFE5E0D8);      // 1px editorial hairline border
  static const Color hairlineStrong = Color(0xFFD2CBC0);// Focused controls & active dividers

  // 3. Một màu nhấn biên tập chủ đạo (Deep Newsroom Navy — đồng điệu mũ & áo Scoop)
  static const Color accent = Color(0xFF20355D);        // Deep editorial navy for primary UI & CTAs
  static const Color accentHover = Color(0xFF162542);   // Pressed / deepened newsroom navy
  static const Color accentSoft = Color(0xFFEEF2F8);    // Subtle tonal wash for active pills/banners
  static const Color accentBorder = Color(0xFFC5D2E8);  // Soft navy hairline

  // Bảng màu đặc trưng của linh vật Scoop (Scoop Mascot Editorial Tokens)
  static const Color mascotNavy = Color(0xFF23314D);        // Newsboy cap & knit vest navy
  static const Color mascotTerracotta = Color(0xFFDC6421);  // Warm terracotta-orange fur
  static const Color mascotHighlighter = Color(0xFF6DC7E8); // Sky-blue highlighter pen
  static const Color mascotCream = Color(0xFFFADDB7);       // Soft cream fur & shirt collar

  // Bảng màu màn hình chào Splash Screen (Warm Editorial Butter-Yellow + Deep Navy)
  static const Color splashCanvas = Color(0xFFF9D976);
  static const Color authPaperCream = Color(0xFFFAF7F0);
  static const Color splashNavy = Color(0xFF1B2A4A);
  static const Color splashGlow = Color(0xFFFFF4C8);
  static const Color splashHaloCore = Color(0xFFFFFFFF);
  static const Color splashHaloInner = Color(0xFFFFFDF2);
  static const Color splashHaloOuter = Color(0xFFFFF2B8);
  static const Color splashHaloWarmEdge = Color(0x4CF9D976);

  // 4. Trạng thái ngữ nghĩa học từ vựng (Vocabulary Mastery Semantic States)
  // - Từ mục tiêu chưa học (Unlearned target word): sky-blue highlighter tint của Scoop + dark-navy ink
  static const Color vocabTargetBg = Color(0xFFE3F5FC);
  static const Color vocabTargetInk = Color(0xFF0C4A6E);
  static const Color vocabTargetUnderline = Color(0xFF38AEE6);

  // - Từ đã lưu / đang ôn tập (Saved / Learning word): warm-amber highlight tint + dark-amber ink
  static const Color vocabLearningBg = Color(0xFFFEF3C7);
  static const Color vocabLearningInk = Color(0xFF92400E);
  static const Color vocabLearningBorder = Color(0xFFFCD34D);

  // 5. Phản hồi trò chơi & Thành thạo (Game Feedback & Mastery Semantics)
  // - Muted Emerald (Khớp đúng / Đã thuộc)
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFECFDF3);
  static const Color successBorder = Color(0xFFBBF7D0);

  // - Muted Coral-Red (Khớp sai / Cảnh báo nhẹ)
  static const Color error = Color(0xFFC2413B);
  static const Color errorSoft = Color(0xFFFDF2F1);
  static const Color errorBorder = Color(0xFFF6C8C4);

  // - Warm Terracotta-Orange (Streaks, Badges, Bookmark & Combo highlight — đồng điệu lông Scoop)
  static const Color warning = Color(0xFFC85219);
  static const Color warningSoft = Color(0xFFFEF3EC);
  static const Color warningBorder = Color(0xFFF9CEB3);

  // 6. Bảng màu chuyên mục báo chí (Editorial Category Accents)
  static const Color categoryTech = Color(0xFF20355D);      // Newsroom Navy
  static const Color categoryScience = Color(0xFF0369A1);   // Deep Sky / Cerulean
  static const Color categoryWorld = Color(0xFF0F766E);     // Editorial Teal
  static const Color categoryBusiness = Color(0xFFC85219);  // Warm Terracotta Ochre
  static const Color categoryLifestyle = Color(0xFF9F1239); // Muted Rose
  static const Color categoryNeutral = Color(0xFF475569);   // Slate

  static Color forCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'technology':
        return categoryTech;
      case 'science':
        return categoryScience;
      case 'world':
        return categoryWorld;
      case 'business':
        return categoryBusiness;
      case 'lifestyle':
        return categoryLifestyle;
      default:
        return categoryNeutral;
    }
  }
}

/// Thang khoảng cách chuẩn (`4, 8, 12, 16, 24, 32, 48, 64`).
abstract final class AppSpacing {
  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
  static const double hero = 64.0;

  static const EdgeInsets pageHorizontal = EdgeInsets.symmetric(horizontal: md);
  static const EdgeInsets pageAll = EdgeInsets.all(md);
  static const EdgeInsets readerPadding = EdgeInsets.symmetric(horizontal: 20.0, vertical: md);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets cardPaddingCompact = EdgeInsets.all(sm);
  static const EdgeInsets buttonPadding = EdgeInsets.symmetric(horizontal: lg, vertical: sm);
}

/// Hệ thống bo góc nhất quán (`soft` radius family).
abstract final class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double pill = 999.0;

  static const BorderRadius control = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius panel = BorderRadius.all(Radius.circular(md));
  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius featureCard = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius fullPill = BorderRadius.all(Radius.circular(pill));
}

/// Hệ thống đường viền 1px hairline & nâng bề mặt cực nhẹ thay cho drop shadow nặng.
abstract final class AppElevation {
  static const double none = 0.0;
  static const double hairlineWidth = 1.0;

  static const List<BoxShadow> subtleAmbient = [
    BoxShadow(
      color: Color(0x0A141413), // 4% warm ink ambient lift
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  static BoxDecoration editorialCard({
    Color color = AppColors.surface,
    Color borderColor = AppColors.hairline,
    double borderWidth = hairlineWidth,
    BorderRadius borderRadius = AppRadius.card,
    bool withSubtleLift = false,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor, width: borderWidth),
      boxShadow: withSubtleLift ? subtleAmbient : null,
    );
  }

  static BoxDecoration tonalPanel({
    Color color = AppColors.paperAlt,
    Color borderColor = AppColors.hairline,
    double borderWidth = hairlineWidth,
    BorderRadius borderRadius = AppRadius.panel,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor, width: borderWidth),
    );
  }
}

/// Token thời lượng & đường cong chuyển động cho tactile micro-interactions.
abstract final class AppMotion {
  static const Duration micro = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 380);
  static const Duration feedbackShake = Duration(milliseconds: 350);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve tactile = Curves.easeOutQuart;
  static const Curve springBounce = Curves.easeOutBack;
}

/// Hệ thống phân cấp chữ biên tập (Editorial Typography Pairing):
/// - Refined Serif: Tiêu đề bài báo, tiêu điểm thẻ & trích dẫn nổi bật (featured quotes)
/// - Geometric Sans-serif: Điều khiển UI, văn bản đọc dài & ký hiệu phiên âm IPA
/// - Tabular numerals: Đồng hồ đếm ngược, số cặp, huy hiệu điểm số
abstract final class AppTypography {
  static const String serifFamily = 'serif';
  static const List<String> serifFallback = ['Noto Serif', 'Georgia', 'Times New Roman'];

  static const String sansFamily = 'sans-serif';
  static const List<String> sansFallback = ['Inter', 'Roboto', 'sans-serif'];

  static TextStyle get displayHero => const TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: serifFallback,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.20,
        letterSpacing: -0.6,
        color: AppColors.ink,
      );

  static TextStyle get readerHeadline => const TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: serifFallback,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.4,
        color: AppColors.ink,
      );

  static TextStyle get cardHeadline => const TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: serifFallback,
        fontSize: 18.5,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.25,
        color: AppColors.ink,
      );

  static TextStyle get featuredQuote => const TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: serifFallback,
        fontSize: 16.5,
        fontWeight: FontWeight.w400,
        fontStyle: FontStyle.italic,
        height: 1.58,
        letterSpacing: -0.1,
        color: AppColors.inkSecondary,
      );

  static TextStyle get sectionTitle => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.2,
        color: AppColors.ink,
      );

  static TextStyle get subtitleTranslated => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        fontStyle: FontStyle.italic,
        height: 1.42,
        color: AppColors.muted,
      );

  static TextStyle get bodyReading => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 17,
        fontWeight: FontWeight.w400,
        height: 1.72,
        letterSpacing: 0.05,
        color: AppColors.ink,
      );

  static TextStyle get bodyUi => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: AppColors.inkSecondary,
      );

  static TextStyle get labelStrong => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.30,
        color: AppColors.ink,
      );

  static TextStyle get metaLabel => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        height: 1.32,
        color: AppColors.muted,
      );

  static TextStyle get tabularNumeric => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
        color: AppColors.ink,
      );

  static TextStyle get phonetic => const TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.35,
        letterSpacing: 0.2,
        color: AppColors.accent,
      );

  /// Phong cách chữ dùng cho từ vựng nổi bật trong bài báo theo từng trạng thái học.
  static TextStyle unlearnedWordSpan({
    double fontSize = 17,
    double height = 1.72,
  }) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: fontSize,
        height: height,
        fontWeight: FontWeight.w700,
        color: AppColors.vocabTargetInk,
        backgroundColor: AppColors.vocabTargetBg,
        decoration: TextDecoration.underline,
        decorationStyle: TextDecorationStyle.dotted,
        decorationColor: AppColors.vocabTargetUnderline,
        decorationThickness: 1.8,
      );

  static TextStyle learningWordSpan({
    double fontSize = 17,
    double height = 1.72,
  }) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: fontSize,
        height: height,
        fontWeight: FontWeight.w700,
        color: AppColors.vocabLearningInk,
        backgroundColor: AppColors.vocabLearningBg,
      );

  static TextTheme buildTextTheme() {
    return TextTheme(
      displaySmall: displayHero,
      headlineMedium: readerHeadline,
      headlineSmall: cardHeadline,
      titleLarge: sectionTitle,
      titleMedium: sectionTitle.copyWith(fontSize: 15.5),
      titleSmall: labelStrong.copyWith(fontSize: 14),
      bodyLarge: bodyReading,
      bodyMedium: bodyUi,
      bodySmall: metaLabel,
      labelLarge: labelStrong.copyWith(fontSize: 14),
      labelMedium: metaLabel.copyWith(fontWeight: FontWeight.w600),
      labelSmall: metaLabel.copyWith(fontSize: 11.5),
    );
  }
}

/// Token định hình Button, Pill Chip và Segmented Control đồng bộ toàn ứng dụng.
abstract final class AppControlStyles {
  static ButtonStyle primaryButton({
    Color backgroundColor = AppColors.accent,
    Color foregroundColor = Colors.white,
    BorderRadius borderRadius = AppRadius.panel,
    double minHeight = 46,
  }) {
    return ElevatedButton.styleFrom(
      elevation: AppElevation.none,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      disabledBackgroundColor: AppColors.hairlineStrong,
      disabledForegroundColor: Colors.white,
      minimumSize: Size(0, minHeight),
      padding: AppSpacing.buttonPadding,
      textStyle: AppTypography.labelStrong.copyWith(fontSize: 14.5),
      shape: RoundedRectangleBorder(borderRadius: borderRadius),
    );
  }

  static ButtonStyle secondaryOutlinedButton({
    Color foregroundColor = AppColors.ink,
    Color borderColor = AppColors.hairlineStrong,
    BorderRadius borderRadius = AppRadius.panel,
    double minHeight = 44,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: foregroundColor,
      minimumSize: Size(0, minHeight),
      padding: AppSpacing.buttonPadding,
      side: BorderSide(color: borderColor, width: AppElevation.hairlineWidth),
      textStyle: AppTypography.labelStrong.copyWith(fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: borderRadius),
    );
  }

  static BoxDecoration pillChipDecoration({
    required bool selected,
    Color activeColor = AppColors.accent,
    Color inactiveColor = AppColors.paperAlt,
  }) {
    return BoxDecoration(
      color: selected ? activeColor : inactiveColor,
      borderRadius: AppRadius.fullPill,
      border: Border.all(
        color: selected ? activeColor : AppColors.hairline,
        width: AppElevation.hairlineWidth,
      ),
    );
  }

  static BoxDecoration segmentedTrackDecoration() {
    return AppElevation.tonalPanel(
      color: AppColors.paperAlt,
      borderColor: AppColors.hairline,
      borderRadius: AppRadius.fullPill,
    );
  }

  static BoxDecoration segmentedThumbDecoration({required bool selected}) {
    return BoxDecoration(
      color: selected ? AppColors.surface : Colors.transparent,
      borderRadius: AppRadius.fullPill,
      boxShadow: selected ? AppElevation.subtleAmbient : null,
    );
  }
}

/// Extension cho phép truy xuất toàn bộ Design Tokens trực tiếp qua `Theme.of(context)`.
@immutable
class AppDesignTokens extends ThemeExtension<AppDesignTokens> {
  final Color paper;
  final Color paperAlt;
  final Color surface;
  final Color hairline;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color vocabTargetBg;
  final Color vocabTargetInk;
  final Color vocabLearningBg;
  final Color vocabLearningInk;
  final Color success;
  final Color successSoft;
  final Color successBorder;
  final Color error;
  final Color errorSoft;
  final Color errorBorder;
  final Color warning;
  final Color warningSoft;

  const AppDesignTokens({
    required this.paper,
    required this.paperAlt,
    required this.surface,
    required this.hairline,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.vocabTargetBg,
    required this.vocabTargetInk,
    required this.vocabLearningBg,
    required this.vocabLearningInk,
    required this.success,
    required this.successSoft,
    required this.successBorder,
    required this.error,
    required this.errorSoft,
    required this.errorBorder,
    required this.warning,
    required this.warningSoft,
  });

  static const AppDesignTokens light = AppDesignTokens(
    paper: AppColors.paper,
    paperAlt: AppColors.paperAlt,
    surface: AppColors.surface,
    hairline: AppColors.hairline,
    ink: AppColors.ink,
    muted: AppColors.muted,
    accent: AppColors.accent,
    accentSoft: AppColors.accentSoft,
    vocabTargetBg: AppColors.vocabTargetBg,
    vocabTargetInk: AppColors.vocabTargetInk,
    vocabLearningBg: AppColors.vocabLearningBg,
    vocabLearningInk: AppColors.vocabLearningInk,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    successBorder: AppColors.successBorder,
    error: AppColors.error,
    errorSoft: AppColors.errorSoft,
    errorBorder: AppColors.errorBorder,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
  );

  @override
  AppDesignTokens copyWith({
    Color? paper,
    Color? paperAlt,
    Color? surface,
    Color? hairline,
    Color? ink,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? vocabTargetBg,
    Color? vocabTargetInk,
    Color? vocabLearningBg,
    Color? vocabLearningInk,
    Color? success,
    Color? successSoft,
    Color? successBorder,
    Color? error,
    Color? errorSoft,
    Color? errorBorder,
    Color? warning,
    Color? warningSoft,
  }) {
    return AppDesignTokens(
      paper: paper ?? this.paper,
      paperAlt: paperAlt ?? this.paperAlt,
      surface: surface ?? this.surface,
      hairline: hairline ?? this.hairline,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      vocabTargetBg: vocabTargetBg ?? this.vocabTargetBg,
      vocabTargetInk: vocabTargetInk ?? this.vocabTargetInk,
      vocabLearningBg: vocabLearningBg ?? this.vocabLearningBg,
      vocabLearningInk: vocabLearningInk ?? this.vocabLearningInk,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      successBorder: successBorder ?? this.successBorder,
      error: error ?? this.error,
      errorSoft: errorSoft ?? this.errorSoft,
      errorBorder: errorBorder ?? this.errorBorder,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
    );
  }

  @override
  AppDesignTokens lerp(ThemeExtension<AppDesignTokens>? other, double t) {
    if (other is! AppDesignTokens) return this;
    return AppDesignTokens(
      paper: Color.lerp(paper, other.paper, t) ?? paper,
      paperAlt: Color.lerp(paperAlt, other.paperAlt, t) ?? paperAlt,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      vocabTargetBg: Color.lerp(vocabTargetBg, other.vocabTargetBg, t) ?? vocabTargetBg,
      vocabTargetInk: Color.lerp(vocabTargetInk, other.vocabTargetInk, t) ?? vocabTargetInk,
      vocabLearningBg: Color.lerp(vocabLearningBg, other.vocabLearningBg, t) ?? vocabLearningBg,
      vocabLearningInk: Color.lerp(vocabLearningInk, other.vocabLearningInk, t) ?? vocabLearningInk,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      successBorder: Color.lerp(successBorder, other.successBorder, t) ?? successBorder,
      error: Color.lerp(error, other.error, t) ?? error,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t) ?? errorSoft,
      errorBorder: Color.lerp(errorBorder, other.errorBorder, t) ?? errorBorder,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
    );
  }
}

/// Điểm truy cập trung tâm của Design System trong toàn ứng dụng.
abstract final class AppTheme {
  static AppDesignTokens tokens(BuildContext context) {
    return Theme.of(context).extension<AppDesignTokens>() ?? AppDesignTokens.light;
  }

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.accent,
      onPrimary: Colors.white,
      primaryContainer: AppColors.accentSoft,
      onPrimaryContainer: AppColors.accentHover,
      secondary: AppColors.inkSecondary,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.paperAlt,
      onSecondaryContainer: AppColors.ink,
      tertiary: AppColors.warning,
      onTertiary: Colors.white,
      tertiaryContainer: AppColors.warningSoft,
      onTertiaryContainer: AppColors.warning,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: AppColors.errorSoft,
      onErrorContainer: AppColors.error,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      surfaceContainerHighest: AppColors.paperAlt,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.hairlineStrong,
      outlineVariant: AppColors.hairline,
      shadow: Color(0x14141413),
      scrim: Color(0x66141413),
      inverseSurface: AppColors.ink,
      onInverseSurface: AppColors.paper,
      inversePrimary: Color(0xFF93C5FD),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.paper,
      canvasColor: AppColors.paper,
      textTheme: AppTypography.buildTextTheme(),
      extensions: const [AppDesignTokens.light],
      appBarTheme: AppBarTheme(
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: AppTypography.sectionTitle,
        shape: const Border(
          bottom: BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: AppElevation.none,
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: AppElevation.hairlineWidth,
        space: AppElevation.hairlineWidth,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.paperAlt,
        hintStyle: AppTypography.bodyUi.copyWith(color: AppColors.mutedLight),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        border: OutlineInputBorder(
          borderRadius: AppRadius.panel,
          borderSide: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.panel,
          borderSide: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.panel,
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.panel,
          borderSide: const BorderSide(color: AppColors.error, width: AppElevation.hairlineWidth),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.paperAlt,
        selectedColor: AppColors.ink,
        side: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.fullPill),
        labelStyle: AppTypography.metaLabel.copyWith(
          color: AppColors.inkSecondary,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppControlStyles.primaryButton(),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppControlStyles.secondaryOutlinedButton(),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          textStyle: AppTypography.labelStrong,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.accentSoft,
        elevation: AppElevation.none,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return AppTypography.metaLabel.copyWith(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.ink : AppColors.muted,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: AppElevation.none,
        backgroundColor: AppColors.ink,
        contentTextStyle: AppTypography.bodyUi.copyWith(color: Colors.white),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          side: BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
      ),
    );
  }
}
