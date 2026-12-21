import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';

/// 榜单亮色视觉色板：王牌榜采用清透青柠-薄荷青，富豪榜采用香槟荣耀金，彻底摒弃暗黑底色。
abstract final class RankingArtPalette {
  // 王牌打手榜
  static const aceDeep = Color(0xFFF6F8FB);
  static const aceSurface = Color(0xFFFFFFFF);
  static const aceLime = OriginColors.accent;
  static const aceViolet = OriginColors.info;
  static const aceVioletGlow = OriginColors.infoDeep;
  static const aceCyan = OriginColors.info;

  // 土豪榜香槟荣耀金
  static const tycoonDeep = Color(0xFFFFFDF5);
  static const tycoonSurface = Color(0xFFFFFFFF);
  static const tycoonGold = Color(0xFFD97706);
  static const tycoonGoldBright = Color(0xFFA16207);
  static const tycoonGoldDeep = Color(0xFFB45309);
  static const tycoonAmber = Color(0xFFF59E0B);

  // 前三名金属质感色阶
  static const goldPrimary = Color(0xFFFACC15);
  static const goldDeep = Color(0xFFD97706);
  static const silverPrimary = Color(0xFFCBD5E1);
  static const silverDeep = Color(0xFF64748B);
  static const bronzePrimary = Color(0xFFF59E0B);
  static const bronzeDeep = Color(0xFFB45309);

  static (Color, Color) medalGradient(int rank) => switch (rank) {
    1 => (goldPrimary, goldDeep),
    2 => (silverPrimary, silverDeep),
    3 => (bronzePrimary, bronzeDeep),
    _ => (OriginColors.borderInput, OriginColors.raised),
  };
}

/// 亮色极简矢量勋章徽标，采用柔光圆环与矢量图标确保在浅色画布上清晰通透。
class ArtEmblemBadge extends StatelessWidget {
  const ArtEmblemBadge({
    super.key,
    required this.asset,
    required this.fallbackIcon,
    required this.accentColor,
    this.size = 34,
  });

  final String asset;
  final IconData fallbackIcon;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isLime = accentColor == OriginColors.accent ||
        accentColor == OriginColors.signal;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLime
              ? const [Color(0xFFD9FC5C), OriginColors.signal]
              : [
                  Color.alphaBlend(
                    accentColor.withValues(alpha: .16),
                    OriginColors.surface,
                  ),
                  OriginColors.surface,
                ],
        ),
        border: Border.all(
          color: isLime
              ? OriginColors.limeBorder
              : accentColor.withValues(alpha: .36),
          width: 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: (isLime ? OriginColors.signal : accentColor).withValues(
              alpha: .20,
            ),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: size * 0.54,
          color: isLime ? OriginColors.ink : accentColor,
        ),
      ),
    );
  }
}

/// 定制金属质感名次徽章（TOP 1 皇冠金 / TOP 2 钛合金 / TOP 3 赤铜金）。
class RankCrestBadge extends StatelessWidget {
  const RankCrestBadge({
    super.key,
    required this.rank,
    this.compact = false,
  });

  final int rank;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (primary, deep) = RankingArtPalette.medalGradient(rank);
    final isTop3 = rank >= 1 && rank <= 3;

