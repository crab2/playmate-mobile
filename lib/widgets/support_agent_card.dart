import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../features/reception/reception_repository.dart';
import '../features/reception/reception_state.dart';
import 'discovery_interactions.dart';
import 'twitch_discovery_ui.dart';

/// 正在进行中或排队中的当前接待恢复卡片（保留「继续当前咨询」精确交互与提示）。
class ActiveReceptionCard extends StatelessWidget {
  const ActiveReceptionCard({
    super.key,
    required this.active,
    required this.busy,
    required this.onResume,
  });

  final ActiveReception active;
  final bool busy;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [OriginColors.infoSoft, OriginColors.surface],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OriginColors.infoBorder),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: mint.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: mint.withValues(alpha: .45)),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: mint,
                  size: 22,
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: OriginColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: TwitchDiscoveryColors.cardBg,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active.agentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  active.label,
                  style: const TextStyle(
                    color: mint,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TactilePressScale(
            enabled: !busy,
            child: FilledButton(
              onPressed: busy ? null : onResume,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                backgroundColor: mint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text('继续当前咨询'),
            ),
          ),
        ],
      ),
    );
  }
}

/// 升级后的专属客服席位卡：强化在线状态环、优先推荐识别与弹性点击反馈。
class SupportAgentCard extends StatelessWidget {
  const SupportAgentCard({
    super.key,
    required this.agent,
    required this.busy,
    required this.onContact,
    this.recommended = false,
  });

  final SupportAgent agent;
  final bool busy;
  final VoidCallback onContact;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final available = agent.canContact;
    const mint = TwitchDiscoveryColors.supportMint;
    final statusColor = available ? mint : OriginColors.muted;
    final statusLine = [
      agent.status,
      agent.description,
    ].where((s) => s.isNotEmpty).join(' · ');

    return TactilePressScale(
      pressedScale: 0.985,
      enabled: available && !busy,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: OriginColors.surface,
            border: Border.all(
              color: recommended && available
                  ? OriginColors.infoBorder
                  : OriginColors.border,
            ),
            boxShadow: const [
              BoxShadow(
                color: OriginColors.cardShadow,
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            onTap: busy || !available
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onContact();
                  },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: available
                              ? mint.withValues(alpha: .10)
                              : TwitchDiscoveryColors.pillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.headset_mic_rounded,
                          color: statusColor,
                          size: 22,
                        ),
                      ),
                      if (available)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: OriginColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: TwitchDiscoveryColors.cardBg,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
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
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (recommended && available) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.infoSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: OriginColors.infoBorder,
                                  ),
                                ),
                                child: const Text(
                                  '推荐',
                                  style: TextStyle(
                                    color: mint,
                                    fontSize: 10,
                                    height: 1.05,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                            if (agent.status.isNotEmpty && !available) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: TwitchDiscoveryColors.pillBg,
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
                        if (statusLine.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            statusLine,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.muted,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  TactilePressScale(
                    enabled: !busy && available,
                    child: available
                        ? TextButton(
                            onPressed: busy ? null : onContact,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(58, 36),
                              backgroundColor: mint.withValues(alpha: .14),
                              foregroundColor: mint,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('咨询'),
                                SizedBox(width: 2),
                                Icon(Icons.chevron_right_rounded, size: 15),
                              ],
                            ),
                          )
                        : OutlinedButton(
                            onPressed: null,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(58, 36),
                              foregroundColor: OriginColors.muted,
                              side: const BorderSide(
                                color: OriginColors.border,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('咨询'),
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
