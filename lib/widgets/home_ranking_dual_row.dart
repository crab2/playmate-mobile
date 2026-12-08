import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import 'origin_ui.dart';
import 'ranking_art_widgets.dart';

/// 异形斜切梯形方向：
/// - [SlantedEdge.right]：左侧卡片，右边向右下倾斜（`\`），上短下长；
/// - [SlantedEdge.left]：右侧卡片，左边向右下倾斜（`\`），上长下短。
enum SlantedEdge { right, left }

/// 构建四角平滑圆角化的斜切梯形路径，用于裁剪、边框描边与外发光。
Path buildSlantedTrapezoidPath(
  Size size, {
  required SlantedEdge slantedEdge,
  required double slant,
  required double radius,
  double inset = 0,
}) {
  final w = size.width;
  final h = size.height;
  if (w <= inset * 2 || h <= inset * 2) return Path();

  final safeSlant = slant.clamp(0.0, math.max(0.0, w * 0.35));
  final left = inset;
  final top = inset;
  final right = w - inset;
  final bottom = h - inset;

  // 当向内缩进描边时，斜边按斜率法向偏移，确保边框与外轮廓严格平行。
  final slopeLen = math.sqrt(safeSlant * safeSlant + h * h);
  final horizontalInsetOnSlant = slopeLen > 0
      ? inset * slopeLen / math.max(1.0, h)
      : inset;

  final List<Offset> vertices = switch (slantedEdge) {
    SlantedEdge.right => [
      Offset(left, top),
      Offset(w - safeSlant - horizontalInsetOnSlant, top),
      Offset(w - horizontalInsetOnSlant, bottom),
      Offset(left, bottom),
    ],
    SlantedEdge.left => [
      Offset(horizontalInsetOnSlant, top),
      Offset(right, top),
      Offset(right, bottom),
      Offset(safeSlant + horizontalInsetOnSlant, bottom),
    ],
  };

  return _buildRoundedPolygonPath(
    vertices,
    math.max(2.0, radius - inset * 0.6),
  );
}

Path _buildRoundedPolygonPath(List<Offset> points, double radius) {
  final path = Path();
  final count = points.length;
  if (count < 3) return path;

  for (var i = 0; i < count; i++) {
    final prev = points[(i - 1 + count) % count];
    final curr = points[i];
    final next = points[(i + 1) % count];

    final toPrev = prev - curr;
    final toNext = next - curr;
    final lenPrev = toPrev.distance;
    final lenNext = toNext.distance;
    if (lenPrev == 0 || lenNext == 0) continue;

    final cornerDist = math.min(
      radius,
      math.min(lenPrev * 0.42, lenNext * 0.42),
    );
    final start = curr + Offset(
      toPrev.dx / lenPrev * cornerDist,
      toPrev.dy / lenPrev * cornerDist,
    );
    final end = curr + Offset(
      toNext.dx / lenNext * cornerDist,
      toNext.dy / lenNext * cornerDist,
    );

    if (i == 0) {
      path.moveTo(start.dx, start.dy);
    } else {
      path.lineTo(start.dx, start.dy);
    }
    path.quadraticBezierTo(curr.dx, curr.dy, end.dx, end.dy);
  }

  path.close();
  return path;
}

/// 首页异形斜切双榜行：打手排行（左）与土豪榜（右）以平行斜缝咬合排布，
/// 整体高度更纤薄利落，避免传统双矩形模块的呆板感。
class HomeRankingDualRow extends StatelessWidget {
  const HomeRankingDualRow({
    super.key,
    required this.aceEntries,
    required this.tycoonEntries,
    required this.currencyName,
    required this.onOpenAce,
    required this.onOpenTycoon,
  });

  final List<AceRankEntry> aceEntries;
  final List<TycoonRankEntry> tycoonEntries;
  final String currencyName;
  final VoidCallback onOpenAce;
  final VoidCallback onOpenTycoon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 358.0;
        final compact = totalWidth < 330;
        final height = compact ? 92.0 : 96.0;
        final slant = (totalWidth * 0.064).clamp(16.0, 26.0);
        final gap = compact ? 7.0 : 8.5;
        final cardWidth = (totalWidth + slant - gap) / 2;

