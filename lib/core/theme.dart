import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class OriginColors {
  // === 画布与表面层级（清爽通透亮色电竞体系） ===
  static const bg = Color(0xFFF6F8FB);
  static const canvas = bg;
  static const deck = Color(0xFFEDF1F7);
  // 保留 bgDeep 为深炭黑文字色（#111827），兼容既有浅亮底按钮上 `color: OriginColors.bgDeep` 的高对比深字语义。
  static const bgDeep = Color(0xFF111827);
  static const ink = Color(0xFF111827);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceRaised = Color(0xFFFFFFFF);
  static const raised = Color(0xFFF2F5F9);
  static const inputFill = Color(0xFFF4F6FA);
  static const pressed = Color(0xFFE7ECF3);
  static const divider = Color(0xFFEEF2F6);
  static const border = Color(0xFFE4EAF1);
  static const borderInput = Color(0xFFCFD8E3);
  static const borderStrong = Color(0xFF94A3B8);

  // === 文字明度阶差 ===
  static const text = Color(0xFF111827);
  static const secondary = Color(0xFF4B5563);
  static const muted = Color(0xFF6B7280);
  static const disabledText = Color(0xFF9CA3AF);
  static const disabledFill = Color(0xFFE5E7EB);

  // === 玩家端品牌强调色（活力青柠实底 + 深橄榄绿高对比文字） ===
  static const signal = Color(0xFFC8F53B);
  static const signalPressed = Color(0xFFB2E222);
  static const limeBorder = Color(0x384A7A00);
  static const limeWash = Color(0xFFF7FDE8);
  static const limeTint = Color(0xFFEAFCD0);
  static const limeSoft = Color(0xFFF2FCD0);
  static const limeSoftBorder = Color(0xFFC5E86C);
  static const limeGlow = Color(0x2E84CC16);
  static const accent = Color(0xFF4A7A00);
  static const accentLight = Color(0xFF65A30D);
  static const accentDeep = Color(0xFF365A00);

  // === 客服、频道与语义色（亮色高可读校准） ===
  static const info = Color(0xFF0D9488);
  static const infoDeep = Color(0xFF0F766E);
  static const infoSoft = Color(0xFFE6F7F5);
  static const infoBorder = Color(0xFF99F6E4);
  static const mintWash = Color(0xFFF0FDFA);
  static const cyan = Color(0xFF0284C7);
  static const cyanSoft = Color(0xFFF0F9FF);
  static const cyanBorder = Color(0xFFBAE6FD);
  static const violet = Color(0xFF7C3AED);
  static const violetSoft = Color(0xFFF5F3FF);
  static const violetBorder = Color(0xFFDDD6FE);
  static const hot = Color(0xFFE11D48);
  static const hotSoft = Color(0xFFFFF1F2);
  static const hotBorder = Color(0xFFFECDD3);
  static const hotDot = Color(0xFFF43F5E);
  static const warning = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFFFBEB);
  static const warningBorder = Color(0xFFFDE68A);
  static const gold = Color(0xFFD97706);
  static const goldDeep = Color(0xFFA16207);
  static const goldSoft = Color(0xFFFEFCE8);
  static const goldBorder = Color(0xFFFDE047);
  static const danger = Color(0xFFDC2626);
  static const dangerSoft = Color(0xFFFEF2F2);
  static const dangerBorder = Color(0xFFFECACA);
  static const success = Color(0xFF15803D);
  static const successSoft = Color(0xFFECFDF3);
  static const successBorder = Color(0xFFBBF7D0);

  // === 轻盈冷灰投影与遮罩 ===
  static const cardShadow = Color(0x0B0F172A);
  static const cardShadowSoft = Color(0x060F172A);
  static const elevatedShadow = Color(0x160F172A);
  static const barrier = Color(0x660F172A);
}

abstract final class CompanionColors {
  static const accent = Color(0xFF0D9488);
  static const accentLight = Color(0xFF14B8A6);
  static const accentDeep = Color(0xFF0F766E);
  static const soft = Color(0xFFE6F7F5);
  static const softBorder = Color(0xFF99F6E4);
}

abstract final class OriginTheme {
  static ThemeData light() => _build(
    primary: OriginColors.accent,
    onPrimary: Colors.white,
    primaryContainer: OriginColors.signal,
    onPrimaryContainer: OriginColors.ink,
    secondary: OriginColors.info,
    onSecondary: Colors.white,
    ctaFill: OriginColors.signal,
    ctaOnFill: OriginColors.ink,
    ctaBorder: OriginColors.limeBorder,
    textAccent: OriginColors.accent,
    switchTrackActive: OriginColors.accent,
    switchThumbActive: Colors.white,
  );

