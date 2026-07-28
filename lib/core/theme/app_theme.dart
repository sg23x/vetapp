import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// The app's design system — "Everpine".
///
/// Deep pine green + warm linen neutrals, with terracotta and honey accents.
/// Fraunces (a warm display serif) carries headlines; Manrope carries UI text.
/// Both are bundled in assets/fonts, so nothing is fetched at runtime.
class AppTheme {
  AppTheme._();

  static const String displayFont = 'Fraunces';
  static const String bodyFont = 'Manrope';

  // ── Brand anchors ─────────────────────────────────────────────────────
  static const Color pine = Color(0xFF136B52); // primary brand green
  static const Color pineDeep = Color(0xFF0B4A38);
  static const Color pineDeepest = Color(0xFF07352A);
  static const Color mint = Color(0xFF8CD9BA);
  static const Color gold = Color(0xFFE2B54B);

  /// Back-compat alias — earlier code seeded Material from this colour.
  static const Color seed = pine;

  // ── Status colours (light/dark pairs, see [statusColor]) ─────────────
  static const Color overdue = Color(0xFFBC3A2B); // warm signal red
  static const Color overdueDark = Color(0xFFFF9B8D);
  static const Color due = Color(0xFFA07000); // deep honey amber
  static const Color dueDark = Color(0xFFF2C55C);

  static ThemeData light() => _build(_lightScheme, _lightAccents);
  static ThemeData dark() => _build(_darkScheme, _darkAccents);

