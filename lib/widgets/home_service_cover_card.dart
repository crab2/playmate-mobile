import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

/// 推荐服务层叠轮播中的单张服务卡片：
/// - 根据 [focusT]（`1.0` 为居中主卡，`0.0` 为左右叠放副卡）平滑插值边框高亮、
///   柔光阴影、暗层遮罩与底部行动按钮显隐；
/// - 居中聚焦时点击进入服务详情，处于两侧副卡位时点击可将其切换居中。
class HomeServiceCoverCard extends StatelessWidget {
  const HomeServiceCoverCard({
    super.key,
    required this.service,
    required this.currencyName,
    required this.focusT,
    required this.compact,
    required this.onTap,
    this.cardKey,
  });

  final ClubService service;
  final String currencyName;
  final double focusT;
  final bool compact;
  final VoidCallback onTap;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    final t = focusT.clamp(0.0, 1.0);
    final isFocused = t > 0.6;
    final visibleTags = service.tags.take(2).toList();
    final borderColor = Color.lerp(
      Colors.white.withValues(alpha: 0.16),
      OriginColors.signal.withValues(alpha: 0.58),
      t,
    )!;
    final dimAlpha = (1.0 - t) * 0.48;

    return Semantics(
      button: true,
      selected: isFocused,
      label: isFocused
          ? '${service.game}，${service.name}，${service.startingPrice} $currencyName起，点击查看详情'
          : '${service.game}，点击切换至居中预览',
      child: Material(
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: 0.9 + t * 0.35,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.34 + t * 0.18),
                blurRadius: 12 + t * 10,
                offset: Offset(0, 4 + t * 4),
              ),
              if (t > 0.25)
                BoxShadow(
                  color: OriginColors.signal.withValues(alpha: 0.14 * t),
                  blurRadius: 18 * t,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              key: cardKey,
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  OriginMedia(
                    url: service.coverUrl,
                    asset: service.coverAsset,
                    fit: BoxFit.cover,
                    semanticLabel: '${service.game} 服务',
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x3D080D14),
                          Color(0x78080D14),
                          Color(0xEB080C12),
                        ],
                        stops: [0.0, 0.46, 1.0],
                      ),
                    ),
                  ),
                  if (dimAlpha > 0.01)
                    IgnorePointer(
                      child: ColoredBox(
                        color: OriginColors.bgDeep.withValues(alpha: dimAlpha),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 9 : 11,
                      compact ? 8 : 10,
                      compact ? 9 : 11,
                      compact ? 8 : 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6.5,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: TwitchDiscoveryColors.violet
                                      .withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(5.5),
                                ),
                                child: Text(
                                  '热推 · ${service.category}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    height: 1.1,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            TwitchFrostedStatPill(
                              textColor: OriginColors.signal,
                              label: '${service.startingPrice} $currencyName',
                            ),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    service.game,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: compact ? 13.5 : 15,
                                      height: 1.15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    service.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFFD5E1DD),
                                      fontSize: compact ? 10 : 11,
                                      height: 1.2,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (!compact && visibleTags.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Row(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < visibleTags.length;
                                          i++
                                        ) ...[
                                          if (i > 0) const SizedBox(width: 4),
                                          Flexible(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5.5,
                                                    vertical: 1.8,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xB80E1622),
                                                borderRadius:
                                                    BorderRadius.circular(4.5),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.14),
                                                ),
                                              ),
                                              child: Text(
                                                visibleTags[i],
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: OriginColors.secondary,
                                                  fontSize: 8.5,
                                                  height: 1.05,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (t > 0.15) ...[
                              const SizedBox(width: 6),
                              Opacity(
                                opacity: ((t - 0.15) / 0.85).clamp(0.0, 1.0),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 7 : 8.5,
                                    vertical: compact ? 4.5 : 5.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.signal,
                                    borderRadius: BorderRadius.circular(7.5),
                                    boxShadow: [
                                      BoxShadow(
                                        color: OriginColors.signal.withValues(
                                          alpha: 0.28,
                                        ),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '去预约',
                                        style: TextStyle(
                                          color: OriginColors.bgDeep,
                                          fontSize: 10,
                                          height: 1.1,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      SizedBox(width: 1.5),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 11.5,
                                        color: OriginColors.bgDeep,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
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
