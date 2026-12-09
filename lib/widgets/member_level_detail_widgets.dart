import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/wallet/member_level_visual.dart';
import '../features/wallet/membership_models.dart';
import 'member_level_icon.dart';
import 'member_level_widgets.dart';

/// 顶部当前成长进度里程碑卡片，对齐 PC `.member-level-milestone`。
class MemberMilestoneCard extends StatelessWidget {
  const MemberMilestoneCard({super.key, required this.member});

  final MemberBenefits member;

  @override
  Widget build(BuildContext context) {
    final palette = deriveMemberMetallicPalette(
      member.badgeColor,
      member.levelCode,
    );
    final levelName = member.level.isEmpty ? '普通用户' : member.level;
    final nextLevel = member.nextLevelDetail;
    final hasNextName = member.nextLevel.isNotEmpty;
    final growthText = MemberBenefits.points(member.growthFen);
    final thresholdText = member.thresholdFen.isNotEmpty
        ? MemberBenefits.points(member.thresholdFen)
        : growthText;
    final gapText = hasNextName && member.thresholdFen.isNotEmpty
        ? MemberBenefits.growthGap(member.thresholdFen, member.growthFen)
        : '—';
    final progressValue =
        member.progress ?? (member.isMaxLevel || !hasNextName ? 1.0 : 0.0);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MemberLevelColors.goldBorder),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [MemberLevelColors.cardTopBg, MemberLevelColors.surfaceBase],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1FD4B16E),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topRight,
                  radius: 1.2,
                  colors: [
                    MemberLevelColors.gold.withValues(alpha: 0.13),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    MemberLevelColors.gold.withValues(alpha: 0.45),
                    MemberLevelColors.goldBright.withValues(alpha: 0.72),
                    MemberLevelColors.gold.withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 380;
                    final identity = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CrestGlowContainer(
                          glowColor: palette.glow,
                          child: MemberLevelIcon(
                            palette: palette,
                            levelCode: member.levelCode,
                            levelRank: member.levelRank,
                            tierIndex: member.tierIndex,
                            paidLevelCount: member.paidLevelCount,
                            isMaxLevel: member.isMaxLevel,
                            size: 40,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 7,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    levelName,
                                    style: TextStyle(
                                      color: palette.darkText,
                                      fontSize: 16,
                                      height: 1.35,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: MemberLevelColors.goldFill,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: MemberLevelColors.goldBorder,
                                      ),
                                    ),
                                    child: Text(
                                      'Lv.${member.levelCode}',
                                      style: const TextStyle(
                                        color: MemberLevelColors.goldText,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '当前成长值 $growthText 点',
                                style: const TextStyle(
                                  color: OriginColors.secondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    final target = _MilestoneTargetSummary(
                      nextLevelName: nextLevel?.name ?? member.nextLevel,
                      hasNext: hasNextName || nextLevel != null,
                      isMaxLevel: member.isMaxLevel,
                      gapText: gapText,
                      thresholdText: thresholdText,
                      alignEnd: wide,
                    );

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: identity),
                          const SizedBox(width: 12),
                          target,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        identity,
                        const SizedBox(height: 10),
                        target,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 11),
                MemberGrowthProgressBar(
                  value: progressValue,
                  hasMinimalProgress: member.hasMinimalProgress,
                  height: 8,
                  semanticsLabel: '升级进度',
                ),
                const SizedBox(height: 7),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      levelName,
                      style: const TextStyle(
                        color: OriginColors.muted,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      hasNextName
                          ? '已达成 ${member.percentLabel} · 下一级 ${member.nextLevel}'
                          : (member.isMaxLevel ? '满级尊享 · 100%' : '持续累计成长记录'),
                      style: const TextStyle(
                        color: OriginColors.muted,
                        fontSize: 11.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneTargetSummary extends StatelessWidget {
  const _MilestoneTargetSummary({
    required this.nextLevelName,
    required this.hasNext,
    required this.isMaxLevel,
    required this.gapText,
    required this.thresholdText,
    required this.alignEnd,
  });

  final String nextLevelName;
  final bool hasNext;
  final bool isMaxLevel;
  final String gapText;
  final String thresholdText;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final crossAlign = alignEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    if (hasNext) {
      return Column(
        crossAxisAlignment: crossAlign,
        children: [
          Text.rich(
            TextSpan(
              text: '距 $nextLevelName 还差 ',
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12,
              ),
              children: [
                TextSpan(
                  text: gapText,
                  style: const TextStyle(
                    color: MemberLevelColors.goldText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const TextSpan(text: ' 点'),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '升级门槛 $thresholdText 点',
            style: const TextStyle(
              color: OriginColors.muted,
              fontSize: 11.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
    }
    if (isMaxLevel) {
      return Column(
        crossAxisAlignment: crossAlign,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: MemberLevelColors.goldFill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: MemberLevelColors.goldBorderStrong),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MemberCrownGlyph(color: MemberLevelColors.goldText, size: 13),
                SizedBox(width: 5),
                Text(
                  '已达最高等级',
                  style: TextStyle(
                    color: MemberLevelColors.goldText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            '已解锁全部尊享等级礼遇',
            style: TextStyle(color: OriginColors.muted, fontSize: 11.5),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: crossAlign,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: MemberLevelColors.surfaceRaised,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: OriginColors.borderStrong),
          ),
          child: const Text(
            '基础会员',
            style: TextStyle(
              color: OriginColors.secondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          '暂无更高阶等级配置',
          style: TextStyle(color: OriginColors.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

/// 当前等级权益面板，对齐 PC `.member-level-chamber.is-current`。
class CurrentLevelChamberCard extends StatelessWidget {
  const CurrentLevelChamberCard({super.key, required this.member});

  final MemberBenefits member;

  @override
  Widget build(BuildContext context) {
    final palette = deriveMemberMetallicPalette(
      member.badgeColor,
      member.levelCode,
    );
    final levelName = member.level.isEmpty ? '普通用户' : member.level;
    final nextLevel = member.nextLevelDetail;
    final hasNext = nextLevel != null || member.nextLevel.isNotEmpty;
    final perkCount = member.currentPerkCount;
    final thresholdText = member.thresholdFen.isNotEmpty
        ? MemberBenefits.points(member.thresholdFen)
        : MemberBenefits.points(member.growthFen);

    return _ChamberShell(
      isCurrent: true,
      header: hasNext
          ? Row(
              children: [
                _CrestGlowContainer(
                  glowColor: palette.glow,
                  child: MemberLevelIcon(
                    palette: palette,
                    levelCode: member.levelCode,
                    levelRank: member.levelRank,
                    tierIndex: member.tierIndex,
                    paidLevelCount: member.paidLevelCount,
                    isMaxLevel: member.isMaxLevel,
                    size: 40,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              levelName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OriginColors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const _ChamberStatePill(
                            label: '当前等级',
                            isCurrent: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        perkCount > 0 ? '当前等级权益 · 共 $perkCount 项' : '当前等级权益',
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Row(
              children: [
                const Expanded(
                  child: Text(
                    '当前已享权益',
                    style: TextStyle(
                      color: OriginColors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _ChamberStatePill(
                  label: perkCount > 0 ? '共 $perkCount 项生效中' : '基础会员',
                  isCurrent: true,
                ),
              ],
            ),
      body: perkCount == 0
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _PerkRow(
                  icon: Icons.verified_user_outlined,
                  title: '基础俱乐部服务',
                  subtitle: '正常预约下单，享全站陪玩与履约保障',
                  tone: _PerkIconTone.neutral,
                ),
                const SizedBox(height: 7),
                const _PerkRow(
                  icon: Icons.trending_up_rounded,
                  title: '成长值自动累计',
                  subtitle: '消费订单完成与赠礼本金自动计入进度',
                  tone: _PerkIconTone.neutral,
                ),
                const SizedBox(height: 10),
                _DashedHintCard(
                  icon: const Icon(
                    Icons.auto_awesome_outlined,
                    size: 16,
                    color: MemberLevelColors.goldText,
                  ),
                  title: '暂未解锁会员专属权益',
                  body: hasNext
                      ? '成长值满 $thresholdText 点自动升至 ${member.nextLevel}'
                            '${(nextLevel?.perkCount ?? 0) > 0 ? '，解锁 ${nextLevel!.perkCount} 项专属礼遇' : ''}'
                      : '俱乐部暂未开放更高阶等级专属礼遇',
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (member.hasStructuredPerks) ...[
                  if (member.hasIdentityBadge) ...[
                    _PerkRow(
                      icon: Icons.workspace_premium_outlined,
                      title: '专属身份标识',
                      subtitle: '资料、聊天与订单中展示',
                      tone: _PerkIconTone.gold,
                      trailing: _BadgePreviewPill(
                        member: member.summaryIdentity,
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (member.discountLabel case final discountLabel?) ...[
                    _PerkRow(
                      icon: Icons.percent_rounded,
                      title: discountLabel,
                      subtitle: '服务与加价统一享会员折扣',
                      tone: _PerkIconTone.gold,
                      trailing: _MetricBadge(
                        text:
                            '${MemberBenefits.formatDiscount(member.discountBps)}折',
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (member.dispatchPriority > 0) ...[
                    const _PerkRow(
                      icon: Icons.bolt_rounded,
                      title: '优先派单',
                      subtitle: '下单匹配享更靠前的派单队列',
                      tone: _PerkIconTone.leaf,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: MemberLevelColors.leaf,
                          ),
                          SizedBox(width: 3),
                          Text(
                            '生效中',
                            style: TextStyle(
                              color: MemberLevelColors.leaf,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (member.customerQrImage case final customerQr?) ...[
                    _PerkRow(
                      icon: Icons.headset_mic_outlined,
                      title: '专属客服',
                      subtitle: customerQr.caption.isNotEmpty
                          ? customerQr.caption
                          : '查看专属客服微信二维码',
                      tone: _PerkIconTone.gold,
                      onTap: () => showMemberQrDialog(context, customerQr),
                      trailing: const _ActionCue(),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (member.managerQrImage case final managerQr?) ...[
                    _PerkRow(
                      icon: Icons.qr_code_2_rounded,
                      title: '店长之友',
                      subtitle: managerQr.caption.isNotEmpty
                          ? managerQr.caption
                          : '查看店长专属微信二维码',
                      tone: _PerkIconTone.gold,
                      onTap: () => showMemberQrDialog(context, managerQr),
                      trailing: const _ActionCue(),
                    ),
                    const SizedBox(height: 7),
                  ],
                ],
                if (member.gameBenefits.isNotEmpty)
                  _GamePerksSection(
                    items: member.gameBenefits,
                    isNext: false,
                  ),
              ],
            ),
    );
  }
}

/// 下一等级解锁预览面板，对齐 PC `.member-level-chamber.is-next`。
class NextLevelChamberCard extends StatelessWidget {
  const NextLevelChamberCard({
    super.key,
    required this.current,
    required this.nextLevel,
  });

  final MemberBenefits current;
  final MemberNextLevelInfo nextLevel;

  @override
  Widget build(BuildContext context) {
    final nextRank =
        nextLevel.levelRank ??
        nextLevel.levelCode ??
        ((current.levelRank ?? current.levelCode) + 1);
    final nextPalette = deriveMemberMetallicPalette(
      nextLevel.badgeColor.isNotEmpty ? nextLevel.badgeColor : '#7f9fc7',
      nextLevel.levelCode ?? nextRank,
    );
    final gapText = MemberBenefits.growthGap(
      nextLevel.thresholdExactFen,
      current.growthFen,
    );
    final thresholdText = MemberBenefits.points(nextLevel.thresholdExactFen);
    final nextBadge = nextLevel.badgeIdentity(current);
    final nextDiscountLabel = nextLevel.discountLabel;

    return _ChamberShell(
      isCurrent: false,
      header: Row(
        children: [
          _CrestGlowContainer(
            glowColor: nextPalette.glow,
            child: MemberLevelIcon(
              palette: nextPalette,
              levelCode: nextLevel.levelCode ?? nextRank,
              levelRank: nextRank,
              tierIndex: nextLevel.tierIndex,
              paidLevelCount: nextLevel.paidLevelCount,
              size: 40,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        nextLevel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const _ChamberStatePill(label: '升级解锁', isCurrent: false),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '还差 $gapText 点 · 门槛 $thresholdText 点',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: nextLevel.perkCount == 0
          ? _DashedHintCard(
              icon: const MemberCrownGlyph(
                color: MemberLevelColors.goldText,
                size: 15,
              ),
              title: '达成门槛即可晋升 ${nextLevel.name}',
              body: '达到成长门槛后将自动晋升为该等级',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (nextLevel.hasStructuredPerks) ...[
                  if (nextBadge != null) ...[
                    _PerkRow(
                      icon: Icons.workspace_premium_outlined,
                      title: '专属身份标识',
                      subtitle: '资料、聊天与订单中展示',
                      tone: _PerkIconTone.neutral,
                      mutedSurface: true,
                      trailing: _BadgePreviewPill(member: nextBadge),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (nextDiscountLabel != null) ...[
                    _PerkRow(
                      icon: Icons.percent_rounded,
                      title: nextDiscountLabel,
                      subtitle: '服务与加价统一享会员折扣',
                      tone: _PerkIconTone.neutral,
                      mutedSurface: true,
                      trailing: _MetricBadge(
                        text:
                            '${MemberBenefits.formatDiscount(nextLevel.discountBps)}折',
                        isNext: true,
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (nextLevel.dispatchPriority > 0) ...[
                    const _PerkRow(
                      icon: Icons.bolt_rounded,
                      title: '优先派单',
                      subtitle: '下单匹配享更靠前的派单队列',
                      tone: _PerkIconTone.neutral,
                      mutedSurface: true,
                      trailing: _PerkLockIcon(),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (nextLevel.customerContact) ...[
                    const _PerkRow(
                      icon: Icons.headset_mic_outlined,
                      title: '专属客服',
                      subtitle: '升级后可查看专属客服微信二维码',
                      tone: _PerkIconTone.neutral,
                      mutedSurface: true,
                      trailing: _PerkLockIcon(),
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (nextLevel.managerContact) ...[
                    const _PerkRow(
                      icon: Icons.qr_code_2_rounded,
                      title: '店长之友',
                      subtitle: '升级后可查看店长专属微信二维码',
                      tone: _PerkIconTone.neutral,
                      mutedSurface: true,
                      trailing: _PerkLockIcon(),
                    ),
                    const SizedBox(height: 7),
                  ],
                ],
                if (nextLevel.gameBenefits.isNotEmpty)
                  _GamePerksSection(
                    items: nextLevel.gameBenefits,
                    isNext: true,
                  ),
              ],
            ),
    );
  }
}

class _CrestGlowContainer extends StatelessWidget {
  const _CrestGlowContainer({required this.glowColor, required this.child});

  final Color glowColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [glowColor.withValues(alpha: 0.22), Colors.transparent],
        ),
      ),
      child: child,
    );
  }
}

class _ChamberShell extends StatelessWidget {
  const _ChamberShell({
    required this.isCurrent,
    required this.header,
    required this.body,
  });

  final bool isCurrent;
  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrent ? MemberLevelColors.goldBorder : OriginColors.border,
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isCurrent
              ? const [
                  Color(0xFF24231F),
                  MemberLevelColors.surfaceBase,
                ]
              : const [
                  MemberLevelColors.surfaceRaised,
                  MemberLevelColors.surfaceBase,
                ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 11),
          const Divider(height: 1, thickness: 1, color: MemberLevelColors.rule),
          const SizedBox(height: 11),
          body,
        ],
      ),
    );
  }
}

class _ChamberStatePill extends StatelessWidget {
  const _ChamberStatePill({required this.label, required this.isCurrent});

  final String label;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isCurrent
            ? MemberLevelColors.goldFill
            : MemberLevelColors.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isCurrent ? MemberLevelColors.goldBorder : OriginColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isCurrent
              ? MemberLevelColors.goldText
              : OriginColors.secondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

enum _PerkIconTone { gold, leaf, neutral }

class _PerkRow extends StatelessWidget {
  const _PerkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
    this.trailing,
    this.mutedSurface = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final _PerkIconTone tone;
  final Widget? trailing;
  final bool mutedSurface;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (iconColor, iconBg, iconBorder) = switch (tone) {
      _PerkIconTone.gold => (
        MemberLevelColors.goldText,
        MemberLevelColors.goldFill,
        MemberLevelColors.goldBorder,
      ),
      _PerkIconTone.leaf => (
        MemberLevelColors.leaf,
        MemberLevelColors.leafFill,
        MemberLevelColors.leafBorder,
      ),
      _PerkIconTone.neutral => (
        OriginColors.secondary,
        MemberLevelColors.surfaceRaised,
        OriginColors.border,
      ),
    };

    final rowContent = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: mutedSurface
            ? const Color(0x701A1E24)
            : const Color(0x8F262A30),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: OriginColors.border.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: iconBorder),
            ),
            child: Icon(icon, size: 14, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );

    if (onTap == null) return rowContent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: rowContent,
      ),
    );
  }
}

class _BadgePreviewPill extends StatelessWidget {
  const _BadgePreviewPill({required this.member});

  final MemberIdentityInfo member;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 2, 7, 2),
        decoration: BoxDecoration(
          color: MemberLevelColors.surfaceBase,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: OriginColors.border.withValues(alpha: 0.75),
          ),
        ),
        child: MemberBadge(member: member, iconSize: 20),
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({required this.text, this.isNext = false});

  final String text;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isNext
            ? MemberLevelColors.surfaceRaised
            : MemberLevelColors.goldFill,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: isNext ? OriginColors.border : MemberLevelColors.goldBorder,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isNext ? OriginColors.secondary : MemberLevelColors.goldText,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ActionCue extends StatelessWidget {
  const _ActionCue();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '查看',
          style: TextStyle(
            color: MemberLevelColors.goldText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: 2),
        Icon(
          Icons.chevron_right_rounded,
          size: 14,
          color: MemberLevelColors.goldText,
        ),
      ],
    );
  }
}

class _PerkLockIcon extends StatelessWidget {
  const _PerkLockIcon();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 22,
      height: 22,
      child: Center(
        child: Icon(
          Icons.lock_outline_rounded,
          size: 14,
          color: OriginColors.muted,
        ),
      ),
    );
  }
}

class _DashedHintCard extends StatelessWidget {
  const _DashedHintCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final Widget icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: MemberLevelColors.goldFill.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MemberLevelColors.goldBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: icon),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GamePerksSection extends StatelessWidget {
  const _GamePerksSection({required this.items, required this.isNext});

  final List<MemberGameBenefit> items;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: MemberLevelColors.rule)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '游戏专属权益',
                style: TextStyle(
                  color: OriginColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${items.length} 项',
                style: const TextStyle(
                  color: OriginColors.muted,
                  fontSize: 11.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: isNext
                      ? const MemberCrownGlyph(
                          color: OriginColors.muted,
                          size: 13,
                        )
                      : const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: MemberLevelColors.goldText,
                        ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    items[i].instruction,
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
