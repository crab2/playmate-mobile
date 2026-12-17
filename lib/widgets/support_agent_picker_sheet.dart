import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../features/reception/reception_repository.dart';
import 'discovery_interactions.dart';
import 'twitch_discovery_ui.dart';

/// 点击「一键连线专属客服」后弹出的客服分配选择器：
/// 支持「随机客服」极速分配或从「指定客服」席位中手动挑选 1 位接入会话。
Future<SupportAgent?> showSupportAgentPickerSheet(
  BuildContext context, {
  required List<SupportAgent> agents,
  required String promptPreview,
  math.Random? random,
}) {
  return showTwitchModalSheet<SupportAgent>(
    context,
    builder: (sheetContext) => _SupportAgentPickerSheet(
      agents: agents,
      promptPreview: promptPreview,
      random: random,
    ),
  );
}

class _SupportAgentPickerSheet extends StatelessWidget {
  const _SupportAgentPickerSheet({
    required this.agents,
    required this.promptPreview,
    this.random,
  });

  final List<SupportAgent> agents;
  final String promptPreview;
  final math.Random? random;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    final available = agents.where((item) => item.canContact).toList();
    final orderedAgents = [
      ...available,
      ...agents.where((item) => !item.canContact),
    ];
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return ConstrainedBox(
      key: const Key('support-agent-picker-sheet'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '选择连线客服',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: mint.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: mint.withValues(alpha: .42)),
                  ),
                  child: Text(
                    '${available.length} 位可连线',
                    style: const TextStyle(
                      color: mint,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            if (promptPreview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.pillBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                ),
                child: Text(
                  promptPreview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _RandomAgentOption(
              availableCount: available.length,
              onTap: available.isEmpty
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      final rng = random ?? math.Random();
                      final picked = available[rng.nextInt(available.length)];
                      Navigator.pop(context, picked);
                    },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Text(
                  '选择客服',
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '点击席位立即接入',
                  style: TextStyle(
                    color: OriginColors.muted.withValues(alpha: .9),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: orderedAgents.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final agent = orderedAgents[index];
                  return _PickerAgentRow(
                    agent: agent,
                    onTap: agent.canContact
                        ? () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(context, agent);
                          }
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RandomAgentOption extends StatelessWidget {
  const _RandomAgentOption({
    required this.availableCount,
    required this.onTap,
  });

  final int availableCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    final enabled = onTap != null;
    return TactilePressScale(
      enabled: enabled,
      pressedScale: 0.98,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: enabled ? OriginColors.raised : TwitchDiscoveryColors.pillBg,
            border: Border.all(
              color: enabled
                  ? mint.withValues(alpha: .46)
                  : TwitchDiscoveryColors.pillBorder,
            ),
          ),
          child: InkWell(
            key: const Key('support-picker-random'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: enabled
                          ? mint.withValues(alpha: .15)
                          : TwitchDiscoveryColors.deckSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shuffle_rounded,
                      size: 20,
                      color: enabled ? mint : OriginColors.muted,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '随机客服',
                          style: TextStyle(
                            color: OriginColors.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          enabled
                              ? '从当前 $availableCount 位在线客服中随机连线 1 位'
                              : '当前暂无可连线的在线客服',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OriginColors.muted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5.5,
                    ),
                    decoration: BoxDecoration(
                      color: enabled ? mint : TwitchDiscoveryColors.deckSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '立即分配',
                          style: TextStyle(
                            color: enabled
                                ? OriginColors.bgDeep
                                : OriginColors.muted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: enabled
                              ? OriginColors.bgDeep
                              : OriginColors.muted,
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
    );
  }
}

class _PickerAgentRow extends StatelessWidget {
  const _PickerAgentRow({required this.agent, required this.onTap});

  final SupportAgent agent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    final available = agent.canContact;
    final statusColor = available ? mint : OriginColors.muted;

    return TactilePressScale(
      enabled: available,
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: available
                ? OriginColors.raised
                : TwitchDiscoveryColors.deckSurface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: available
                  ? TwitchDiscoveryColors.pillBorder
                  : OriginColors.border,
            ),
          ),
          child: InkWell(
            key: Key('support-picker-agent-${agent.id}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: available
                              ? mint.withValues(alpha: .10)
                              : TwitchDiscoveryColors.pillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.headset_mic_rounded,
                          size: 19,
                          color: statusColor,
                        ),
                      ),
                      if (available)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: OriginColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: OriginColors.raised,
                                width: 1.8,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                agent.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: available
                                      ? OriginColors.text
                                      : OriginColors.muted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (agent.status.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: .14),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  agent.status,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (agent.description.isNotEmpty) ...[
                          const SizedBox(height: 2.5),
                          Text(
                            agent.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.muted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: available
                          ? mint.withValues(alpha: .14)
                          : TwitchDiscoveryColors.pillBg,
                      borderRadius: BorderRadius.circular(8),
                      border: available
                          ? null
                          : Border.all(color: OriginColors.border),
                    ),
                    child: Text(
                      available ? '连线' : '忙碌',
                      style: TextStyle(
                        color: available ? mint : OriginColors.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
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
