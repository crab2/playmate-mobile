import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/room_text_chat_screen.dart';
import 'companion_media.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

/// 陪玩清单模式紧凑型信息卡片：
/// 左侧放大展示人像头像，右侧上方呈现核心档案信息（状态、评分、接单数、擅长游戏与简介），
/// 右侧底部并排放置「聊一聊」与「立即约TA」双操作按钮。
class CompanionListItemCard extends StatelessWidget {
  const CompanionListItemCard({
    super.key,
    required this.companion,
    required this.onTap,
  });

  final Companion companion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final own = state.isOwnCompanion(companion);
    final price = companion.hourlyPrice;
    final online = companion.availability == CompanionAvailability.online;
    final busy = companion.availability == CompanionAvailability.busy;
    final dotColor = online
        ? OriginColors.info
        : busy
        ? OriginColors.warning
        : OriginColors.muted;

    final metaGames = companion.games.join(' · ');
    final summaryText = companion.intro.isNotEmpty
        ? companion.intro
        : companion.specialties.join(' · ');

    return TactilePressScale(
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: online
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [OriginColors.raised, TwitchDiscoveryColors.cardBg],
                  )
                : null,
            color: online ? null : TwitchDiscoveryColors.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: online
                  ? TwitchDiscoveryColors.violet.withValues(alpha: .28)
                  : OriginColors.border,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3804090D),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final avatarWidth = (constraints.maxWidth * 0.30).clamp(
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
                            width: avatarWidth,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 116),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned.fill(
                                    child: Container(
                                      key: Key(
                                        'companion-avatar-${companion.id}',
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: OriginColors.border,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child: OriginMedia.forCompanion(
                                          companion,
                                          fit: BoxFit.cover,
                                          alignment: const Alignment(0, -0.25),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (online || busy)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: BoxDecoration(
                                          color: dotColor,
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
                                          child: Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  companion.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: online
                                                        ? OriginColors.text
                                                        : OriginColors
                                                              .secondary,
                                                    fontSize: 15.5,
                                                    height: 1.2,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                              if (online) ...[
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.verified_rounded,
                                                  size: 14,
                                                  color: TwitchDiscoveryColors
                                                      .violetText,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          price == null
                                              ? '待报价'
                                              : '$price ${state.playerCurrencyName}起',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: price == null || !online
                                                ? OriginColors.secondary
                                                : OriginColors.signal,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: online
                                                ? OriginColors.info.withValues(
                                                    alpha: .15,
                                                  )
                                                : busy
                                                ? OriginColors.warning
                                                      .withValues(alpha: .14)
                                                : TwitchDiscoveryColors.pillBg,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            online
                                                ? '实时可约'
                                                : companion.statusLabel,
                                            style: TextStyle(
                                              color: online
                                                  ? OriginColors.info
                                                  : busy
                                                  ? OriginColors.warning
                                                  : OriginColors.muted,
                                              fontSize: 10,
                                              height: 1.1,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            [
                                              if (metaGames.isNotEmpty)
                                                metaGames,
                                              '★ ${companion.rating > 0 ? companion.rating : '—'} · ${companion.orders} 单',
                                            ].join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: online
                                                  ? OriginColors.secondary
                                                  : OriginColors.muted,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (companion.audioUrl.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          TactilePressScale(
                                            pressedScale: 0.92,
                                            child: InkWell(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                playCompanionIntro(
                                                  context,
                                                  companion.audioUrl,
                                                );
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2.5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: TwitchDiscoveryColors
                                                      .pillBg,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: OriginColors.border,
                                                  ),
                                                ),
                                                child: const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.graphic_eq_rounded,
                                                      size: 11.5,
                                                      color:
                                                          TwitchDiscoveryColors
                                                              .violetText,
                                                    ),
                                                    SizedBox(width: 3),
                                                    Text(
                                                      '听听 TA',
                                                      style: TextStyle(
                                                        color: OriginColors
                                                            .secondary,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (companion.specialties.isNotEmpty) ...[
                                      const SizedBox(height: 5.5),
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: [
                                          for (final item
                                              in companion.specialties.take(3))
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6.5,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: TwitchDiscoveryColors
                                                    .pillBg,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                item,
                                                style: TextStyle(
                                                  color: online
                                                      ? OriginColors.secondary
                                                      : OriginColors.muted,
                                                  fontSize: 10,
                                                  height: 1.15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    if (summaryText.isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        summaryText,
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
                                        enabled: !own,
                                        child: SizedBox(
                                          height: 36,
                                          child: OutlinedButton(
                                            key: Key(
                                              'companion-chat-${companion.id}',
                                            ),
                                            onPressed: own
                                                ? null
                                                : () {
                                                    HapticFeedback.selectionClick();
                                                    openCompanionChat(
                                                      context,
                                                      companion,
                                                    );
                                                  },
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(44, 36),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                              backgroundColor:
                                                  TwitchDiscoveryColors.pillBg,
                                              foregroundColor: online
                                                  ? OriginColors.text
                                                  : OriginColors.secondary,
                                              side: const BorderSide(
                                                color: OriginColors.border,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .chat_bubble_outline_rounded,
                                                  size: 13.5,
                                                ),
                                                SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    '聊一聊',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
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
                                              'companion-book-${companion.id}',
                                            ),
                                            onPressed: onTap,
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size(44, 36),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                              backgroundColor: online
                                                  ? OriginColors.signal
                                                  : OriginColors.raised,
                                              foregroundColor: online
                                                  ? OriginColors.bgDeep
                                                  : OriginColors.secondary,
                                              side: online
                                                  ? null
                                                  : const BorderSide(
                                                      color:
                                                          OriginColors.border,
                                                    ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    own ? '查看主页' : '立即约TA',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                if (online) ...[
                                                  const SizedBox(width: 3),
                                                  const Icon(
                                                    Icons.arrow_forward_rounded,
                                                    size: 13.5,
                                                  ),
                                                ],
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