        return SizedBox(
          height: height,
          width: totalWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: cardWidth,
                child: HomeAceRankingModule(
                  entries: aceEntries,
                  onOpenDetail: onOpenAce,
                  slantOffset: slant,
                  height: height,
                  compact: compact,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: cardWidth,
                child: HomeTycoonRankingModule(
                  entries: tycoonEntries,
                  currencyName: currencyName,
                  onOpenDetail: onOpenTycoon,
                  slantOffset: slant,
                  height: height,
                  compact: compact,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 首页异形斜切模块：打手排行（右侧斜切，霓虹电竞青紫视觉）。
class HomeAceRankingModule extends StatelessWidget {
  const HomeAceRankingModule({
    super.key,
    required this.entries,
    required this.onOpenDetail,
    this.slantOffset = 22.0,
    this.height = 96.0,
    this.compact = false,
  });

  final List<AceRankEntry> entries;
  final VoidCallback onOpenDetail;
  final double slantOffset;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final top3 = entries.take(3).toList();
    final champion = top3.isNotEmpty ? top3.first : null;
    final outerPad = compact ? 8.0 : 10.0;

    return Semantics(
      button: true,
      label: '打手排行，默认王牌榜前三，点击查看完整打手排行',
      child: _SlantedRankingCardShell(
        key: const Key('home-ace-ranking-module'),
        slantedEdge: SlantedEdge.right,
        slant: slantOffset,
        radius: 14,
        height: height,
        borderColors: [
          RankingArtPalette.aceViolet.withValues(alpha: .65),
          RankingArtPalette.aceLime.withValues(alpha: .72),
        ],
        glowColor: RankingArtPalette.aceViolet.withValues(alpha: .20),
        slashHighlightColor: RankingArtPalette.aceLime,
        onTap: onOpenDetail,
        backdrop: const ArtBackdropLayer(
          asset: HomeArtAssets.aceRankStage,
          fallbackColors: [
            Color(0xFF171330),
            Color(0xFF0C1220),
            Color(0xFF0A1614),
          ],
          scrimColors: [
            Color(0xCC090C14),
            Color(0xA60B101A),
            Color(0xD2070B10),
          ],
          scrimStops: [0, .55, 1],
          imageOpacity: 0.78,
        ),
        overlayPrimary: RankingArtPalette.aceLime,
        overlaySecondary: RankingArtPalette.aceViolet,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 8 : 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 顶部区域靠近右斜切收窄端，预留斜边安全距离
              Padding(
                padding: EdgeInsets.only(
                  left: outerPad,
                  right: slantOffset + (compact ? 6 : 8),
                ),
                child: _SlimRankHeader(
                  emblemAsset: HomeArtAssets.emblemAceCrown,
                  fallbackIcon: Icons.military_tech_rounded,
                  accentColor: RankingArtPalette.aceLime,
                  title: '打手排行',
                  titleColor: Colors.white,
                  badgeText: '王牌榜 · TOP 3',
                  badgeTextColor: RankingArtPalette.aceLime,
                  badgeFill: RankingArtPalette.aceLime.withValues(alpha: .16),
                  badgeBorder: RankingArtPalette.aceLime.withValues(alpha: .58),
                  arrowColor: RankingArtPalette.aceVioletGlow,
                  compact: compact,
                ),
              ),
              // 底部区域为右斜切舒展端，完整展示 TOP 3 头像叠排与榜首信息
              Padding(
                padding: EdgeInsets.only(left: outerPad, right: outerPad + 2),
                child: _SlimRankShowcaseRow(
                  emptyLabel: '榜单更新中…',
                  emptyColor: OriginColors.secondary,
                  accentColor: RankingArtPalette.aceLime,
                  championName: champion?.companion.name ?? '王牌席位',
                  championMetric: champion != null
                      ? '战力 ${champion.aceScore}'
                      : '查看榜单',
                  compact: compact,
                  slots: [
                    for (final entry in top3)
                      _SlimAvatarSlot(
                        rank: entry.rank,
                        imageUrl: entry.companion.avatarUrl,
                        asset: resolvedCompanionAvatarAsset(
                          entry.companion.avatarAsset,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 首页异形斜切模块：土豪榜（左侧斜切，黑金奢华视觉）。
class HomeTycoonRankingModule extends StatelessWidget {
  const HomeTycoonRankingModule({
    super.key,
    required this.entries,
    required this.currencyName,
    required this.onOpenDetail,
    this.slantOffset = 22.0,
    this.height = 96.0,
    this.compact = false,
  });

  final List<TycoonRankEntry> entries;
  final String currencyName;
  final VoidCallback onOpenDetail;
  final double slantOffset;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final top3 = entries.take(3).toList();
    final champion = top3.isNotEmpty ? top3.first : null;
    final outerPad = compact ? 8.0 : 10.0;

    return Semantics(
      button: true,
      label: '土豪榜，荣耀贡献前三，点击进入土豪排行榜详情',
      child: _SlantedRankingCardShell(
        key: const Key('home-tycoon-ranking-module'),
        slantedEdge: SlantedEdge.left,
        slant: slantOffset,
        radius: 14,
        height: height,
        borderColors: [
          RankingArtPalette.tycoonGoldBright.withValues(alpha: .76),
          RankingArtPalette.tycoonGoldDeep.withValues(alpha: .65),
        ],
        glowColor: RankingArtPalette.tycoonGoldDeep.withValues(alpha: .24),
        slashHighlightColor: RankingArtPalette.tycoonGold,
        diamondLattice: true,
        onTap: onOpenDetail,
        backdrop: const ArtBackdropLayer(
          asset: HomeArtAssets.tycoonRankStage,
          fallbackColors: [
            Color(0xFF24180B),
            Color(0xFF110C08),
            Color(0xFF1C1308),
          ],
          scrimColors: [
            Color(0xCC0D0906),
            Color(0xA6140E08),
            Color(0xD40A0705),
          ],
          scrimStops: [0, .55, 1],
          imageOpacity: 0.78,
        ),
        overlayPrimary: RankingArtPalette.tycoonGold,
        overlaySecondary: RankingArtPalette.tycoonAmber,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 8 : 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 顶部区域为左斜切舒展端，完整展开标题与黑金标签
              Padding(
                padding: EdgeInsets.only(
                  left: outerPad + (compact ? 2.5 : 4.5),
                  right: outerPad,
                ),
                child: _SlimRankHeader(
                  emblemAsset: HomeArtAssets.emblemTycoonCrown,
                  fallbackIcon: Icons.workspace_premium_rounded,
                  accentColor: RankingArtPalette.tycoonGold,
                  title: '土豪榜',
                  titleColor: RankingArtPalette.tycoonGoldBright,
                  badgeText: '黑金荣耀 TOP 3',
                  badgeTextColor: OriginColors.bgDeep,
                  badgeGradient: const LinearGradient(
                    colors: [
                      RankingArtPalette.tycoonGold,
                      RankingArtPalette.tycoonGoldDeep,
                    ],
                  ),
                  arrowColor: RankingArtPalette.tycoonGold,
                  compact: compact,
                ),
              ),
              // 底部区域靠近左斜切收窄端，按斜边偏移避让
              Padding(
                padding: EdgeInsets.only(
                  left: slantOffset + (compact ? 5 : 7),
                  right: outerPad,
                ),
                child: _SlimRankShowcaseRow(
                  emptyLabel: '榜单更新中…',
                  emptyColor: const Color(0xFFD9C59E),
                  accentColor: RankingArtPalette.tycoonGold,
                  championName: champion?.nickname ?? '荣耀席位',
                  championMetric: champion != null
                      ? '${RankingDataProvider.formatNumber(champion.contribution)} $currencyName'
                      : '查看榜单',
                  luxuryGold: true,
                  compact: compact,
                  slots: [
                    for (final entry in top3)
                      _SlimAvatarSlot(
                        rank: entry.rank,
                        asset: entry.avatarAsset,
                        monogram: entry.monogram,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlantedRankingCardShell extends StatelessWidget {
  const _SlantedRankingCardShell({
    super.key,
    required this.slantedEdge,
    required this.slant,
    required this.radius,
    required this.height,
    required this.borderColors,
    required this.glowColor,
    required this.slashHighlightColor,
    required this.onTap,
    required this.backdrop,
    required this.overlayPrimary,
    required this.overlaySecondary,
    required this.child,
    this.diamondLattice = false,
  });

  final SlantedEdge slantedEdge;
  final double slant;
  final double radius;
  final double height;
  final List<Color> borderColors;
  final Color glowColor;
  final Color slashHighlightColor;
  final VoidCallback onTap;
  final Widget backdrop;
  final Color overlayPrimary;
  final Color overlaySecondary;
  final bool diamondLattice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _SlantedCardGlowPainter(
          slantedEdge: slantedEdge,
          slant: slant,
          radius: radius,
          glowColor: glowColor,
        ),
        foregroundPainter: _SlantedCardBorderPainter(
          slantedEdge: slantedEdge,
          slant: slant,
          radius: radius,
          borderColors: borderColors,
          slashHighlightColor: slashHighlightColor,
        ),
        // ClipPath 的 RenderClipPath.hitTest 严格按斜切梯形路径判定点击，
        // 保证两张咬合卡片在斜缝附近点击不串扰。
        child: ClipPath(
          clipper: _SlantedTrapezoidClipper(
            slantedEdge: slantedEdge,
            slant: slant,
            radius: radius,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              splashColor: overlayPrimary.withValues(alpha: .16),
              highlightColor: overlayPrimary.withValues(alpha: .08),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  backdrop,
                  CustomPaint(
                    painter: _SlantedCardOverlayPainter(
                      slantedEdge: slantedEdge,
                      slant: slant,
                      primaryGlow: overlayPrimary,
                      secondaryGlow: overlaySecondary,
                      diamondLattice: diamondLattice,
                    ),
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlantedTrapezoidClipper extends CustomClipper<Path> {
  const _SlantedTrapezoidClipper({
    required this.slantedEdge,
    required this.slant,
    required this.radius,
  });

  final SlantedEdge slantedEdge;
  final double slant;
  final double radius;

  @override
  Path getClip(Size size) => buildSlantedTrapezoidPath(
    size,
    slantedEdge: slantedEdge,
    slant: slant,
    radius: radius,
  );

  @override
  bool shouldReclip(covariant _SlantedTrapezoidClipper oldClipper) =>
      oldClipper.slantedEdge != slantedEdge ||
      oldClipper.slant != slant ||
      oldClipper.radius != radius;
}

class _SlantedCardGlowPainter extends CustomPainter {
  const _SlantedCardGlowPainter({
    required this.slantedEdge,
    required this.slant,
    required this.radius,
    required this.glowColor,
  });

  final SlantedEdge slantedEdge;
  final double slant;
  final double radius;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildSlantedTrapezoidPath(
      size,
      slantedEdge: slantedEdge,
      slant: slant,
      radius: radius,
    );
    final shadowPaint = Paint()
      ..color = glowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11);
    canvas.save();
    canvas.translate(0, 4);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(covariant _SlantedCardGlowPainter oldDelegate) =>
      oldDelegate.slantedEdge != slantedEdge ||
      oldDelegate.slant != slant ||
      oldDelegate.radius != radius ||
      oldDelegate.glowColor != glowColor;
}

class _SlantedCardBorderPainter extends CustomPainter {
  const _SlantedCardBorderPainter({
    required this.slantedEdge,
    required this.slant,
    required this.radius,
    required this.borderColors,
    required this.slashHighlightColor,
  });

  final SlantedEdge slantedEdge;
  final double slant;
  final double radius;
  final List<Color> borderColors;
  final Color slashHighlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 1.25;
    final path = buildSlantedTrapezoidPath(
      size,
      slantedEdge: slantedEdge,
      slant: slant,
      radius: radius,
      inset: strokeWidth / 2,
    );
    final rect = Offset.zero & size;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: slantedEdge == SlantedEdge.right
            ? Alignment.topLeft
            : Alignment.topRight,
        end: slantedEdge == SlantedEdge.right
            ? Alignment.bottomRight
            : Alignment.bottomLeft,
        colors: borderColors,
      ).createShader(rect);
    canvas.drawPath(path, borderPaint);

    // 沿中缝斜边绘制一条与斜边严格共线的纤细高亮流光线，强化异形切割的电竞立体感
    final safeSlant = slant.clamp(0.0, size.width * 0.35);
    final slopeLen = math.sqrt(safeSlant * safeSlant + size.height * size.height);
    final insetOnSlant = slopeLen > 0
        ? (strokeWidth / 2) * slopeLen / math.max(1.0, size.height)
        : strokeWidth / 2;
    final edgeStart = slantedEdge == SlantedEdge.right
        ? Offset(size.width - safeSlant - insetOnSlant, 0)
        : Offset(insetOnSlant, 0);
    final edgeEnd = slantedEdge == SlantedEdge.right
        ? Offset(size.width - insetOnSlant, size.height)
        : Offset(safeSlant + insetOnSlant, size.height);
    final pTop = Offset.lerp(edgeStart, edgeEnd, 0.16)!;
    final pBottom = Offset.lerp(edgeStart, edgeEnd, 0.84)!;

    final slashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          slashHighlightColor.withValues(alpha: .0),
          slashHighlightColor.withValues(alpha: .82),
          slashHighlightColor.withValues(alpha: .0),
        ],
      ).createShader(Rect.fromPoints(pTop, pBottom));
    canvas.drawLine(pTop, pBottom, slashPaint);
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(covariant _SlantedCardBorderPainter oldDelegate) =>
      oldDelegate.slantedEdge != slantedEdge ||
      oldDelegate.slant != slant ||
      oldDelegate.radius != radius ||
      oldDelegate.slashHighlightColor != slashHighlightColor ||
      oldDelegate.borderColors != borderColors;
}

class _SlantedCardOverlayPainter extends CustomPainter {
  const _SlantedCardOverlayPainter({
    required this.slantedEdge,
    required this.slant,
    required this.primaryGlow,
    required this.secondaryGlow,
    this.diamondLattice = false,
  });

  final SlantedEdge slantedEdge;
  final double slant;
  final Color primaryGlow;
  final Color secondaryGlow;
  final bool diamondLattice;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 柔光聚光晕
    final glowCenter = slantedEdge == SlantedEdge.right
        ? const Alignment(0.65, -0.5)
        : const Alignment(-0.65, -0.5);
    final bloomPaint = Paint()
      ..shader = RadialGradient(
        center: glowCenter,
        radius: 1.05,
        colors: [
          primaryGlow.withValues(alpha: .16),
          secondaryGlow.withValues(alpha: .06),
          Colors.transparent,
        ],
        stops: const [0, .52, 1],
      ).createShader(rect);
    canvas.drawRect(rect, bloomPaint);

    // 与斜切角同向的细微几何斜纹，增强竞速质感
    final stripePaint = Paint()
      ..color = (diamondLattice ? primaryGlow : secondaryGlow).withValues(
        alpha: .07,
      )
      ..strokeWidth = 0.9;
    final dx = slant.clamp(12.0, 28.0);
    const step = 22.0;
    for (double x = -dx; x < size.width + dx; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + dx, size.height),
        stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SlantedCardOverlayPainter oldDelegate) =>
      oldDelegate.slantedEdge != slantedEdge ||
      oldDelegate.slant != slant ||
      oldDelegate.primaryGlow != primaryGlow ||
      oldDelegate.secondaryGlow != secondaryGlow ||
      oldDelegate.diamondLattice != diamondLattice;
}

class _SlimRankHeader extends StatelessWidget {
  const _SlimRankHeader({
    required this.emblemAsset,
    required this.fallbackIcon,
    required this.accentColor,
    required this.title,
    required this.titleColor,
    required this.badgeText,
    required this.badgeTextColor,
    this.badgeFill,
    this.badgeBorder,
    this.badgeGradient,
    required this.arrowColor,
    required this.compact,
  });

  final String emblemAsset;
  final IconData fallbackIcon;
  final Color accentColor;
  final String title;
  final Color titleColor;
  final String badgeText;
  final Color badgeTextColor;
  final Color? badgeFill;
  final Color? badgeBorder;
  final Gradient? badgeGradient;
  final Color arrowColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ArtEmblemBadge(
          asset: emblemAsset,
          fallbackIcon: fallbackIcon,
          accentColor: accentColor,
          size: compact ? 20 : 23,
        ),
        SizedBox(width: compact ? 4 : 5.5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: titleColor,
                  fontSize: compact ? 12.5 : 13.5,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2.5),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.2,
                ),
                decoration: BoxDecoration(
                  color: badgeGradient == null ? badgeFill : null,
                  gradient: badgeGradient,
                  borderRadius: BorderRadius.circular(999),
                  border: badgeBorder != null
                      ? Border.all(color: badgeBorder!, width: 0.75)
                      : null,
                ),
                child: Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: badgeTextColor,
                    fontSize: compact ? 7.5 : 8,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 2),
        Icon(
          Icons.chevron_right_rounded,
          size: compact ? 14 : 16,
          color: arrowColor,
        ),
      ],
    );
  }
}

class _SlimAvatarSlot {
  const _SlimAvatarSlot({
    required this.rank,
    this.imageUrl = '',
    this.asset = '',
    this.monogram = '',
  });

  final int rank;
  final String imageUrl;
  final String asset;
  final String monogram;
}

class _SlimRankShowcaseRow extends StatelessWidget {
  const _SlimRankShowcaseRow({
    required this.slots,
    required this.emptyLabel,
    required this.emptyColor,
    required this.accentColor,
    required this.championName,
    required this.championMetric,
    this.luxuryGold = false,
    required this.compact,
  });

  final List<_SlimAvatarSlot> slots;
  final String emptyLabel;
  final Color emptyColor;
  final Color accentColor;
  final String championName;
  final String championMetric;
  final bool luxuryGold;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return SizedBox(
        height: 32,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            emptyLabel,
            style: TextStyle(color: emptyColor, fontSize: 10.5),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _OverlappingTop3Avatars(
          slots: slots,
          luxuryGold: luxuryGold,
          compact: compact,
        ),
        SizedBox(width: compact ? 5 : 6.5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 4.5,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: .65),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      championName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 10 : 10.8,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2.5),
              Text(
                championMetric,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accentColor,
                  fontSize: compact ? 8.5 : 9.2,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverlappingTop3Avatars extends StatelessWidget {
  const _OverlappingTop3Avatars({
    required this.slots,
    required this.luxuryGold,
    required this.compact,
  });

  final List<_SlimAvatarSlot> slots;
  final bool luxuryGold;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final firstSize = compact ? 25.0 : 28.0;
    final sideSize = compact ? 19.5 : 22.0;
    final step = compact ? 14.5 : 16.5;
    final totalWidth = slots.length <= 1
        ? firstSize
        : (slots.length - 1) * step + sideSize;

    // 逆序绘制确保第 1 名头像位于最前层
    final indexedSlots = [
      for (var i = slots.length - 1; i >= 0; i--) (i, slots[i]),
    ];

    return SizedBox(
      width: totalWidth,
      height: firstSize + 6,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          for (final (index, slot) in indexedSlots)
            Positioned(
              left: index * step,
              bottom: index == 0 ? 2 : 3.5,
              child: _MiniMedalAvatar(
                slot: slot,
                size: index == 0 ? firstSize : sideSize,
                luxuryGold: luxuryGold,
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniMedalAvatar extends StatelessWidget {
  const _MiniMedalAvatar({
    required this.slot,
    required this.size,
    required this.luxuryGold,
  });

  final _SlimAvatarSlot slot;
  final double size;
  final bool luxuryGold;

  @override
  Widget build(BuildContext context) {
    final (ringLight, ringDeep) = RankingArtPalette.medalGradient(slot.rank);
    final borderWidth = slot.rank == 1 ? 1.9 : 1.4;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(borderWidth),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ringLight, ringDeep],
            ),
            boxShadow: [
              BoxShadow(
                color: OriginColors.bgDeep.withValues(alpha: .72),
                blurRadius: 4,
              ),
              if (slot.rank == 1)
                BoxShadow(
                  color: ringLight.withValues(alpha: .42),
                  blurRadius: 8,
                ),
            ],
          ),
          child: ClipOval(child: _buildAvatarImage(ringLight, ringDeep)),
        ),
        if (slot.rank == 1)
          Positioned(
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: .6),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [ringLight, ringDeep]),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: OriginColors.bgDeep, width: 0.9),
              ),
              child: const Text(
                '#1',
                style: TextStyle(
                  color: OriginColors.bgDeep,
                  fontSize: 6.5,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAvatarImage(Color ringLight, Color ringDeep) {
    final hasNetwork =
        slot.imageUrl.startsWith('http://') ||
        slot.imageUrl.startsWith('https://');
    if (hasNetwork) {
      return Image.network(
        slot.imageUrl,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallback(ringLight, ringDeep),
      );
    }
    if (slot.asset.isNotEmpty) {
      return Image.asset(
        slot.asset,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallback(ringLight, ringDeep),
      );
    }
    return _fallback(ringLight, ringDeep);
  }

  Widget _fallback(Color ringLight, Color ringDeep) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (luxuryGold ? RankingArtPalette.tycoonGoldDeep : ringDeep)
                .withValues(alpha: .6),
            const Color(0xFF10151E),
          ],
        ),
      ),
      child: Center(
        child: slot.monogram.isNotEmpty
            ? Text(
                slot.monogram,
                style: TextStyle(
                  color: ringLight,
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w900,
                ),
              )
            : Icon(
                Icons.person_rounded,
                size: size * 0.48,
                color: ringLight,
              ),
      ),
    );
  }
}
