import 'package:flutter/material.dart';

abstract final class OriginColors {
  static const bg = Color(0xFF0B1016);
  static const bgDeep = Color(0xFF070B10);
  static const raised = Color(0xFF151C24);
  static const surface = Color(0xF2121921);
  static const surfaceRaised = Color(0xFF1A232D);
  static const border = Color(0xFF27313B);
  static const borderStrong = Color(0xFF3A4652);
  static const text = Color(0xFFF4F7F6);
  static const secondary = Color(0xFFB8C3C1);
  static const muted = Color(0xFF81908E);
  static const signal = Color(0xFFD9FF55);
  static const accent = signal;
  static const accentLight = Color(0xFFE8FF96);
  static const accentDeep = Color(0xFF91AB2D);
  static const info = Color(0xFF50E8C1);
  static const cyan = Color(0xFF58BFFF);
  static const hot = Color(0xFFFF4D8D);
  static const warning = Color(0xFFFFC45C);
  static const danger = Color(0xFFFF6B7A);
  static const success = Color(0xFF67D99A);
}

abstract final class CompanionColors {
  static const accent = Color(0xFF50E8C1);
  static const accentLight = Color(0xFF9AF3DC);
  static const accentDeep = Color(0xFF1C8F7C);
}

abstract final class OriginTheme {
  static ThemeData dark() => _build(
    primary: OriginColors.signal,
    primaryLight: OriginColors.accentLight,
    secondary: OriginColors.info,
  );

  static ThemeData companion() => _build(
    primary: CompanionColors.accent,
    primaryLight: CompanionColors.accentLight,
    secondary: CompanionColors.accentLight,
  );

  static ThemeData _build({
    required Color primary,
    required Color primaryLight,
    required Color secondary,
  }) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
          surface: OriginColors.surface,
          error: OriginColors.danger,
        ).copyWith(
          primary: primary,
          onPrimary: OriginColors.bgDeep,
          primaryContainer: primaryLight,
          onPrimaryContainer: OriginColors.bgDeep,
          secondary: secondary,
          onSecondary: OriginColors.bgDeep,
          surface: OriginColors.surface,
          onSurface: OriginColors.text,
          outline: OriginColors.borderStrong,
        );

    const compactShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(9)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: OriginColors.bg,
      colorScheme: scheme,
      splashColor: primary.withValues(alpha: .15),
      highlightColor: primary.withValues(alpha: .08),
      fontFamilyFallback: const [
        'PingFang SC',
        'Microsoft YaHei',
        'Noto Sans CJK SC',
      ],
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: OriginColors.text,
          fontSize: 28,
          height: 1.16,
          fontWeight: FontWeight.w900,
        ),
        headlineMedium: TextStyle(
          color: OriginColors.text,
          fontSize: 23,
          height: 1.22,
          fontWeight: FontWeight.w900,
        ),
        titleLarge: TextStyle(
          color: OriginColors.text,
          fontSize: 18,
          height: 1.3,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: TextStyle(
          color: OriginColors.text,
          fontSize: 16,
          height: 1.35,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(
          color: OriginColors.text,
          fontSize: 15,
          height: 1.55,
          fontWeight: FontWeight.w500,
        ),
        bodyMedium: TextStyle(
          color: OriginColors.secondary,
          fontSize: 14,
          height: 1.55,
        ),
        bodySmall: TextStyle(
          color: OriginColors.muted,
          fontSize: 12,
          height: 1.45,
        ),
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: OriginColors.bgDeep,
        foregroundColor: OriginColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 60,
        titleSpacing: 4,
        titleTextStyle: TextStyle(
          color: OriginColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
      dividerColor: const Color(0xFF232E3C),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF111822),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: Color(0xFF324052)),
        ),
        titleTextStyle: TextStyle(
          color: OriginColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
        contentTextStyle: TextStyle(
          color: OriginColors.secondary,
          fontSize: 14,
          height: 1.5,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF111822),
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF3E4D5F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          side: BorderSide(color: Color(0xFF324052)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: const Color(0xFF1B2430),
        circularTrackColor: const Color(0xFF1B2430),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF17202C),
        labelStyle: const TextStyle(color: OriginColors.secondary),
        floatingLabelStyle: TextStyle(
          color: primary,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: const TextStyle(color: OriginColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF283444)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF283444)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: OriginColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: OriginColors.danger, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: OriginColors.raised,
        selectedColor: primary,
        disabledColor: const Color(0xFF202830),
        side: const BorderSide(color: OriginColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        labelStyle: const TextStyle(
          color: OriginColors.secondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: OriginColors.bgDeep,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: primary,
          foregroundColor: OriginColors.bgDeep,
          disabledBackgroundColor: const Color(0xFF313B32),
          disabledForegroundColor: OriginColors.muted,
          shape: compactShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: OriginColors.text,
          side: const BorderSide(color: OriginColors.borderStrong),
          shape: compactShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: primary,
          shape: compactShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(OriginColors.bgDeep),
        side: const BorderSide(color: OriginColors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : OriginColors.borderStrong,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? OriginColors.bgDeep
              : OriginColors.muted,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: OriginColors.surfaceRaised,
        contentTextStyle: TextStyle(
          color: OriginColors.text,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: OriginColors.borderStrong),
        ),
      ),
    );
  }
}
