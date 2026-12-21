import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';
import 'service_consult_button.dart';

/// 服务清单模式卡片，与 [CompanionListItemCard] 保持一致的左图右文卡片结构：
/// 左侧展示圆角封面图（含热推角标），右侧上方呈现服务名称、起售价、游戏与品类、已售数、标签与简介，
/// 右侧底部并排放置「咨询」与「立即下单」双操作按钮。
class ServiceListItemCard extends StatelessWidget {
  const ServiceListItemCard({
    super.key,
    required this.service,
    required this.currency,
    required this.onTap,
    this.startingPrice,
  });

  final ClubService service;
  final String currency;
  final VoidCallback onTap;
  final int? startingPrice;

  @override
  Widget build(BuildContext context) {
    final hasPrice = service.priceAvailable || startingPrice != null;
    final displayPrice = startingPrice ?? service.startingPrice;
    final priceLabel = hasPrice ? '$displayPrice $currency起' : '暂无报价';

    return TactilePressScale(
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: OriginColors.border),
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
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final coverWidth = (constraints.maxWidth * 0.30).clamp(
                    84.0,
                    104.0,
                  );
                  return SizedBox(
                    width: constraints.maxWidth,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: coverWidth,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 116),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(
                                    key: Key('service-cover-${service.id}'),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: OriginColors.border,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          OriginMedia(
                                            url: service.coverUrl,
                                            asset: service.coverAsset,
                                            fit: BoxFit.cover,
                                            semanticLabel:
                                                '${service.game} 游戏服务画面',
                                          ),
                                          const DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.center,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.transparent,
                                                  Color(0x280F172A),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (service.featured)
                                    Positioned(
                                      left: 6,
                                      top: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: OriginColors.signal,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Text(
                                          '热推',
                                          style: TextStyle(
                                            color: OriginColors.ink,
                                            fontSize: 9.5,
                                            height: 1.05,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            service.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: OriginColors.text,
                                              fontSize: 15.5,
                                              height: 1.2,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          priceLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: hasPrice
                                                ? OriginColors.accentDeep
                                                : OriginColors.secondary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4.5),
                                    Row(
                                      children: [
                                        if (service
                                            .primaryCategory
                                            .isNotEmpty) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: OriginColors.limeSoft,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color:
                                                    OriginColors.limeSoftBorder,
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              service.primaryCategory,
                                              style: const TextStyle(
                                                color: OriginColors.accentDeep,
                                                fontSize: 10,
                                                height: 1.1,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Text(
                                            '${service.game} · ${service.category}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: OriginColors.secondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons
                                                  .local_fire_department_rounded,
                                              size: 12,
                                              color: OriginColors.gold,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              '已售 ${service.soldCount ?? '—'}',
                                              style: const TextStyle(
                                                color: OriginColors.muted,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (service.tags.isNotEmpty) ...[
                                      const SizedBox(height: 5.5),
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: [
                                          for (final tag
                                              in service.tags.take(3))
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7.5,
                                                    vertical: 2.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: OriginColors.raised,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                tag,
                                                style: const TextStyle(
                                                  color: OriginColors.secondary,
                                                  fontSize: 10,
                                                  height: 1.15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    if (service
                                        .shortDescription
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        service.shortDescription,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: OriginColors.muted,
                                          fontSize: 11.5,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TactilePressScale(
                                        child: SizedBox(
                                          height: 36,
                                          child: ServiceConsultButton(
                                            key: Key(
                                              'service-consult-${service.id}',
                                            ),
                                            outlined: true,
                                            intent: {
                                              'scene': 1,
                                              'productId': service.id,
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TactilePressScale(
                                        hapticOnPress: true,
                                        child: SizedBox(
                                          height: 36,
                                          child: FilledButton(
                                            key: Key(
                                              'service-order-${service.id}',
                                            ),
                                            onPressed: onTap,
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size(44, 36),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                              backgroundColor:
                                                  OriginColors.signal,
                                              foregroundColor: OriginColors.ink,
                                              side: const BorderSide(
                                                color: OriginColors.limeBorder,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    '立即下单',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                SizedBox(width: 3),
                                                Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 13.5,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