  // ── Colour schemes (hand-tuned, not seed-generated) ───────────────────

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: pine,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFC9EDDC),
    onPrimaryContainer: Color(0xFF08301F),
    secondary: Color(0xFF54705F),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFD9E8DC),
    onSecondaryContainer: Color(0xFF16271C),
    tertiary: Color(0xFFAC5B32),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFFDCC6),
    onTertiaryContainer: Color(0xFF391A0A),
    error: Color(0xFFB3251E),
    onError: Colors.white,
    errorContainer: Color(0xFFFFDAD5),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFFAF6EF),
    onSurface: Color(0xFF201D17),
    onSurfaceVariant: Color(0xFF56534A),
    surfaceDim: Color(0xFFE4DFD3),
    surfaceBright: Color(0xFFFFFDF8),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF5F0E6),
    surfaceContainer: Color(0xFFF0EADF),
    surfaceContainerHigh: Color(0xFFEAE4D7),
    surfaceContainerHighest: Color(0xFFE4DDCE),
    outline: Color(0xFF7E7A6E),
    outlineVariant: Color(0xFFDCD5C5),
    shadow: Color(0xFF2B2A26),
    scrim: Colors.black,
    inverseSurface: Color(0xFF33312A),
    onInverseSurface: Color(0xFFF5F0E6),
    inversePrimary: mint,
    surfaceTint: Colors.transparent,
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: mint,
    onPrimary: Color(0xFF05301F),
    primaryContainer: Color(0xFF0E4A38),
    onPrimaryContainer: Color(0xFFACEFD2),
    secondary: Color(0xFFB4CBBB),
    onSecondary: Color(0xFF20362A),
    secondaryContainer: Color(0xFF354B3D),
    onSecondaryContainer: Color(0xFFD0E7D6),
    tertiary: Color(0xFFEFB08C),
    onTertiary: Color(0xFF48200B),
    tertiaryContainer: Color(0xFF6E3416),
    onTertiaryContainer: Color(0xFFFFDCC6),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD5),
    surface: Color(0xFF10140F),
    onSurface: Color(0xFFE6E4D9),
    onSurfaceVariant: Color(0xFFA5A899),
    surfaceDim: Color(0xFF10140F),
    surfaceBright: Color(0xFF363C34),
    surfaceContainerLowest: Color(0xFF0B0F0A),
    surfaceContainerLow: Color(0xFF171C16),
    surfaceContainer: Color(0xFF1B211A),
    surfaceContainerHigh: Color(0xFF232A21),
    surfaceContainerHighest: Color(0xFF2C342A),
    outline: Color(0xFF8D9186),
    outlineVariant: Color(0xFF3C453B),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFFE6E4D9),
    onInverseSurface: Color(0xFF2E332C),
    inversePrimary: pine,
    surfaceTint: Colors.transparent,
  );

  static const BrandAccents _lightAccents = BrandAccents(
    hero: [pineDeepest, pineDeep, Color(0xFF1D7A5D)],
    onHero: Colors.white,
    onHeroMuted: Color(0xCCFFFFFF),
    gold: gold,
    success: Color(0xFF2E7D4F),
  );

  static const BrandAccents _darkAccents = BrandAccents(
    hero: [Color(0xFF06251C), Color(0xFF0B3A2C), Color(0xFF14563F)],
    onHero: Colors.white,
    onHeroMuted: Color(0xCCFFFFFF),
    gold: Color(0xFFEBC367),
    success: Color(0xFF7CC99A),
  );

  /// The colour used for a due/overdue signal, tuned per brightness so it
  /// stays readable on both linen and forest-dark surfaces.
  static Color statusColor(Color lightColor, Brightness brightness) {
    if (brightness == Brightness.light) return lightColor;
    if (lightColor == overdue) return overdueDark;
    if (lightColor == due) return dueDark;
    return lightColor;
  }

  // ── Typography ────────────────────────────────────────────────────────

  static TextTheme _textTheme(ColorScheme scheme) {
    final ink = scheme.onSurface;
    TextStyle serif(double size, FontWeight weight,
            {double? height, double spacing = 0}) =>
        TextStyle(
          fontFamily: displayFont,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: ink,
        );
    TextStyle sans(double size, FontWeight weight,
            {double? height, double spacing = 0, Color? color}) =>
        TextStyle(
          fontFamily: bodyFont,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? ink,
        );

    return TextTheme(
      displayLarge: serif(52, FontWeight.w700, height: 1.05, spacing: -1),
      displayMedium: serif(42, FontWeight.w700, height: 1.08, spacing: -0.8),
      displaySmall: serif(34, FontWeight.w700, height: 1.1, spacing: -0.5),
      headlineLarge: serif(30, FontWeight.w700, height: 1.14, spacing: -0.4),
      headlineMedium: serif(26, FontWeight.w600, height: 1.18, spacing: -0.3),
      headlineSmall: serif(23, FontWeight.w600, height: 1.2, spacing: -0.2),
      titleLarge: serif(20, FontWeight.w600, height: 1.25, spacing: -0.1),
      titleMedium: sans(16, FontWeight.w700, height: 1.35),
      titleSmall: sans(13, FontWeight.w700, height: 1.35, spacing: 0.15),
      bodyLarge: sans(16, FontWeight.w500, height: 1.5),
      bodyMedium: sans(14, FontWeight.w500, height: 1.45),
      bodySmall:
          sans(12, FontWeight.w500, height: 1.4, color: scheme.onSurfaceVariant),
      labelLarge: sans(15, FontWeight.w700, spacing: 0.2),
      labelMedium: sans(12, FontWeight.w700, spacing: 0.3),
      labelSmall: sans(11, FontWeight.w700, spacing: 0.5),
    );
  }

  // ── Theme assembly ────────────────────────────────────────────────────

  static ThemeData _build(ColorScheme scheme, BrandAccents accents) {
    final isLight = scheme.brightness == Brightness.light;
    final text = _textTheme(scheme);
    // Cards & panels sit on linen in light mode (white pops), and rise a
    // step above the forest-dark background in dark mode.
    final cardColor =
        isLight ? scheme.surfaceContainerLowest : scheme.surfaceContainerLow;
    final fieldFill =
        isLight ? scheme.surfaceContainerLowest : scheme.surfaceContainerHigh;
    final hairline = scheme.outlineVariant.withValues(alpha: isLight ? 0.8 : 1);

    OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: scheme.onSurface,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
        actionsIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: hairline),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        hoverColor: Colors.transparent,
        border: inputBorder(hairline),
        enabledBorder: inputBorder(hairline),
        focusedBorder: inputBorder(scheme.primary, width: 1.8),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, width: 1.8),
        labelStyle: TextStyle(
          fontFamily: bodyFont,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
        hintStyle: TextStyle(
          fontFamily: bodyFont,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Height 52, natural width. (Size.fromHeight forces INFINITE min
          // width, which lays out fine in a stretch Column but breaks any
          // FilledButton placed in a Row — e.g. the vet search bar. Full-width
          // buttons get their width from CrossAxisAlignment.stretch /
          // ListView, not from here.)
          minimumSize: const Size(64, 52),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.55)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.labelLarge?.copyWith(fontSize: 14.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: text.labelLarge?.copyWith(fontSize: 14),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        highlightElevation: 3,
        extendedTextStyle: text.labelLarge?.copyWith(fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: hairline),
        backgroundColor: cardColor,
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          foregroundColor: scheme.onSurfaceVariant,
          backgroundColor: isLight ? cardColor : Colors.transparent,
          side: BorderSide(color: hairline),
          textStyle: text.labelLarge?.copyWith(fontSize: 13.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          visualDensity: VisualDensity.comfortable,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.onSurface,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: text.labelLarge?.copyWith(fontSize: 14),
        unselectedLabelStyle: text.labelLarge
            ?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: hairline,
        overlayColor:
            WidgetStatePropertyAll(scheme.primary.withValues(alpha: 0.06)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor:
            isLight ? scheme.surfaceBright : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.headlineSmall?.copyWith(fontSize: 21),
        contentTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor:
            isLight ? scheme.surfaceBright : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        headerHeadlineStyle: text.headlineMedium,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor:
            isLight ? scheme.surfaceBright : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isLight ? scheme.surface : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor:
            isLight ? scheme.surface : scheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        dragHandleColor: scheme.outlineVariant,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: scheme.inversePrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        elevation: 3,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isLight ? scheme.surfaceBright : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.bodyMedium,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      ),
      dividerTheme: DividerThemeData(color: hairline, thickness: 1),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: scheme.outline, width: 1.6),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(8),
        thumbColor:
            WidgetStatePropertyAll(scheme.outline.withValues(alpha: 0.45)),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: RoundedRectangleBorder(side: BorderSide.none),
        collapsedShape: RoundedRectangleBorder(side: BorderSide.none),
      ),
      extensions: [accents],
    );
  }
}

