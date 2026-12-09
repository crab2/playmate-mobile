import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 俱乐部动态等级 3D 金属色板与徽章配色令牌，与 PC 客户端 `memberLevelVisual.ts` 一致。
class MemberMetallicPalette {
  const MemberMetallicPalette({
    required this.baseHex,
    required this.baseColor,
    required this.specular,
    required this.highlight,
    required this.light,
    required this.mid,
    required this.warm,
    required this.dark,
    required this.deep,
    required this.glow,
    required this.isObsidian,
    required this.darkText,
    required this.darkBorder,
    required this.darkBgStart,
    required this.darkBgEnd,
    required this.lightText,
    required this.lightBorder,
    required this.lightBgStart,
    required this.lightBgEnd,
    required this.crestBorderDark,
    required this.crestBgDarkStart,
    required this.crestBgDarkEnd,
    required this.crestBorderLight,
    required this.crestBgLightStart,
    required this.crestBgLightEnd,
  });

  final String baseHex;
  final Color baseColor;
  final Color specular;
  final Color highlight;
  final Color light;
  final Color mid;
  final Color warm;
  final Color dark;
  final Color deep;
  final Color glow;
  final bool isObsidian;
  final Color darkText;
  final Color darkBorder;
  final Color darkBgStart;
  final Color darkBgEnd;
  final Color lightText;
  final Color lightBorder;
  final Color lightBgStart;
  final Color lightBgEnd;
  final Color crestBorderDark;
  final Color crestBgDarkStart;
  final Color crestBgDarkEnd;
  final Color crestBorderLight;
  final Color crestBgLightStart;
  final Color crestBgLightEnd;
}

const _ordinaryFallbackHex = '#8c8c8c';
const _memberFallbackHex = '#b7791f';
final _hex6Pattern = RegExp(r'^#[0-9a-fA-F]{6}$');

double _clamp(double value, double min, double max) =>
    math.max(min, math.min(max, value));

Color _hexToColor(String hex) {
  final clean = hex.replaceAll('#', '').trim();
  final full = clean.length == 3
      ? clean.split('').map((c) => '$c$c').join()
      : clean.padRight(6, '0').substring(0, 6);
  final value = int.tryParse(full, radix: 16) ?? 0x8c8c8c;
  return Color(0xFF000000 | value);
}

String _colorToHex(Color color) {
  final r = ((color.r * 255.0).round().clamp(0, 255))
      .toRadixString(16)
      .padLeft(2, '0');
  final g = ((color.g * 255.0).round().clamp(0, 255))
      .toRadixString(16)
      .padLeft(2, '0');
  final b = ((color.b * 255.0).round().clamp(0, 255))
      .toRadixString(16)
      .padLeft(2, '0');
  return '#$r$g$b';
}

Color _alpha(Color color, double opacity) =>
    color.withValues(alpha: _clamp(opacity, 0, 1));

Color _mixColor(Color a, Color b, double weightB) {
  final w = _clamp(weightB, 0, 1);
  return Color.fromARGB(
    255,
    ((a.r * (1 - w) + b.r * w) * 255.0).round().clamp(0, 255),
    ((a.g * (1 - w) + b.g * w) * 255.0).round().clamp(0, 255),
    ((a.b * (1 - w) + b.b * w) * 255.0).round().clamp(0, 255),
  );
}

({double h, double s, double l}) _colorToHsl(Color color) {
  final rn = color.r;
  final gn = color.g;
  final bn = color.b;
  final max = math.max(rn, math.max(gn, bn));
  final min = math.min(rn, math.min(gn, bn));
  var h = 0.0;
  var s = 0.0;
  final l = (max + min) / 2.0;
  if (max != min) {
    final d = max - min;
    s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min);
    if (max == rn) {
      h = (gn - bn) / d + (gn < bn ? 6.0 : 0.0);
    } else if (max == gn) {
      h = (bn - rn) / d + 2.0;
    } else {
      h = (rn - gn) / d + 4.0;
    }
    h *= 60.0;
  }
  return (h: h, s: s, l: l);
}

Color _hslToColor(double h, double s, double l) {
  final hue = ((h % 360.0) + 360.0) % 360.0;
  final sat = _clamp(s, 0, 1);
  final light = _clamp(l, 0, 1);
  final c = (1.0 - (2.0 * light - 1.0).abs()) * sat;
  final x = c * (1.0 - (((hue / 60.0) % 2.0) - 1.0).abs());
  final m = light - c / 2.0;
  var r1 = 0.0;
  var g1 = 0.0;
  var b1 = 0.0;
  if (hue < 60.0) {
    r1 = c;
    g1 = x;
  } else if (hue < 120.0) {
    r1 = x;
    g1 = c;
  } else if (hue < 180.0) {
    g1 = c;
    b1 = x;
  } else if (hue < 240.0) {
    g1 = x;
    b1 = c;
  } else if (hue < 300.0) {
    r1 = x;
    b1 = c;
  } else {
    r1 = c;
    b1 = x;
  }
  return Color.fromARGB(
    255,
    ((r1 + m) * 255.0).round().clamp(0, 255),
    ((g1 + m) * 255.0).round().clamp(0, 255),
    ((b1 + m) * 255.0).round().clamp(0, 255),
  );
}