    if (!isTop3) {
      return Container(
        width: compact ? 24 : 30,
        height: compact ? 24 : 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: OriginColors.raised,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: OriginColors.border),
        ),
        child: Text(
          '$rank',
          style: TextStyle(
            color: OriginColors.secondary,
            fontSize: compact ? 11 : 13,
            fontWeight: FontWeight.w900,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 8,
        vertical: compact ? 2 : 3.5,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, deep],
        ),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: .35),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              rank == 1
                  ? Icons.workspace_premium_rounded
                  : Icons.military_tech_rounded,
              size: compact ? 11 : 13,
              color: OriginColors.bgDeep,
            ),
            const SizedBox(width: 2),
            Text(
              'NO.$rank',
              style: TextStyle(
                color: OriginColors.bgDeep,
                fontSize: compact ? 9.5 : 10.5,
                height: 1.05,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 排名趋势小标（上升/下降/持平）。
class RankDeltaChip extends StatelessWidget {
  const RankDeltaChip({super.key, required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    final (Color color, String text) = delta > 0
        ? (OriginColors.success, '▲ $delta')
        : delta < 0
        ? (OriginColors.danger, '▼ ${delta.abs()}')
        : (OriginColors.muted, '持平');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// 带金属光环的榜单圆形头像（兼容网络图、本地资产与黑金字标兜底）。
class RankedAvatarFrame extends StatelessWidget {
  const RankedAvatarFrame({
    super.key,
    required this.rank,
    required this.size,
    this.imageUrl = '',
    this.asset = '',
    this.monogram = '',
    this.showOnlineDot = false,
    this.luxuryGold = false,
  });

  final int rank;
  final double size;
  final String imageUrl;
  final String asset;
  final String monogram;
  final bool showOnlineDot;
  final bool luxuryGold;

  @override
  Widget build(BuildContext context) {
    final (ringLight, ringDeep) = rank <= 3
        ? RankingArtPalette.medalGradient(rank)
        : luxuryGold
        ? (RankingArtPalette.tycoonGold, RankingArtPalette.tycoonGoldDeep)
        : (RankingArtPalette.aceVioletGlow, RankingArtPalette.aceViolet);

    final borderWidth = rank == 1 ? 2.6 : 2.0;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (rank == 1)
          Positioned(
            top: -11,
            child: Icon(
              Icons.workspace_premium_rounded,
              size: 18,
              color: ringLight,
              shadows: [
                Shadow(
                  color: ringLight.withValues(alpha: .75),
                  blurRadius: 10,
                ),
              ],
            ),
          ),
        Container(
          width: size + borderWidth * 2,
          height: size + borderWidth * 2,
          padding: EdgeInsets.all(borderWidth),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ringLight, ringDeep],
            ),
            boxShadow: rank <= 3
                ? [
                    BoxShadow(
                      color: ringLight.withValues(alpha: rank == 1 ? .42 : .24),
                      blurRadius: rank == 1 ? 16 : 10,
                    ),
                  ]
                : null,
          ),
          child: ClipOval(
            child: _buildAvatarContent(ringLight, ringDeep),
          ),
        ),
        if (showOnlineDot)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: OriginColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: OriginColors.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAvatarContent(Color ringLight, Color ringDeep) {
    final hasNetwork =
        imageUrl.startsWith('http://') || imageUrl.startsWith('https://');
    if (hasNetwork) {
      return Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallbackAvatar(ringLight, ringDeep),
      );
    }
    if (asset.isNotEmpty) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallbackAvatar(ringLight, ringDeep),
      );
    }
    return _fallbackAvatar(ringLight, ringDeep);
  }

  Widget _fallbackAvatar(Color ringLight, Color ringDeep) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: luxuryGold
              ? const [OriginColors.goldSoft, OriginColors.warningBorder]
              : const [OriginColors.infoSoft, OriginColors.limeSoft],
        ),
      ),
      child: Center(
        child: monogram.isNotEmpty
            ? Text(
                monogram,
                style: TextStyle(
                  color: luxuryGold
                      ? OriginColors.goldDeep
                      : OriginColors.accentDeep,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w900,
                ),
              )
            : Icon(
                Icons.person_rounded,
                size: size * 0.5,
                color: luxuryGold
                    ? OriginColors.goldDeep
                    : OriginColors.accentDeep,
              ),
      ),
    );
  }
}

/// 定制矢量光束与战术几何边角装饰，叠加在美术底图上增强层次与电竞仪式感。
class TacticalStageOverlayPainter extends CustomPainter {
  const TacticalStageOverlayPainter({
    required this.primaryGlow,
    required this.secondaryGlow,
    this.diamondLattice = false,
  });

  final Color primaryGlow;
  final Color secondaryGlow;
  final bool diamondLattice;

