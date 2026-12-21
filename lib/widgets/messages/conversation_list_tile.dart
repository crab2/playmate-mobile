import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/conversation_presentation.dart';
import '../../features/orders/room_models.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';

/// 单条会话卡片（支持私聊、客服咨询、订单群聊、语音找人试音群与只读历史会话）。
class ConversationListTile extends StatelessWidget {
  const ConversationListTile({
    super.key,
    required this.room,
    required this.currentUserId,
    required this.unreadCount,
    required this.voiceActive,
    required this.onTap,
  });

  final OrderRoomSnapshot room;
  final String currentUserId;
  final int unreadCount;
  final bool voiceActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = conversationDisplayTitle(room, currentUserId);
    final counterpart = conversationCounterpart(room, currentUserId);
    final typeLabel = conversationTypeLabel(room);
    final orderShort = room.isGroupConversation && !room.isHistoryOnly
        ? conversationOrderShortLabel(room.orderNo)
        : null;
    final timeLabel = formatConversationListTime(room.lastCommunicationTime);
    final rawPreview = conversationMessagePreview(room.lastMessagePreview);
    final preview = rawPreview.isNotEmpty
        ? rawPreview
        : (room.isHistoryOnly
              ? '历史聊天记录，仅可查看'
              : room.isClosed
              ? '会话已结束，可查看历史消息'
              : '暂无消息');
    final memberCount = room.resolvedMemberCount;
    final hasUnread = unreadCount > 0 && !room.isHistoryOnly;
    final accent = _accentColor();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label:
            '$title，$typeLabel${hasUnread ? '，$unreadCount 条未读消息' : ''}${voiceActive ? '，语音中' : ''}',
        child: TwitchCard(
          key: Key('conversation-tile-${room.id}'),
          backgroundColor: TwitchDiscoveryColors.cardGlass,
          borderColor: voiceActive
              ? OriginColors.accent.withValues(alpha: .65)
              : hasUnread
              ? accent.withValues(alpha: .58)
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _ConversationAvatar(
                room: room,
                title: title,
                avatarUrl: counterpart?.avatarUrl ?? '',
                accent: accent,
                unreadCount: hasUnread ? unreadCount : 0,
                voiceActive: voiceActive,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                flex: 2,
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OriginColors.text,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (orderShort != null) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    orderShort,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.muted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (timeLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            timeLabel,
                            style: TextStyle(
                              color: hasUnread
                                  ? OriginColors.secondary
                                  : OriginColors.muted,
                              fontSize: 11,
                              fontWeight: hasUnread
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: hasUnread
                                  ? OriginColors.text
                                  : OriginColors.secondary,
                              fontSize: 12.5,
                              fontWeight: hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ConversationMetaPill(
                          label: room.isGroupConversation &&
                                  !room.isHistoryOnly &&
                                  memberCount > 0
                              ? '$typeLabel · $memberCount 人'
                              : room.isClosed && !room.isHistoryOnly
                              ? '$typeLabel · 已结束'
                              : typeLabel,
                          accent: accent,
                          voiceActive: voiceActive,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _accentColor() {
    if (room.isHistoryOnly) return OriginColors.muted;
    if (room.isSupportRoom) return OriginColors.info;
    if (room.isPrivateConversation) {
      return OriginColors.accent;
    }
    if (room.isAuditionRoom) return OriginColors.infoDeep;
    return OriginColors.accent;
  }
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({
    required this.room,
    required this.title,
    required this.avatarUrl,
    required this.accent,
    required this.unreadCount,
    required this.voiceActive,
  });

  final OrderRoomSnapshot room;
  final String title;
  final String avatarUrl;
  final Color accent;
  final int unreadCount;
  final bool voiceActive;

  @override
  Widget build(BuildContext context) {
    final hasNetworkAvatar =
        room.isPrivateConversation &&
        (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'));
    final badgeIcon = room.isHistoryOnly
        ? Icons.history_rounded
        : room.isSupportRoom
        ? Icons.support_agent_rounded
        : room.isAuditionRoom
        ? Icons.headset_mic_rounded
        : room.isOrderFulfillmentRoom
        ? Icons.groups_rounded
        : room.isGroupConversation
        ? Icons.forum_rounded
        : Icons.person_rounded;

    final avatarBody = hasNetworkAvatar
        ? ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: OriginMedia(
              url: avatarUrl,
              width: 46,
              height: 46,
              fit: BoxFit.cover,
              semanticLabel: title,
              placeholderIcon: badgeIcon,
            ),
          )
        : Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: .26),
                  accent.withValues(alpha: .08),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: .46)),
            ),
            alignment: Alignment.center,
            child: room.isPrivateConversation && !room.isSupportRoom
                ? Text(
                    title.isNotEmpty ? title.characters.first : '聊',
                    style: TextStyle(
                      color: accent,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : Icon(badgeIcon, size: 22, color: accent),
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatarBody,
        if (unreadCount > 0)
          Positioned(
            top: -5,
            right: -5,
            child: Container(
              key: Key('conversation-unread-${room.id}'),
              constraints: const BoxConstraints(minWidth: 19),
              height: 19,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: OriginColors.hot,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: OriginColors.surface, width: 1.8),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        if (voiceActive)
          Positioned(
            bottom: -3,
            right: -3,
            child: Container(
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                color: OriginColors.signal,
                shape: BoxShape.circle,
                border: Border.all(color: OriginColors.surface, width: 1.8),
              ),
              child: const Icon(
                Icons.graphic_eq_rounded,
                size: 10,
                color: OriginColors.ink,
              ),
            ),
          ),
      ],
    );
  }
}

class _ConversationMetaPill extends StatelessWidget {
  const _ConversationMetaPill({
    required this.label,
    required this.accent,
    required this.voiceActive,
  });

  final String label;
  final Color accent;
  final bool voiceActive;

  @override
  Widget build(BuildContext context) {
    final tone = voiceActive ? OriginColors.accent : accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: .32)),
      ),
      child: Text(
        voiceActive ? '语音中' : label,
        style: TextStyle(
          color: tone,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
