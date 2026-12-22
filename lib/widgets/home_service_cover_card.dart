import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'origin_ui.dart';

/// 推荐服务层叠轮播中的单张服务卡片（Apple App Store 扁平上下分栏卡）：
/// - 上半区完整展示游戏封面与克制纯色半透徽标，无暗色渐变遮罩；
/// - 下半区采用纯白平面信息栏承载游戏名、副标题、标签与扁平主操作胶囊，无渐变、无外发光阴影。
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
      const Color(0xFFE5E5EA),
      const Color(0xFFC7C7CC),
      t,
    )!;
    final dimAlpha = (1.0 - t) * 0.36;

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
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: 0.5 + t * 0.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15.5),
            child: InkWell(
              key: cardKey,
              onTap: onTap,
              splashColor: const Color(0x0A000000),
              highlightColor: const Color(0x06000000),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: Color(0xFFE5E5EA)),
                            OriginMedia(
                              url: service.coverUrl,
                              asset: service.coverAsset,
                              fit: BoxFit.cover,
                              semanticLabel: '${service.game} 服务',
                            ),
                            Positioned(
                              left: compact ? 8 : 10,
                              right: compact ? 8 : 10,
                              top: compact ? 7 : 9,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC1C1C1E),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: const BoxDecoration(
                                              color: OriginColors.signal,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4.5),
                                          Flexible(
                                            child: Text(
                                              '热推 · ${service.category}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                height: 1.1,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xCC1C1C1E),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${service.startingPrice} $currencyName',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OriginColors.signal,
                                        fontSize: 10.5,
                                        height: 1.1,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        color: OriginColors.surface,
                        padding: EdgeInsets.fromLTRB(
                          compact ? 9 : 11,
                          compact ? 5.5 : 7.5,
                          compact ? 9 : 11,
                          compact ? 6.5 : 8.5,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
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
                                      color: const Color(0xFF1C1C1E),
                                      fontSize: compact ? 13 : 14.5,
                                      height: 1.15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.25,
                                    ),
                                  ),
                                  const SizedBox(height: 1.5),
                                  Text(
                                    service.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFF636366),
                                      fontSize: compact ? 10 : 11,
                                      height: 1.2,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  if (!compact && visibleTags.isNotEmpty) ...[
                                    const SizedBox(height: 4.5),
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
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF2F2F7),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                visibleTags[i],
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Color(0xFF636366),
                                                  fontSize: 8.5,
                                                  height: 1.05,
                                                  fontWeight: FontWeight.w600,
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
                              const SizedBox(width: 8),
                              Opacity(
                                opacity: ((t - 0.15) / 0.85).clamp(0.0, 1.0),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 9 : 11,
                                    vertical: compact ? 5 : 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.signal,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '去预约',
                                        style: TextStyle(
                                          color: Color(0xFF1C1C1E),
                                          fontSize: 10.5,
                                          height: 1.1,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 1.5),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 11.5,
                                        color: Color(0xFF1C1C1E),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (dimAlpha > 0.01)
                    IgnorePointer(
                      child: ColoredBox(
                        color: const Color(0xFFF2F2F7).withValues(
                          alpha: dimAlpha,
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