/// Brand extras that don't fit [ColorScheme]: the hero gradient used on
/// splash/login/Pet ID surfaces, plus semantic accent colours.
@immutable
class BrandAccents extends ThemeExtension<BrandAccents> {
  /// Deep-pine gradient stops (dark → light), used for hero panels.
  final List<Color> hero;
  final Color onHero;
  final Color onHeroMuted;
  final Color gold;
  final Color success;

  const BrandAccents({
    required this.hero,
    required this.onHero,
    required this.onHeroMuted,
    required this.gold,
    required this.success,
  });

  LinearGradient get heroGradient => LinearGradient(
        colors: hero,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  @override
  BrandAccents copyWith({
    List<Color>? hero,
    Color? onHero,
    Color? onHeroMuted,
    Color? gold,
    Color? success,
  }) =>
      BrandAccents(
        hero: hero ?? this.hero,
        onHero: onHero ?? this.onHero,
        onHeroMuted: onHeroMuted ?? this.onHeroMuted,
        gold: gold ?? this.gold,
        success: success ?? this.success,
      );

  @override
  BrandAccents lerp(ThemeExtension<BrandAccents>? other, double t) {
    if (other is! BrandAccents) return this;
    List<Color> lerpList(List<Color> a, List<Color> b) => [
          for (var i = 0; i < a.length; i++)
            Color.lerp(a[i], b[i < b.length ? i : b.length - 1], t)!,
        ];
    return BrandAccents(
      hero: lerpList(hero, other.hero),
      onHero: Color.lerp(onHero, other.onHero, t)!,
      onHeroMuted: Color.lerp(onHeroMuted, other.onHeroMuted, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

/// Ergonomic access to [BrandAccents]: `context.accents.heroGradient`.
extension BrandAccentsX on BuildContext {
  BrandAccents get accents => Theme.of(this).extension<BrandAccents>()!;
}
