import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'twitch_discovery_ui.dart';

/// 首页第一屏底部吸附的「找陪玩 · 专属客服」直达栏：
/// - `docked: true` 时作为全宽底栏紧密吸附于底部导航栏正上方，带有清新薄荷青微渐变底面与顶部细描边；
/// - 点击直接跳转至找陪玩客服大厅（`FindMethod.support`），承接 1 对 1 匹配需求。
class HomeSupportEntryCard extends StatelessWidget {
  const HomeSupportEntryCard({
    super.key,
    required this.onTap,
    this.compact = false,
    this.docked = false,
  });

  final VoidCallback onTap;
  final bool compact;
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final badgeSize = docked
        ? (compact ? 32.0 : 36.0)
        : (compact ? 34.0 : 38.0);
    final radius = docked ? BorderRadius.zero : BorderRadius.circular(16);

    final decoration = docked
        ? const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xFFECFBF8),
                Color(0xFFFFFFFF),
                Color(0xFFF3FDFA),
              ],
              stops: [0.0, 0.54, 1.0],
            ),
            border: Border(
              top: BorderSide(color: Color(0xFFC5EAE5), width: 1.0),
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x0E0F172A),
                blurRadius: 12,
                offset: Offset(0, -3),
              ),
            ],
          )
        : BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
          );

    return Semantics(
      button: true,
      label: '找陪玩 · 专属客服，在线接待，1 对 1 推荐陪玩、档期协调、需求定制，点击去咨询',
      child: TactilePressScale(
        pressedScale: docked ? 0.992 : 0.985,
        hapticOnPress: true,
        child: Container(
          width: docked ? double.infinity : null,
          decoration: decoration,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('home-support-entry-tap'),
              borderRadius: radius,
              splashColor: OriginColors.info.withValues(alpha: 0.10),
              highlightColor: OriginColors.info.withValues(alpha: 0.05),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: docked
                      ? (compact ? 12 : 16)
                      : (compact ? 11 : 13),
                  vertical: docked
                      ? (compact ? 7.5 : 9)
                      : (compact ? 8.5 : 10),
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
                                    color: OriginColors.ink,
                                    fontSize: compact ? 13 : 14,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.infoSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: OriginColors.infoBorder,
                                    width: 0.7,
                                  ),
                                ),
                                child: Text(
                                  '在线接待',
                                  style: TextStyle(
                                    color: OriginColors.infoDeep,
                                    fontSize: compact ? 8.5 : 9.5,
                                    height: 1.05,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: compact ? 2 : 2.5),
                          Text(
                            '1 对 1 推荐陪玩 · 档期协调 · 需求定制',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: OriginColors.secondary,
                              fontSize: compact ? 10 : 11,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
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
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF14B8A6), Color(0xFF0D9488)],
            ),
            borderRadius: BorderRadius.circular(compact ? 10 : 11),
            boxShadow: const [
              BoxShadow(
                color: Color(0x300D9488),
                blurRadius: 8,
                offset: Offset(0, 2.5),
              ),
            ],
          ),
          child: Icon(
            Icons.headset_mic_rounded,
            color: Colors.white,
            size: compact ? 18 : 20,
          ),
        ),
        Positioned(
          top: -2,
          right: -2,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.6),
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
        horizontal: compact ? 10 : 12.5,
        vertical: compact ? 6 : 7,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF14B8A6), mint],
        ),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x280D9488),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '去咨询',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 10.5 : 11.5,
              height: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 2.5),
          Icon(
            Icons.arrow_forward_rounded,
            size: compact ? 12 : 13,
            color: Colors.white,
          ),
        ],
      ),
    );
  }
}
