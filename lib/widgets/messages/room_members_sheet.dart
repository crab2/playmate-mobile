import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/conversation_presentation.dart';
import '../../features/orders/room_models.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';

/// 群聊成员列表弹窗：展示成员头像、身份（玩家 / 陪玩 / 客服）与语音在线状态。
Future<void> showRoomMembersSheet(
  BuildContext context, {
  required String roomTitle,
  required List<OrderRoomMember> members,
  required String currentUserId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final activeMembers = members.where((m) => m.inRoom).toList();
      final inactiveMembers = members.where((m) => !m.inRoom).toList();
      final ordered = [...activeMembers, ...inactiveMembers];
      return SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFF0E151E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            border: Border(top: BorderSide(color: TwitchDiscoveryColors.pillBorder)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.pillBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '群成员（${activeMembers.length}）',
                            style: const TextStyle(
                              color: OriginColors.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (roomTitle.isNotEmpty)
                            Text(
                              roomTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: OriginColors.border),
              Flexible(
                child: ordered.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(28),
                        child: Text(
                          '暂无成员信息',
                          style: TextStyle(color: OriginColors.secondary),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: ordered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final member = ordered[index];
                          final isSelf =
                              currentUserId.isNotEmpty &&
                              member.userType == 2 &&
                              member.userId == currentUserId;
                          final displayName = conversationParticipantName(
                            member.name,
                            userType: member.userType,
                            role: member.role,
                          );
                          final roleColor = member.role == '客服'
                              ? TwitchDiscoveryColors.supportMint
                              : member.role == '陪玩'
                              ? TwitchDiscoveryColors.companionViolet
                              : OriginColors.signal;
                          final hasAvatar =
                              member.avatarUrl.startsWith('http://') ||
                              member.avatarUrl.startsWith('https://');
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: TwitchDiscoveryColors.cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: member.voiceOnline
                                    ? OriginColors.signal.withValues(alpha: .45)
                                    : TwitchDiscoveryColors.pillBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                if (hasAvatar)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: OriginMedia(
                                      url: member.avatarUrl,
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                      placeholderIcon: Icons.person_rounded,
                                    ),
                                  )
                                else
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: roleColor.withValues(alpha: .16),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: roleColor.withValues(alpha: .4),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      member.name.isNotEmpty
                                          ? member.name.characters.first
                                          : '成',
                                      style: TextStyle(
                                        color: roleColor,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              isSelf
                                                  ? '$displayName（我）'
                                                  : displayName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: OriginColors.text,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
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
                                              color: roleColor.withValues(
                                                alpha: .15,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              member.role,
                                              style: TextStyle(
                                                color: roleColor,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        !member.inRoom
                                            ? '已离开房间'
                                            : member.voiceOnline
                                            ? '语音在线'
                                            : '文字房成员',
                                        style: TextStyle(
                                          color: member.voiceOnline
                                              ? OriginColors.signal
                                              : OriginColors.muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (member.voiceOnline)
                                  const Icon(
                                    Icons.graphic_eq_rounded,
                                    size: 18,
                                    color: OriginColors.signal,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