/// 校验并归一运营端动态配置的 6 位十六进制标识颜色。
String resolveMemberBadgeHex(String? badgeColor, [int? levelCode]) {
  final trimmed = badgeColor?.trim() ?? '';
  if (_hex6Pattern.hasMatch(trimmed)) return trimmed.toLowerCase();
  return levelCode == 0 ? _ordinaryFallbackHex : _memberFallbackHex;
}

/// 根据运营端任意动态 badgeColor 实时演算 8 阶 3D 电镀金属色板与双主题徽章配色令牌。
MemberMetallicPalette deriveMemberMetallicPalette(
  String? badgeColor, [
  int? levelCode,
]) {
  final baseHex = resolveMemberBadgeHex(badgeColor, levelCode);
  final baseColor = _hexToColor(baseHex);
  final hsl = _colorToHsl(baseColor);

  // 1) 极暗色（黑金 / 墨蓝黑 / 黑曜）：保留深邃基底并赋予高对比鎏金/冰银高光。
  if (hsl.l < 0.22) {
    final isCoolDark = hsl.s >= 0.16 && hsl.h >= 165.0 && hsl.h <= 290.0;
    final accentHue = isCoolDark ? hsl.h : 41.0;
    final accentSat = isCoolDark ? _clamp(hsl.s * 0.85, 0.35, 0.72) : 0.72;
    final lightAccent = _hslToColor(accentHue, accentSat, 0.62);
    final highlightAccent = _hslToColor(
      accentHue,
      _clamp(accentSat * 0.9, 0.25, 0.82),
      0.82,
    );
    final specularAccent = _mixColor(highlightAccent, Colors.white, 0.76);
    final mid = _mixColor(baseColor, lightAccent, 0.32);
    final warm = _mixColor(baseColor, lightAccent, 0.18);
    final dark = _mixColor(baseColor, const Color(0xFF0D0B08), 0.45);
    const deep = Color(0xFF090705);
    final glow = lightAccent;
    final lightTone = _mixColor(baseColor, lightAccent, 0.35);

    return MemberMetallicPalette(
      baseHex: baseHex,
      baseColor: baseColor,
      specular: specularAccent,
      highlight: highlightAccent,
      light: lightAccent,
      mid: mid,
      warm: warm,
      dark: dark,
      deep: deep,
      glow: glow,
      isObsidian: true,
      darkText: highlightAccent,
      darkBorder: _alpha(lightAccent, 0.44),
      darkBgStart: _alpha(dark, 0.92),
      darkBgEnd: _alpha(warm, 0.78),
      lightText: _mixColor(baseColor, const Color(0xFF1C1710), 0.2),
      lightBorder: _alpha(lightTone, 0.45),
      lightBgStart: _alpha(lightAccent, 0.18),
      lightBgEnd: _alpha(baseColor, 0.10),
      crestBorderDark: _alpha(lightAccent, 0.48),
      crestBgDarkStart: _alpha(lightAccent, 0.20),
      crestBgDarkEnd: _alpha(dark, 0.72),
      crestBorderLight: _alpha(lightTone, 0.42),
      crestBgLightStart: _alpha(lightAccent, 0.22),
      crestBgLightEnd: _alpha(baseColor, 0.10),
    );
  }

  // 2) 低饱和度灰银态（如普通用户 #8c8c8c、铂银 #a6b0bc）：保持纯正拉丝银金属。
  if (hsl.s < 0.1) {
    final mid = _hslToColor(hsl.h, hsl.s, _clamp(hsl.l, 0.50, 0.64));
    final warm = _hslToColor(hsl.h, hsl.s, _clamp(hsl.l - 0.10, 0.38, 0.52));
    final dark = _mixColor(warm, const Color(0xFF1C212B), 0.52);
    final deep = _mixColor(warm, const Color(0xFF0E1117), 0.76);
    final light = _mixColor(mid, Colors.white, 0.36);
    final highlight = _mixColor(mid, const Color(0xFFF8FAFC), 0.68);
    const specular = Colors.white;

    return MemberMetallicPalette(
      baseHex: baseHex,
      baseColor: baseColor,
      specular: specular,
      highlight: highlight,
      light: light,
      mid: mid,
      warm: warm,
      dark: dark,
      deep: deep,
      glow: light,
      isObsidian: false,
      darkText: const Color(0xFFD5DDE8),
      darkBorder: _alpha(light, 0.34),
      darkBgStart: _alpha(mid, 0.18),
      darkBgEnd: _alpha(dark, 0.26),
      lightText: const Color(0xFF475467),
      lightBorder: _alpha(warm, 0.36),
      lightBgStart: _alpha(mid, 0.14),
      lightBgEnd: _alpha(mid, 0.06),
      crestBorderDark: _alpha(light, 0.34),
      crestBgDarkStart: _alpha(light, 0.18),
      crestBgDarkEnd: _alpha(dark, 0.14),
      crestBorderLight: _alpha(warm, 0.32),
      crestBgLightStart: _alpha(mid, 0.16),
      crestBgLightEnd: _alpha(mid, 0.05),
    );
  }

  // 3) 标准与高明度彩色金属态：完整忠实运营端所选色相。
  final sat = _clamp(hsl.s * 1.06, 0.26, 0.88);
  final midL = hsl.l > 0.76 ? 0.56 : _clamp(hsl.l, 0.42, 0.60);
  final mid = _hslToColor(hsl.h, sat, midL);
  final warm = _hslToColor(
    hsl.h - 5.0,
    _clamp(sat * 1.12, 0.24, 0.92),
    _clamp(midL - 0.11, 0.28, 0.48),
  );
  final specular = _mixColor(mid, const Color(0xFFFFFDF7), 0.88);
  final highlight = _mixColor(mid, const Color(0xFFFFF8EB), 0.56);
  final light = _mixColor(mid, Colors.white, 0.28);
  final dark = _mixColor(warm, const Color(0xFF160B05), 0.56);
  final deep = _mixColor(warm, const Color(0xFF0A0502), 0.78);

  final isHighLuminanceHue = hsl.h >= 38.0 && hsl.h <= 178.0;
  final lightTextL = isHighLuminanceHue ? 0.27 : 0.33;
  final darkText = _hslToColor(hsl.h, _clamp(sat * 0.88, 0.34, 0.82), 0.80);
  final lightText = _hslToColor(
    hsl.h,
    _clamp(sat * 0.95, 0.36, 0.86),
    lightTextL,
  );

  return MemberMetallicPalette(
    baseHex: baseHex,
    baseColor: baseColor,
    specular: specular,
    highlight: highlight,
    light: light,
    mid: mid,
    warm: warm,
    dark: dark,
    deep: deep,
    glow: mid,
    isObsidian: false,
    darkText: darkText,
    darkBorder: _alpha(light, 0.38),
    darkBgStart: _alpha(mid, 0.22),
    darkBgEnd: _alpha(dark, 0.28),
    lightText: lightText,
    lightBorder: _alpha(warm, 0.38),
    lightBgStart: _alpha(mid, 0.14),
    lightBgEnd: _alpha(mid, 0.05),
    crestBorderDark: _alpha(light, 0.42),
    crestBgDarkStart: _alpha(mid, 0.24),
    crestBgDarkEnd: _alpha(dark, 0.14),
    crestBorderLight: _alpha(warm, 0.36),
    crestBgLightStart: _alpha(mid, 0.18),
    crestBgLightEnd: _alpha(mid, 0.06),
  );
}

/// 辅助导出十六进制字符串以供调试与断言。
String colorToHexForTest(Color color) => _colorToHex(color);

/// 动态推算图标装饰层级（0=纯净, 1=微光晕, 2=锐利星芒, 3=至尊微冠），与 PC 一致。
int resolveMemberOrnament({
  int? levelCode,
  int? levelRank,
  String? badgeColor,
  int? tierIndex,
  int? paidLevelCount,
  bool isMaxLevel = false,
  required double size,
  int? override,
}) {
  if (override != null) return override.clamp(0, 3);
  if (!size.isNaN && size <= 24) return 0;
  if (levelCode == 0) return 0;
  if (isMaxLevel) return 3;
  if (tierIndex != null && paidLevelCount != null && paidLevelCount > 0) {
    if (tierIndex <= 0) return 0;
    if (tierIndex >= paidLevelCount) return 3;
    final ratio = tierIndex / paidLevelCount;
    if (ratio >= 0.8) return 3;
    if (ratio >= 0.35) return 2;
    return 1;
  }
  final rank = math.max(0, levelRank ?? levelCode ?? 0);
  if (rank <= 0) return 0;
  if (rank == 1) return 1;
  if (rank <= 3) return 2;
  return 3;
}
