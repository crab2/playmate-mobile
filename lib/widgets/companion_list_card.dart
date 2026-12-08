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
    final ringColor = online
        ? TwitchDiscoveryColors.liveHot
        : busy
        ? OriginColors.warning
        : OriginColors.borderStrong;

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
            color: TwitchDiscoveryColors.cardGlass,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: online
                  ? TwitchDiscoveryColors.violet.withValues(alpha: .54)
                  : TwitchDiscoveryColors.pillBorder,
              width: online ? 1.15 : 1.0,
            ),
            boxShadow: [
              const BoxShadow(
                color: Color(0x4404090D),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
              if (online)
                BoxShadow(
                  color: TwitchDiscoveryColors.violet.withValues(alpha: .10),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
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
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final avatarWidth = (constraints.maxWidth * 0.30).clamp(
                    84.0,
                    108.0,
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
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: ringColor,
                                          width: 1.6,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          9.5,
                                        ),
                                        child: OriginMedia.forCompanion(
                                          companion,
                                          fit: BoxFit.cover,
                                          alignment: const Alignment(0, -0.25),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (online)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: BoxDecoration(
                                          color: OriginColors.info,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: OriginColors.bgDeep,
                                            width: 1.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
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
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 15.5,
                                                    height: 1.2,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.verified_rounded,
                                                size: 14,
                                                color: TwitchDiscoveryColors
                                                    .violetText,
                                              ),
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
                                            color: price == null
                                                ? OriginColors.secondary
                                                : OriginColors.signal,
                                            fontSize: 15,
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
                                        TwitchLiveBadge(
                                          compact: true,
                                          label: online
                                              ? '实时可约'
                                              : companion.statusLabel,
                                          background: online
                                              ? TwitchDiscoveryColors.liveRed
                                              : busy
                                              ? const Color(0xFFB45309)
                                              : const Color(0xFF283240),
                                          showDot: online || busy,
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
                                            style: const TextStyle(
                                              color: TwitchDiscoveryColors
                                                  .violetText,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: [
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
                                                  BorderRadius.circular(5),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: TwitchDiscoveryColors
                                                      .pillBg,
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                  border: Border.all(
                                                    color: TwitchDiscoveryColors
                                                        .pillBorder,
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
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w800,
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
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: [
                                          for (final item
                                              in companion.specialties.take(3))
                                            TagPill(label: item, compact: true),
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
                                          color: OriginColors.secondary,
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
                                              foregroundColor:
                                                  OriginColors.text,
                                              side: const BorderSide(
                                                color: TwitchDiscoveryColors
                                                    .pillBorder,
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
                                                const SizedBox(width: 3),
                                                const Icon(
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
