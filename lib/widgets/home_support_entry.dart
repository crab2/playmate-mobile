import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// 首页第一屏底部「找陪玩 · 专属客服」直达入口卡片：
/// - 延续「找陪玩 → 客服」频道的薄荷青语义色，一眼区分于双榜与推荐服务；
/// - 点击直接跳转至找陪玩客服大厅（`FindMethod.support`），承接 1 对 1 匹配需求。
class HomeSupportEntryCard extends StatelessWidget {
  const HomeSupportEntryCard({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    final badgeSize = compact ? 36.0 : 40.0;

    return Semantics(
      button: true,
      label: '找陪玩 · 专属客服，在线接待，1 对 1 推荐队友、档期协调、需求定制，点击去咨询',
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xF5102A2E),
                Color(0xF50F1822),
                Color(0xF5102329),
              ],
              stops: [0.0, 0.58, 1.0],
            ),
            border: Border.all(
              color: mint.withValues(alpha: 0.48),
              width: 1.05,
            ),
            boxShadow: [
              BoxShadow(
                color: mint.withValues(alpha: 0.11),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: InkWell(
            key: const Key('home-support-entry-tap'),
            borderRadius: BorderRadius.circular(12),
            splashColor: mint.withValues(alpha: 0.16),
            highlightColor: mint.withValues(alpha: 0.08),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: compact ? 8 : 10,
              ),
              child: Row(
                children: [
                  _SupportEmblem(size: badgeSize, compact: compact),
                  SizedBox(width: compact ? 9 : 11),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '找陪玩 · 专属客服',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 12.8 : 13.8,
                                  height: 1.15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.8,
                              ),
                              decoration: BoxDecoration(
                                color: mint.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: mint.withValues(alpha: 0.40),
                                  width: 0.75,
                                ),
                              ),
                              child: Text(
                                '在线接待',
                                style: TextStyle(
                                  color: mint,
                                  fontSize: compact ? 8.5 : 9,
                                  height: 1.05,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: compact ? 2.5 : 3.5),
                        Text(
                          '1 对 1 推荐队友 · 档期协调 · 需求定制',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: compact ? 10 : 10.8,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: compact ? 8 : 10),
                  _SupportCtaPill(compact: compact),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SupportEmblem extends StatelessWidget {
  const _SupportEmblem({required this.size, required this.compact});

  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: mint.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(compact ? 10 : 11),
            border: Border.all(color: mint.withValues(alpha: 0.52)),
          ),
          child: Icon(
            Icons.headset_mic_rounded,
            color: mint,
            size: compact ? 19 : 21,
          ),
        ),
        Positioned(
          top: -2.5,
          right: -2.5,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: mint,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF0E1E24), width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: mint.withValues(alpha: 0.65),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SupportCtaPill extends StatelessWidget {
  const _SupportCtaPill({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8.5 : 10,
        vertical: compact ? 5.5 : 6.5,
      ),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(9),
        boxShadow: [
          BoxShadow(
            color: mint.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '去咨询',
            style: TextStyle(
              color: OriginColors.bgDeep,
              fontSize: compact ? 10.5 : 11,
              height: 1.1,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.arrow_forward_rounded,
            size: compact ? 12 : 13,
            color: OriginColors.bgDeep,
          ),
        ],
      ),
    );
  }
}
