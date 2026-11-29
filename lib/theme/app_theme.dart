import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'palettes.dart';

/// Zusätzliche Farben, die Material nicht abdeckt.
@immutable
class TriliquidColors extends ThemeExtension<TriliquidColors> {
  const TriliquidColors({
    required this.waterTop,
    required this.waterBottom,
    required this.card,
    required this.background,
    required this.success,
    required this.warmth,
  });

  final Color waterTop;
  final Color waterBottom;
  final Color card;
  final Color background;
  final Color success;
  final Color warmth;

  LinearGradient get waterGradient =>
      LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [waterTop, waterBottom]);

  @override
  TriliquidColors copyWith({
    Color? waterTop,
    Color? waterBottom,
    Color? card,
    Color? background,
    Color? success,
    Color? warmth,
  }) => TriliquidColors(
    waterTop: waterTop ?? this.waterTop,
    waterBottom: waterBottom ?? this.waterBottom,
    card: card ?? this.card,
    background: background ?? this.background,
    success: success ?? this.success,
    warmth: warmth ?? this.warmth,
  );

  @override
  TriliquidColors lerp(TriliquidColors? other, double t) {
    if (other == null) return this;
    return TriliquidColors(
      waterTop: Color.lerp(waterTop, other.waterTop, t)!,
      waterBottom: Color.lerp(waterBottom, other.waterBottom, t)!,
      card: Color.lerp(card, other.card, t)!,
      background: Color.lerp(background, other.background, t)!,
      success: Color.lerp(success, other.success, t)!,
      warmth: Color.lerp(warmth, other.warmth, t)!,
    );
  }
}

extension TriliquidThemeX on BuildContext {
  TriliquidColors get tl => Theme.of(this).extension<TriliquidColors>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static ThemeData build(Palette p, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final primary = dark ? p.primaryDark : p.primaryLight;
    final bg = dark ? p.bgDark : p.bgLight;
    final card = dark ? p.cardDark : p.cardLight;

    var scheme =
        ColorScheme.fromSeed(
          seedColor: p.seed,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: primary,
          surface: bg,
          surfaceContainerLowest: card,
          surfaceContainerLow: card,
          surfaceContainer: Color.alphaBlend(primary.withValues(alpha: dark ? 0.07 : 0.04), card),
          surfaceContainerHigh: Color.alphaBlend(primary.withValues(alpha: dark ? 0.11 : 0.07), card),
          surfaceContainerHighest: Color.alphaBlend(primary.withValues(alpha: dark ? 0.16 : 0.10), card),
        );
    if (dark) {
      scheme = scheme.copyWith(onSurface: const Color(0xFFE8EEFA), onSurfaceVariant: const Color(0xFF9EABC4));
    }

    final water = dark ? p.waterDark : p.waterLight;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Manrope',
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
    );

    final text = base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.5),
      displayMedium: base.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
      displaySmall: base.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineLarge: base.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    return base.copyWith(
      textTheme: text,
      extensions: [
        TriliquidColors(
          waterTop: water.$1,
          waterBottom: water.$2,
          card: card,
          background: bg,
          success: dark ? const Color(0xFF4ADE9B) : const Color(0xFF10B981),
          warmth: dark ? const Color(0xFFFFA45C) : const Color(0xFFFF7A2F),
        ),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w800),
        systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: dark ? 0.22 : 0.14),
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? primary : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? primary : scheme.onSurfaceVariant),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: dark ? const Color(0xFFE8EEFA) : const Color(0xFF0E1A31),
        contentTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w600,
          color: dark ? const Color(0xFF0E1A31) : Colors.white,
        ),
        actionTextColor: dark ? p.primaryLight : p.primaryDark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        labelStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700)),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: primary,
        thumbColor: primary,
        inactiveTrackColor: primary.withValues(alpha: 0.15),
        overlayColor: primary.withValues(alpha: 0.12),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded, size: 16) : null,
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        iconColor: primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
      ),
    );
  }
}
