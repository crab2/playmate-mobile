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
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF13272D), Color(0xFF0E1822)],
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: mint.withValues(alpha: .78), width: 1.15),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2850E8C1),
            blurRadius: 18,
            offset: Offset(0, 5),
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
                  color: mint.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: mint, width: 1.5),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: mint,
                  size: 24,
                ),
              ),
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: mint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF112227),
                      width: 1.8,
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
                    color: Colors.white,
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
                foregroundColor: OriginColors.bgDeep,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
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
            borderRadius: BorderRadius.circular(13),
            gradient: available
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF131D27), Color(0xFF0E151D)],
                  )
                : null,
            color: available ? null : TwitchDiscoveryColors.cardBg,
            border: Border.all(
              color: recommended && available
                  ? mint.withValues(alpha: .55)
                  : available
                  ? const Color(0x4050E8C1)
                  : TwitchDiscoveryColors.pillBorder,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4504090D),
                blurRadius: 16,
                offset: Offset(0, 6),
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
            borderRadius: BorderRadius.circular(13),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: available
                              ? mint.withValues(alpha: .12)
                              : TwitchDiscoveryColors.pillBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor, width: 1.5),
                          boxShadow: available
                              ? [
                                  BoxShadow(
                                    color: mint.withValues(alpha: .20),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          Icons.headset_mic_rounded,
                          color: statusColor,
                          size: 23,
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
                              color: mint,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: OriginColors.bgDeep,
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
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (recommended && available) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.signal.withValues(
                                    alpha: .16,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: OriginColors.signal.withValues(
                                      alpha: .55,
                                    ),
                                  ),
                                ),
                                child: const Text(
                                  '推荐优先',
                                  style: TextStyle(
                                    color: OriginColors.signal,
                                    fontSize: 9.5,
                                    height: 1.05,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                            if (agent.status.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: .14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  agent.status,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (statusLine.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            statusLine,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.secondary,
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
                        ? FilledButton(
                            onPressed: busy ? null : onContact,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 42),
                              backgroundColor: mint,
                              foregroundColor: OriginColors.bgDeep,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: const Text('咨询'),
                          )
                        : OutlinedButton(
                            onPressed: null,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(64, 42),
                              foregroundColor: OriginColors.muted,
                              side: const BorderSide(
                                color: OriginColors.border,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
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
