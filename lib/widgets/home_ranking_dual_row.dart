import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';

/// 首页双列荣誉榜单模块（纯扁平无描边无投影活力色卡风格）：
/// - 延续赛事电竞扁平色卡语言：高饱和通透扁平色块 + 透视棋盘格微纹 + 英文斜体水印 + 贴纸描边斜体标题；
/// - 卡片无外描边、无投影阴影，底部并列展示 TOP 1/2/3 圆角方框头像、右上斜戴数字皇冠与白色昵称。
class HomeRankingDualRow extends StatelessWidget {
  const HomeRankingDualRow({
    super.key,
    required this.aceEntries,
    required this.tycoonEntries,
    required this.currencyName,
    required this.onOpenAce,
    required this.onOpenTycoon,
    this.height,
  });

  final List<AceRankEntry> aceEntries;
  final List<TycoonRankEntry> tycoonEntries;
  final String currencyName;
  final VoidCallback onOpenAce;
  final VoidCallback onOpenTycoon;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 358.0;
        final narrow = totalWidth < 336;
        final resolvedHeight = height ?? (narrow ? 106.0 : 116.0);
        final compact = narrow || resolvedHeight < 108.0;
        final gap = narrow ? 8.0 : 10.0;

        return SizedBox(
          height: resolvedHeight,
          width: totalWidth,
          child: Row(
            children: [
              Expanded(
                child: HomeAceRankingModule(
                  entries: aceEntries,
                  onOpenDetail: onOpenAce,
                  height: resolvedHeight,
                  compact: compact,
                  narrow: narrow,
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: HomeTycoonRankingModule(
                  entries: tycoonEntries,
                  currencyName: currencyName,
                  onOpenDetail: onOpenTycoon,
                  height: resolvedHeight,
                  compact: compact,
                  narrow: narrow,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 首页榜单卡：打手排行（活力青柠翠绿扁平棋盘格色卡，无描边无投影）。
class HomeAceRankingModule extends StatelessWidget {
  const HomeAceRankingModule({
    super.key,
    required this.entries,
    required this.onOpenDetail,
    this.height = 116.0,
    this.compact = false,
    this.narrow = false,
  });

  final List<AceRankEntry> entries;
  final VoidCallback onOpenDetail;
  final double height;
  final bool compact;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final top3 = entries.take(3).toList();

    return Semantics(
      button: true,
      label: '打手排行，默认王牌榜前三，点击查看完整打手排行',
      child: _FlatBentoRankingCard(
        key: const Key('home-ace-ranking-module'),
        height: height,
        gradientColors: const [
          Color(0xFF2CC46B),
          Color(0xFF7BE04E),
        ],
        title: '打手排行',
        titleStrokeColor: const Color(0xFF157A3C),
        watermark: 'ACE TOP',
        arrowColor: const Color(0xFF157A3C),
        emptyLabel: '榜单更新中…',
        luxuryGold: false,
        compact: compact,
        narrow: narrow,
        onTap: onOpenDetail,
        slots: [
          for (final entry in top3)
            _BentoRankSlot(
              rank: entry.rank,
              name: entry.companion.name,
              imageUrl: entry.companion.avatarUrl,
              asset: resolvedCompanionAvatarAsset(entry.companion.avatarAsset),
            ),
        ],
      ),
    );
  }
}

/// 首页榜单卡：土豪榜（暖阳琥珀金橙扁平棋盘格色卡，无描边无投影）。
class HomeTycoonRankingModule extends StatelessWidget {
  const HomeTycoonRankingModule({
    super.key,
    required this.entries,
    required this.currencyName,
    required this.onOpenDetail,
    this.height = 116.0,
    this.compact = false,
    this.narrow = false,
  });

  final List<TycoonRankEntry> entries;
  final String currencyName;
  final VoidCallback onOpenDetail;
  final double height;
  final bool compact;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final top3 = entries.take(3).toList();

    return Semantics(
      button: true,
      label: '土豪榜，荣耀贡献前三，点击进入土豪排行榜详情',
      child: _FlatBentoRankingCard(
        key: const Key('home-tycoon-ranking-module'),
        height: height,
        gradientColors: const [
          Color(0xFFFF8E36),
          Color(0xFFFFC954),
        ],
        title: '土豪榜',
        titleStrokeColor: const Color(0xFFC85608),
        watermark: 'RANKINGS',
        arrowColor: const Color(0xFFC85608),
        emptyLabel: '榜单更新中…',
        luxuryGold: true,
        compact: compact,
        narrow: narrow,
        onTap: onOpenDetail,
        slots: [
          for (final entry in top3)
            _BentoRankSlot(
              rank: entry.rank,
              name: entry.nickname,
              asset: entry.avatarAsset,
              monogram: entry.monogram,
            ),
        ],
      ),
    );
  }
}

class _BentoRankSlot {
  const _BentoRankSlot({
    required this.rank,
    required this.name,
    this.imageUrl = '',
    this.asset = '',
    this.monogram = '',
  });

  final int rank;
  final String name;
  final String imageUrl;
  final String asset;
  final String monogram;
}

class _FlatBentoRankingCard extends StatelessWidget {
  const _FlatBentoRankingCard({
    super.key,
    required this.height,
    required this.gradientColors,
    required this.title,
    required this.titleStrokeColor,
    required this.watermark,
    required this.arrowColor,
    required this.emptyLabel,
    required this.luxuryGold,
    required this.compact,
    required this.narrow,
    required this.onTap,
    required this.slots,
  });

  final double height;
  final List<Color> gradientColors;
  final String title;
  final Color titleStrokeColor;
  final String watermark;
  final Color arrowColor;
  final String emptyLabel;
  final bool luxuryGold;
  final bool compact;
  final bool narrow;
  final VoidCallback onTap;
  final List<_BentoRankSlot> slots;

  @override
  Widget build(BuildContext context) {
    final tight = height < 96.0;
    final padX = narrow ? 8.5 : (compact ? 9.5 : 10.5);
    final padTop = tight ? 5.5 : (compact ? 7.0 : 9.0);
    final padBottom = tight ? 5.0 : (compact ? 6.5 : 8.5);
    final titleFontSize = tight ? 13.5 : (compact ? 15.0 : 17.0);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final reservedForTitleAndName =
        padTop +
        padBottom +
        titleFontSize * 1.15 * textScale +
        (tight ? 18.0 : 22.0) * textScale;
    final maxVerticalAvatar = (height - reservedForTitleAndName).clamp(
      26.0,
      41.0,
    );
    final maxHorizontalAvatar = narrow ? 35.0 : 41.0;
    final avatarSize = math.min(maxVerticalAvatar, maxHorizontalAvatar);

    return SizedBox(
      height: height,
      child: TactilePressScale(
        pressedScale: 0.975,
        hapticOnPress: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: gradientColors,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 扁平透视棋盘格微纹
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: const _FlatCheckerboardPainter(),
                    ),
                  ),
                ),
                // 右上角英文斜体水印
                Positioned(
                  right: 6,
                  top: 3,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Text(
                        watermark,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.16),
                          fontSize: compact ? 15 : 17.5,
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap();
                    },
                    splashColor: Colors.white.withValues(alpha: 0.16),
                    highlightColor: Colors.white.withValues(alpha: 0.08),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        padX,
                        padTop,
                        padX,
                        padBottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _StickerSlantedTitle(
                                    title: title,
                                    strokeColor: titleStrokeColor,
                                    fontSize: titleFontSize,
                                    compact: compact || tight,
                                  ),
                                ),
                              ),
                              CustomPaint(
                                size: Size(compact ? 13 : 15, compact ? 8 : 9),
                                painter: _DoublePlayTrianglePainter(
                                  color: arrowColor.withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                          _Top3SquareShowcaseRow(
                            slots: slots,
                            emptyLabel: emptyLabel,
                            luxuryGold: luxuryGold,
                            compact: compact || tight,
                            narrow: narrow,
                            tight: tight,
                            avatarSize: avatarSize,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 扁平透视棋盘格微纹画笔（还原潮玩电竞卡片右上格纹质感，无光晕阴影）。
class _FlatCheckerboardPainter extends CustomPainter {
  const _FlatCheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final cols = (size.width / cell).ceil() + 2;
    final rows = (size.height / cell).ceil();

    for (var r = 0; r < rows; r++) {
      // 自上而下柔和渐隐，保持底部昵称阅读纯净
      final rowAlpha = (0.11 * (1.0 - r / (rows + 0.5))).clamp(0.02, 0.11);
      final paint = Paint()..color = Colors.white.withValues(alpha: rowAlpha);
      for (var c = 0; c < cols; c++) {
        if ((r + c).isEven) {
          final skewOffset = -r * 3.0;
          final left = c * cell + skewOffset;
          final path = Path()
            ..moveTo(left + 3, r * cell)
            ..lineTo(left + cell + 3, r * cell)
            ..lineTo(left + cell, (r + 1) * cell)
            ..lineTo(left, (r + 1) * cell)
            ..close();
          canvas.drawPath(path, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlatCheckerboardPainter oldDelegate) => false;
}

/// 左上角贴纸描边微斜体大字标题 + 四角小星芒（对标「周星榜单」扁平贴纸字标）。
class _StickerSlantedTitle extends StatelessWidget {
  const _StickerSlantedTitle({
    required this.title,
    required this.strokeColor,
    required this.fontSize,
    required this.compact,
  });

  final String title;
  final Color strokeColor;
  final double fontSize;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform(
          alignment: Alignment.centerLeft,
          transform: Matrix4.skewX(-0.14),
          child: Stack(
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = compact ? 3.8 : 4.4
                    ..strokeJoin = StrokeJoin.round
                    ..color = strokeColor,
                ),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: fontSize,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: -7,
          top: -2,
          child: IgnorePointer(
            child: CustomPaint(
              size: const Size(7, 7),
              painter: const _SparkleStarPainter(),
            ),
          ),
        ),
      ],
    );
  }
}

class _SparkleStarPainter extends CustomPainter {
  const _SparkleStarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final na = a + math.pi / 4;
      final tip = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
      final mid = Offset(
        cx + math.cos(na) * (r * 0.28),
        cy + math.sin(na) * (r * 0.28),
      );
      if (i == 0) {
        path.moveTo(tip.dx, tip.dy);
      } else {
        path.lineTo(tip.dx, tip.dy);
      }
      path.lineTo(mid.dx, mid.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SparkleStarPainter oldDelegate) => false;
}

/// 右上角扁平双三角指示箭头 `▶▶`。
class _DoublePlayTrianglePainter extends CustomPainter {
  const _DoublePlayTrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final halfW = size.width * 0.42;
    final gap = size.width * 0.54;

    for (final startX in [0.0, gap]) {
      final path = Path()
        ..moveTo(startX, 0)
        ..lineTo(startX + halfW, size.height * 0.5)
        ..lineTo(startX, size.height)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DoublePlayTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 底部并排 TOP 1 / 2 / 3 圆角方框头像 + 右上斜戴数字皇冠 + 白色单行昵称。
class _Top3SquareShowcaseRow extends StatelessWidget {
  const _Top3SquareShowcaseRow({
    required this.slots,
    required this.emptyLabel,
    required this.luxuryGold,
    required this.compact,
    required this.narrow,
    required this.tight,
    required this.avatarSize,
  });

  final List<_BentoRankSlot> slots;
  final String emptyLabel;
  final bool luxuryGold;
  final bool compact;
  final bool narrow;
  final bool tight;
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return SizedBox(
        height: avatarSize + (tight ? 12 : 16),
        child: Center(
          child: Text(
            emptyLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < slots.length; i++) ...[
          if (i > 0) SizedBox(width: narrow ? 4 : (compact ? 5 : 6)),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CrownedSquareAvatar(
                  slot: slots[i],
                  size: avatarSize,
                  luxuryGold: luxuryGold,
                  compact: compact,
                ),
                SizedBox(height: tight ? 2.5 : (compact ? 3.5 : 4.5)),
                Text(
                  slots[i].name,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: tight ? 8.8 : (compact ? 9.4 : 10.2),
                    height: 1.12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CrownedSquareAvatar extends StatelessWidget {
  const _CrownedSquareAvatar({
    required this.slot,
    required this.size,
    required this.luxuryGold,
    required this.compact,
  });

  final _BentoRankSlot slot;
  final double size;
  final bool luxuryGold;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scale = (size / 41.0).clamp(0.68, 1.0);
    final radius = (10.5 * scale).clamp(7.0, 10.5);
    final crownW = (17.5 * scale).clamp(12.5, 17.5);
    final crownH = (14.5 * scale).clamp(10.5, 14.5);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox(
            width: size,
            height: size,
            child: _buildAvatarImage(),
          ),
        ),
        Positioned(
          top: (-7.0 * scale).clamp(-7.0, -4.5),
          right: (-5.5 * scale).clamp(-5.5, -3.5),
          child: Transform.rotate(
            angle: 0.28,
            child: SizedBox(
              width: crownW,
              height: crownH,
              child: CustomPaint(
                painter: _NumberedCrownBadgePainter(rank: slot.rank),
                child: Align(
                  alignment: const Alignment(0, 0.36),
                  child: Text(
                    '${slot.rank}',
                    style: TextStyle(
                      color: slot.rank == 2
                          ? const Color(0xFF334155)
                          : const Color(0xFF78350F),
                      fontSize: (8.2 * scale).clamp(6.4, 8.2),
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarImage() {
    final hasNetwork =
        slot.imageUrl.startsWith('http://') ||
        slot.imageUrl.startsWith('https://');
    if (hasNetwork) {
      return Image.network(
        slot.imageUrl,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    if (slot.asset.isNotEmpty) {
      return Image.asset(
        slot.asset,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.2),
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    return ColoredBox(
      color: Colors.white.withValues(alpha: 0.85),
      child: Center(
        child: slot.monogram.isNotEmpty
            ? Text(
                slot.monogram,
                style: TextStyle(
                  color: luxuryGold
                      ? OriginColors.goldDeep
                      : OriginColors.accentDeep,
                  fontSize: size * 0.40,
                  fontWeight: FontWeight.w900,
                ),
              )
            : Icon(
                Icons.person_rounded,
                size: size * 0.50,
                color: luxuryGold
                    ? OriginColors.goldDeep
                    : OriginColors.accentDeep,
              ),
      ),
    );
  }
}

/// 右上角斜戴扁平三尖皇冠角标画笔（1 金冠 / 2 银冠 / 3 铜冠）。
class _NumberedCrownBadgePainter extends CustomPainter {
  const _NumberedCrownBadgePainter({required this.rank});

  final int rank;

  @override
  void paint(Canvas canvas, Size size) {
    final fillColor = switch (rank) {
      1 => const Color(0xFFFFD43B),
      2 => const Color(0xFFE2E8F0),
      _ => const Color(0xFFFDBA74),
    };

    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.14, h * 0.94)
      ..lineTo(w * 0.03, h * 0.28)
      ..lineTo(w * 0.33, h * 0.52)
      ..lineTo(w * 0.50, h * 0.05)
      ..lineTo(w * 0.67, h * 0.52)
      ..lineTo(w * 0.97, h * 0.28)
      ..lineTo(w * 0.86, h * 0.94)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);
  }

  @override
  bool shouldRepaint(covariant _NumberedCrownBadgePainter oldDelegate) =>
      oldDelegate.rank != rank;
}
