import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/ranking/ranking_models.dart';
import '../ranking_art_widgets.dart';

/// 四大榜单独立美术视觉风格枚举。
enum LeaderboardArtVariant {
  /// 王牌榜：金耀殿堂（太阳射线 + 皇家菱格金箔 + 漂浮金箔火星）
  imperialGold,

  /// 星光榜：星穹流彩（星轨同心弧 + 极光星云带 + 闪烁四角星芒）
  astralPrism,

  /// 战报榜：疾风脉冲（战术六边形蜂窝 + 速度光刃 + 雷达能量扫描波）
  kineticCyber,

  /// 勋章榜：苍穹晶盾（水晶多面体切面 + 荣誉月桂弧光 + 棱镜折射光）
  celestialCrystal,
}

/// 单个榜单的完整独立美术视觉配置。
class LeaderboardTrackVisualTheme {
  const LeaderboardTrackVisualTheme({
    required this.variant,
    required this.trackCode,
    required this.englishTag,
    required this.watermark,
    required this.accent,
    required this.accentDeep,
    required this.secondaryAccent,
    required this.softBg,
    required this.borderColor,
    required this.glowColor,
    required this.stageColors,
    required this.stageScrimColors,
    required this.hologramColors,
    required this.podiumTopColors,
    required this.podiumSideColors,
    required this.stageAsset,
    required this.emblemIcon,
    required this.crownIcon,
    required this.luxuryGold,
    required this.activeTabGradient,
    required this.activeTabText,
    required this.activeTabBorder,
  });

  final LeaderboardArtVariant variant;
  final String trackCode;
  final String englishTag;
  final String watermark;
  final Color accent;
  final Color accentDeep;
  final Color secondaryAccent;
  final Color softBg;
  final Color borderColor;
  final Color glowColor;
  final List<Color> stageColors;
  final List<Color> stageScrimColors;
  final List<Color> hologramColors;
  final List<Color> podiumTopColors;
  final List<Color> podiumSideColors;
  final String stageAsset;
  final IconData emblemIcon;
  final IconData crownIcon;
  final bool luxuryGold;
  final List<Color> activeTabGradient;
  final Color activeTabText;
  final Color activeTabBorder;

