import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models.dart';
import '../../core/theme.dart';
import '../origin_ui.dart';
import 'companion_gacha_models.dart';
import 'companion_gacha_painters.dart';

/// 单张支持 3D 翻牌与焦点层次的陪玩卡片槽位（无卡片光影或扫光特效）。
class AnimatedGachaCardSlot extends StatelessWidget {
  const AnimatedGachaCardSlot({
    super.key,
    required this.slotIndex,
    required this.companion,
    required this.prompt,
    required this.drawProgress,
    required this.isRevealed,
    required this.isFocused,
    required this.onTapMystery,
    required this.onTapCard,
    this.focusProgress,
    this.cardHeight = 280,
  });

  final int slotIndex;
  final Companion? companion;
  final CompanionGachaPrompt prompt;
  final double drawProgress;
  final bool isRevealed;
  final bool isFocused;
  final VoidCallback onTapMystery;
  final VoidCallback onTapCard;
  final double? focusProgress;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    if (!isRevealed || companion == null) {
      return MysteryGachaCard(
        key: Key('gacha-card-slot-$slotIndex'),
        slotIndex: slotIndex,
        accentColor: prompt.accentColor,
        secondaryColor: prompt.secondaryColor,
        cardHeight: cardHeight,
        onTap: onTapMystery,
      );
    }

    // 抽卡阶段 1（0.0 - 0.20）：轻微蓄力微缩
    final gatherT = (drawProgress / 0.20).clamp(0.0, 1.0);
    final gatherPulse = math.sin(gatherT * math.pi);

    // 抽卡阶段 2（交错 3D Y 轴翻牌）
    final flipStart = 0.14 + slotIndex * 0.13;
    const flipDuration = 0.40;
    final rawFlip = ((drawProgress - flipStart) / flipDuration).clamp(0.0, 1.0);
    final angleProgress = Curves.easeInOutCubic.transform(rawFlip);
    final flipAngle = math.pi * (1.0 - angleProgress);
    final showingFront = flipAngle <= math.pi / 2;

    final liftY = -10.0 * math.sin(rawFlip * math.pi);
    final settlePop = rawFlip > 0.5
        ? 1.0 + 0.03 * math.sin(((rawFlip - 0.5) / 0.5) * math.pi)
        : 1.0 - 0.04 * gatherPulse;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0016)
      ..rotateY(flipAngle);

    return Transform.translate(
      offset: Offset(0, liftY),
      child: Transform.scale(
        scale: settlePop,
        child: Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: showingFront
              ? RevealedCompanionGachaCard(
                  key: Key('gacha-revealed-card-$slotIndex'),
                  companion: companion!,
                  prompt: prompt,
                  slotIndex: slotIndex,
                  isFocused: isFocused,
                  focusProgress: focusProgress ?? (isFocused ? 1.0 : 0.0),
                  cardHeight: cardHeight,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTapCard();
                  },
                )
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(math.pi),
                  child: MysteryGachaCard(
                    key: Key('gacha-card-slot-$slotIndex'),
                    slotIndex: slotIndex,
                    accentColor: prompt.accentColor,
                    secondaryColor: prompt.secondaryColor,
                    cardHeight: cardHeight,
                    onTap: onTapMystery,
                  ),
                ),
        ),
      ),
    );
  }
}

/// 极简暗色过渡卡背（去除了多余角标、文字与扫光特效）。
class MysteryGachaCard extends StatelessWidget {
  const MysteryGachaCard({
    super.key,
    required this.slotIndex,
    required this.accentColor,
    required this.secondaryColor,
    required this.onTap,
    this.cardHeight = 280,
  });