  @override
  void paint(Canvas canvas, Size size) {
    // 顶部斜向柔光束
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primaryGlow.withValues(alpha: .10),
          primaryGlow.withValues(alpha: .0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final centerBeam = Path()
      ..moveTo(size.width * 0.36, 0)
      ..lineTo(size.width * 0.64, 0)
      ..lineTo(size.width * 0.80, size.height)
      ..lineTo(size.width * 0.20, size.height)
      ..close();
    canvas.drawPath(centerBeam, beamPaint);

    // 轻盈角标高光线
    final linePaint = Paint()
      ..color = primaryGlow.withValues(alpha: .14)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const corner = 14.0;
    // 左上与右上战术角标
    canvas.drawPath(
      Path()
        ..moveTo(10, 10 + corner)
        ..lineTo(10, 10)
        ..lineTo(10 + corner, 10),
      linePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 10 - corner, 10)
        ..lineTo(size.width - 10, 10)
        ..lineTo(size.width - 10, 10 + corner),
      linePaint,
    );

    if (diamondLattice) {
      // 黑金菱格细纹
      final latticePaint = Paint()
        ..color = secondaryGlow.withValues(alpha: .07)
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      const step = 28.0;
      for (double x = -size.height; x < size.width + size.height; x += step) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + size.height * 0.55, size.height),
          latticePaint,
        );
      }
    } else {
      // 电竞蜂窝/斜纹光栅
      final gridPaint = Paint()
        ..color = secondaryGlow.withValues(alpha: .08)
        ..strokeWidth = 0.9;
      final rad = math.pi / 6;
      final dx = math.cos(rad) * 18;
      final dy = math.sin(rad) * 18;
      for (var i = 0; i < 4; i++) {
        final startX = size.width - 78 + i * 16;
        canvas.drawLine(
          Offset(startX, 12),
          Offset(startX + dx, 12 + dy),
          gridPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant TacticalStageOverlayPainter oldDelegate) =>
      oldDelegate.primaryGlow != primaryGlow ||
      oldDelegate.secondaryGlow != secondaryGlow ||
      oldDelegate.diamondLattice != diamondLattice;
}

/// 底部领奖台基座，用于王牌榜与土豪榜前三名错落展示。
class PodiumPedestal extends StatelessWidget {
  const PodiumPedestal({
    super.key,
    required this.rank,
    required this.height,
    required this.child,
    this.luxuryGold = false,
  });

  final int rank;
  final double height;
  final Widget child;
  final bool luxuryGold;

  @override
  Widget build(BuildContext context) {
    final (topColor, deepColor) = RankingArtPalette.medalGradient(rank);
    final topTint = luxuryGold
        ? const Color(0xFFFFF8DF)
        : (rank == 1 ? OriginColors.limeSoft : OriginColors.surface);

    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topTint, OriginColors.surface],
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(14),
          bottom: Radius.circular(10),
        ),
        border: Border.all(
          color: rank == 1
              ? (luxuryGold ? OriginColors.warningBorder : OriginColors.limeSoftBorder)
              : OriginColors.border,
          width: rank == 1 ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: rank == 1
                ? deepColor.withValues(alpha: .14)
                : OriginColors.cardShadow,
            blurRadius: rank == 1 ? 14 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 美术背景画布容器，当图片资源加载中或不可用时自动呈现高质感渐变兜底。
class ArtBackdropLayer extends StatelessWidget {
  const ArtBackdropLayer({
    super.key,
    required this.asset,
    required this.fallbackColors,
    this.scrimColors,
    this.scrimStops,
    this.alignment = Alignment.center,
    this.imageOpacity = 0.88,
  });

  final String asset;
  final List<Color> fallbackColors;
  final List<Color>? scrimColors;
  final List<double>? scrimStops;
  final Alignment alignment;
  final double imageOpacity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: fallbackColors,
            ),
          ),
        ),
        Opacity(
          opacity: imageOpacity,
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: alignment,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        if (scrimColors != null)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: scrimColors!,
                stops: scrimStops,
              ),
            ),
          ),
      ],
    );
  }
}

/// 榜单数据格式化辅助，统一展示货币与数值。
String formatRankingDiamonds(int amount, String currencyName) {
  return '${RankingDataProvider.formatNumber(amount)} $currencyName';
}
