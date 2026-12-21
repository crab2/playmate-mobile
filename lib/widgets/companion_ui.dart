import 'package:flutter/material.dart';

import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

const companionPagePadding = pagePadding;

/// Unified compact esports header matching Player Orders/Profile tabs.
class CompanionPageHeader extends StatelessWidget {
  const CompanionPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [CompanionColors.accentLight, CompanionColors.accent],
              ),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class CompanionSectionTitle extends StatelessWidget {
  const CompanionSectionTitle({
    super.key,
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TwitchSectionHeader(
      title: title,
      accent: accent,
      badgeText: '$count 条',
    );
  }
}

class CompanionSegmentedControl extends StatelessWidget {
  const CompanionSegmentedControl({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TwitchSegmentedControl<int>(
      selected: index,
      onChanged: onChanged,
      accentColor: accent,
      highlightColor: accent,
      height: 48,
      options: [
        for (var i = 0; i < labels.length; i++)
          TwitchSegmentOption<int>(
            value: i,
            label: labels[i],
            buttonKey: Key('fulfillment-filter-$i'),
          ),
      ],
    );
  }
}

class CompanionOrderCard extends StatelessWidget {
  const CompanionOrderCard({
    super.key,
    required this.order,
    required this.statusLabel,
    required this.statusColor,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final CompanionWorkOrder order;
  final String statusLabel;
  final Color statusColor;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OriginColors.border),
        color: OriginColors.surface,
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
          BoxShadow(
            color: OriginColors.cardShadowSoft,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: statusColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _CompanionStatusBadge(
                          label: statusLabel,
                          color: statusColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            order.number,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: OriginColors.muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${order.playerName} · ${order.serviceName} · ${order.durationLabel}',
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      order.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: OriginColors.mintWash,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CompanionColors.softBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            color: accent,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${order.schedule} · ${order.game}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (order.amount > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              '${order.amount} 猫粮',
                              style: TextStyle(
                                color: CompanionColors.accentDeep,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (primaryLabel != null || secondaryLabel != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (secondaryLabel != null)
                            Expanded(
                              child: TactilePressScale(
                                pressedScale: 0.96,
                                child: SizedBox(
                                  height: 42,
                                  child: OutlinedButton(
                                    onPressed: onSecondary,
                                    child: Text(secondaryLabel!),
                                  ),
                                ),
                              ),
                            ),
                          if (secondaryLabel != null && primaryLabel != null)
                            const SizedBox(width: 8),
                          if (primaryLabel != null)
                            Expanded(
                              child: TactilePressScale(
                                pressedScale: 0.96,
                                hapticOnPress: true,
                                child: SizedBox(
                                  height: 42,
                                  child: FilledButton(
                                    onPressed: onPrimary,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: accent,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: Text(primaryLabel!),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CompanionEmptyState extends StatelessWidget {
  const CompanionEmptyState({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TwitchEmptyState(
      icon: Icons.inbox_outlined,
      title: label,
      accent: accent,
    );
  }
}

class CompanionMetric extends StatelessWidget {
  const CompanionMetric({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: OriginColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _CompanionStatusBadge extends StatelessWidget {
  const _CompanionStatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .32)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