  /// 兼容既有测试与调用入口，统一返回亮色活力电竞主题。
  static ThemeData dark() => light();

  static ThemeData companion() => _build(
    primary: CompanionColors.accent,
    onPrimary: Colors.white,
    primaryContainer: CompanionColors.soft,
    onPrimaryContainer: CompanionColors.accentDeep,
    secondary: CompanionColors.accentDeep,
    onSecondary: Colors.white,
    ctaFill: CompanionColors.accent,
    ctaOnFill: Colors.white,
    ctaBorder: null,
    textAccent: CompanionColors.accentDeep,
    switchTrackActive: CompanionColors.accent,
    switchThumbActive: Colors.white,
  );

  static ThemeData _build({
    required Color primary,
    required Color onPrimary,
    required Color primaryContainer,
    required Color onPrimaryContainer,
    required Color secondary,
    required Color onSecondary,
    required Color ctaFill,
    required Color ctaOnFill,
    required Color? ctaBorder,
    required Color textAccent,
    required Color switchTrackActive,
    required Color switchThumbActive,
  }) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          surface: OriginColors.surface,
          error: OriginColors.danger,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: primaryContainer,
          onPrimaryContainer: onPrimaryContainer,
          secondary: secondary,
          onSecondary: onSecondary,
          surface: OriginColors.surface,
          onSurface: OriginColors.text,
          surfaceContainerLowest: OriginColors.surface,
          surfaceContainerLow: OriginColors.bg,
          surfaceContainer: OriginColors.raised,
          surfaceContainerHigh: OriginColors.deck,
          surfaceContainerHighest: OriginColors.border,
          outline: OriginColors.borderInput,
          outlineVariant: OriginColors.border,
          error: OriginColors.danger,
          onError: Colors.white,
        );

    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    final ctaPressed = ctaFill == OriginColors.signal
        ? OriginColors.signalPressed
        : CompanionColors.accentDeep;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: OriginColors.bg,
      canvasColor: OriginColors.bg,
      colorScheme: scheme,
      splashColor: primary.withValues(alpha: .08),
      highlightColor: primary.withValues(alpha: .04),
      fontFamilyFallback: const [
        'Noto Sans',
        'Noto Sans CJK SC',
        'PingFang SC',
        'Microsoft YaHei',
      ],
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: OriginColors.text,
          fontSize: 28,
          height: 1.18,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.35,
        ),
        headlineMedium: TextStyle(
          color: OriginColors.text,
          fontSize: 23,
          height: 1.22,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.25,
        ),
        titleLarge: TextStyle(
          color: OriginColors.text,
          fontSize: 18,
          height: 1.3,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.15,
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
        backgroundColor: OriginColors.surface,
        foregroundColor: OriginColors.text,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 56,
        titleSpacing: 6,
        titleTextStyle: TextStyle(
          color: OriginColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.15,
        ),
      ),
      dividerColor: OriginColors.divider,
      dividerTheme: const DividerThemeData(
        color: OriginColors.divider,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: OriginColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: OriginColors.elevatedShadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: OriginColors.border),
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
        backgroundColor: OriginColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: OriginColors.barrier,
        dragHandleColor: OriginColors.borderInput,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: OriginColors.border),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: OriginColors.deck,
        circularTrackColor: OriginColors.deck,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: OriginColors.inputFill,
        labelStyle: const TextStyle(color: OriginColors.secondary),
        floatingLabelStyle: TextStyle(
          color: textAccent,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: const TextStyle(color: OriginColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: OriginColors.borderInput),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: OriginColors.borderInput),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: OriginColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: OriginColors.danger, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: OriginColors.surface,
        selectedColor: ctaFill,
        disabledColor: OriginColors.disabledFill,
        side: const BorderSide(color: OriginColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          color: OriginColors.secondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: TextStyle(
          color: ctaOnFill,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return OriginColors.disabledFill;
            }
            if (states.contains(WidgetState.pressed)) {
              return ctaPressed;
            }
            return ctaFill;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return OriginColors.disabledText;
            }
            return ctaOnFill;
          }),
          elevation: const WidgetStatePropertyAll(0),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled) || ctaBorder == null) {
              return BorderSide.none;
            }
            return BorderSide(color: ctaBorder);
          }),
          shape: const WidgetStatePropertyAll(buttonShape),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: OriginColors.surface,
          foregroundColor: OriginColors.text,
          side: const BorderSide(color: OriginColors.borderInput),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: textAccent,
          shape: buttonShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : OriginColors.surface,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: OriginColors.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? switchTrackActive
              : OriginColors.borderInput,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? switchThumbActive
              : Colors.white,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: OriginColors.surface,
        contentTextStyle: TextStyle(
          color: OriginColors.text,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: OriginColors.border),
        ),
      ),
    );
  }
}