  final int slotIndex;
  final Color accentColor;
  final Color secondaryColor;
  final VoidCallback onTap;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: cardHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              color: OriginColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFE5E5EA),
                width: 0.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: MysteryCardBackPainter(
                      accentColor: accentColor,
                      secondaryColor: secondaryColor,
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accentColor.withValues(alpha: 0.16),
                        border: Border.all(
                          color: accentColor.computeLuminance() > 0.55
                              ? Color.lerp(accentColor, OriginColors.ink, 0.35)!
                                    .withValues(alpha: 0.45)
                              : accentColor.withValues(alpha: 0.42),
                          width: 1.0,
                        ),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: accentColor.computeLuminance() > 0.55
                            ? Color.lerp(accentColor, OriginColors.ink, 0.42)
                            : accentColor.withValues(alpha: 0.92),
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 翻开后的极简焦点人像陪玩卡：
/// 保留人像主导构图，仅展示左上角磨砂状态轻标与底部 2 行核心信息，切换时无卡片光影、阴影扩散或扫光特效。
class RevealedCompanionGachaCard extends StatelessWidget {
  const RevealedCompanionGachaCard({
    super.key,
    required this.companion,
    required this.prompt,
    required this.slotIndex,
    required this.isFocused,
    required this.onTap,
    this.focusProgress,
    this.cardHeight = 280,
  });

  final Companion companion;
  final CompanionGachaPrompt prompt;
  final int slotIndex;
  final bool isFocused;
  final double? focusProgress;
  final VoidCallback onTap;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final focusT = (focusProgress ?? (isFocused ? 1.0 : 0.0)).clamp(0.0, 1.0);
    final badgeOpacity = ((focusT - 0.30) / 0.70).clamp(0.0, 1.0);
    final online = companion.availability == CompanionAvailability.online;
    final busy = companion.availability == CompanionAvailability.busy;
    final statusDotColor = online
        ? OriginColors.info
        : busy
        ? OriginColors.warning
        : OriginColors.muted;
    final matchPercent = CompanionGachaCatalog.matchPercentFor(
      companion,
      slotIndex,
    );

    final metaParts = <String>[
      if (companion.games.isNotEmpty) companion.games.first,
      if (companion.rating > 0) '${companion.rating.toStringAsFixed(1)}★',
      if (companion.specialties.isNotEmpty) companion.specialties.first,
    ];
    final metaLine = metaParts.join(' · ');

    return Semantics(
      button: true,
      label: isFocused
          ? '${companion.name}，${companion.statusLabel}，$matchPercent% 契合${companion.rating > 0 ? '，评分 ${companion.rating}' : ''}，点击查看主页'
          : '${companion.name}，点击切换为当前推荐卡片',
      child: SizedBox(
        height: cardHeight,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              decoration: BoxDecoration(
                color: OriginColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Color.lerp(
                    const Color(0xFFE5E5EA),
                    const Color(0xFFD1D1D6),
                    focusT,
                  )!,
                  width: 0.5 + focusT * 0.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19.5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          OriginMedia.forCompanion(
                            companion,
                            alignment: const Alignment(0, -0.22),
                          ),
                          // 左上角扁平状态胶囊（随滑入焦点平滑浮现）
                          if (badgeOpacity > 0.01)
                            Positioned(
                              left: 12,
                              top: 12,
                              child: Opacity(
                                opacity: badgeOpacity,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.surface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: statusDotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        companion.statusLabel,
                                        style: const TextStyle(
                                          color: Color(0xFF1C1C1E),
                                          fontSize: 11,
                                          height: 1.05,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // 底部纯白扁平信息栏：姓名 + 契合度 / 游戏 · 评分 · 专长
                    Container(
                      color: OriginColors.surface,
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  companion.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: const Color(0xFF1C1C1E),
                                    fontSize: 14.5 + focusT * 2.5,
                                    height: 1.15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.25,
                                  ),
                                ),
                              ),
                              if (badgeOpacity > 0.01) ...[
                                const SizedBox(width: 8),
                                Opacity(
                                  opacity: badgeOpacity,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF9D1),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$matchPercent% 契合',
                                      style: const TextStyle(
                                        color: OriginColors.accentDeep,
                                        fontSize: 10.5,
                                        height: 1.1,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3.5),
                          Text(
                            metaLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF636366),
                              fontSize: 10.5 + focusT * 1.0,
                              height: 1.2,
                              fontWeight: FontWeight.w400,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