  static LeaderboardTrackVisualTheme of(String trackCode) {
    final normalized = trackCode.toUpperCase();
    return switch (normalized) {
      'HONOR' => const LeaderboardTrackVisualTheme(
        variant: LeaderboardArtVariant.imperialGold,
        trackCode: 'HONOR',
        englishTag: 'IMPERIAL SOLAR',
        watermark: 'APEX HONOR',
        accent: RankingArtPalette.tycoonGold,
        accentDeep: Color(0xFF92400E),
        secondaryAccent: Color(0xFFF59E0B),
        softBg: Color(0xFFFFF8DC),
        borderColor: Color(0xFFF5C954),
        glowColor: Color(0xFFFBBF24),
        stageColors: [
          Color(0xFFFFF9DF),
          Color(0xFFFFECC2),
          Color(0xFFFFFBF0),
        ],
        stageScrimColors: [
          Color(0xE8FFFDF2),
          Color(0xECFEF2CD),
          Color(0xF5FFFFFF),
        ],
        hologramColors: [
          Color(0x00FFFBEB),
          Color(0x55FDE68A),
          Color(0x99FFFFFF),
          Color(0x4DF59E0B),
          Color(0x00FFFBEB),
        ],
        podiumTopColors: [
          Color(0xFFFFF2B8),
          Color(0xFFFFFBEC),
          Color(0xFFFFFFFF),
        ],
        podiumSideColors: [
          Color(0xFFFFFAEA),
          Color(0xFFFFFFFF),
        ],
        stageAsset: HomeArtAssets.tycoonRankStage,
        emblemIcon: Icons.workspace_premium_rounded,
        crownIcon: Icons.workspace_premium_rounded,
        luxuryGold: true,
        activeTabGradient: [Color(0xFFF59E0B), Color(0xFFD97706)],
        activeTabText: Colors.white,
        activeTabBorder: Color(0xFFB45309),
      ),
      'GIFT_POPULARITY' => const LeaderboardTrackVisualTheme(
        variant: LeaderboardArtVariant.astralPrism,
        trackCode: 'GIFT_POPULARITY',
        englishTag: 'ASTRAL PRISM',
        watermark: 'STARLIGHT',
        accent: Color(0xFF7C3AED),
        accentDeep: Color(0xFF5B21B6),
        secondaryAccent: Color(0xFFEC4899),
        softBg: Color(0xFFF5F0FF),
        borderColor: Color(0xFFC4B5FD),
        glowColor: Color(0xFFA855F7),
        stageColors: [
          Color(0xFFF3ECFF),
          Color(0xFFFCE7F6),
          Color(0xFFFAF7FF),
        ],
        stageScrimColors: [
          Color(0xE8F7F2FF),
          Color(0xECFDF0FA),
          Color(0xF5FFFFFF),
        ],
        hologramColors: [
          Color(0x00F5F3FF),
          Color(0x52C084FC),
          Color(0x90FFFFFF),
          Color(0x52F472B6),
          Color(0x4238BDF8),
          Color(0x00F5F3FF),
        ],
        podiumTopColors: [
          Color(0xFFEDE4FF),
          Color(0xFFFCF2FA),
          Color(0xFFFFFFFF),
        ],
        podiumSideColors: [
          Color(0xFFF8F4FF),
          Color(0xFFFFFFFF),
        ],
        stageAsset: HomeArtAssets.aceRankStage,
        emblemIcon: Icons.auto_awesome_rounded,
        crownIcon: Icons.auto_awesome_rounded,
        luxuryGold: false,
        activeTabGradient: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
        activeTabText: Colors.white,
        activeTabBorder: Color(0xFF7C3AED),
      ),
      'REPUTATION' => const LeaderboardTrackVisualTheme(
        variant: LeaderboardArtVariant.celestialCrystal,
        trackCode: 'REPUTATION',
        englishTag: 'CELESTIAL SHIELD',
        watermark: 'PRESTIGE',
        accent: Color(0xFF0D9488),
        accentDeep: Color(0xFF0F766E),
        secondaryAccent: Color(0xFF0284C7),
        softBg: Color(0xFFE6FAF7),
        borderColor: Color(0xFF7DE8DB),
        glowColor: Color(0xFF14B8A6),
        stageColors: [
          Color(0xFFE2FBF6),
          Color(0xFFE4F4FF),
          Color(0xFFF6FFFE),
        ],
        stageScrimColors: [
          Color(0xE8E9FCF8),
          Color(0xECEBF7FF),
          Color(0xF5FFFFFF),
        ],
        hologramColors: [
          Color(0x00E6FAF7),
          Color(0x522DD4BF),
          Color(0x96FFFFFF),
          Color(0x4C38BDF8),
          Color(0x00E6FAF7),
        ],
        podiumTopColors: [
          Color(0xFFD5F9F2),
          Color(0xFFEEFAFF),
          Color(0xFFFFFFFF),
        ],
        podiumSideColors: [
          Color(0xFFF0FDFB),
          Color(0xFFFFFFFF),
        ],
        stageAsset: HomeArtAssets.aceRankStage,
        emblemIcon: Icons.verified_rounded,
        crownIcon: Icons.shield_rounded,
        luxuryGold: false,
        activeTabGradient: [Color(0xFF14B8A6), Color(0xFF0284C7)],
        activeTabText: Colors.white,
        activeTabBorder: Color(0xFF0F766E),
      ),
      _ => const LeaderboardTrackVisualTheme(
        variant: LeaderboardArtVariant.kineticCyber,
        trackCode: 'SERVICE_HEAT',
        englishTag: 'KINETIC ARENA',
        watermark: 'BATTLE ACE',
        accent: OriginColors.accent,
        accentDeep: OriginColors.accentDeep,
        secondaryAccent: Color(0xFF10B981),
        softBg: Color(0xFFF1FCD0),
        borderColor: Color(0xFFA3E635),
        glowColor: Color(0xFF84CC16),
        stageColors: [
          Color(0xFFECFFD0),
          Color(0xFFDCFCE7),
          Color(0xFFF8FFF0),
        ],
        stageScrimColors: [
          Color(0xE8F3FFE0),
          Color(0xECE9FDF2),
          Color(0xF5FFFFFF),
        ],
        hologramColors: [
          Color(0x00F1FCD0),
          Color(0x58C8F53B),
          Color(0x90FFFFFF),
          Color(0x4634D399),
          Color(0x00F1FCD0),
        ],
        podiumTopColors: [
          Color(0xFFE4FAAD),
          Color(0xFFF3FDE0),
          Color(0xFFFFFFFF),
        ],
        podiumSideColors: [
          Color(0xFFF5FEE6),
          Color(0xFFFFFFFF),
        ],
        stageAsset: HomeArtAssets.aceRankStage,
        emblemIcon: Icons.bolt_rounded,
        crownIcon: Icons.military_tech_rounded,
        luxuryGold: false,
        activeTabGradient: [Color(0xFFC8F53B), Color(0xFF84CC16)],
        activeTabText: OriginColors.ink,
        activeTabBorder: Color(0xFF4A7A00),
      ),
    };
  }
}
