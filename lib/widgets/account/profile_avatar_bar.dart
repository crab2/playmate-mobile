import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/account/avatar_image.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';

/// 编辑资料页顶部的「账号头像」卡片，与 PC `.account-avatar-bar` 对齐。
class ProfileAvatarBar extends StatelessWidget {
  const ProfileAvatarBar({
    super.key,
    required this.nickname,
    required this.avatarUrl,
    required this.pendingAvatar,
    required this.demoAvatarBytes,
    required this.inspecting,
    required this.disabled,
    required this.onChangeAvatar,
  });

  final String nickname;
  final String avatarUrl;
  final PendingAvatarUpload? pendingAvatar;
  final Uint8List? demoAvatarBytes;
  final bool inspecting;
  final bool disabled;
  final VoidCallback onChangeAvatar;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final buttonLabel = inspecting
        ? '正在读取图片…'
        : pendingAvatar != null
        ? '调整裁切'
        : '更换头像';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardGlass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFD4B16E).withValues(alpha: .35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _AvatarCirclePreview(
            nickname: nickname,
            avatarUrl: avatarUrl,
            pendingBytes: pendingAvatar?.bytes ?? demoAvatarBytes,
            accent: accent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '账号头像',
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  '头像将同步用于玩家、陪玩师及榜单等公开位置',
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('profile-avatar-change-btn'),
                      onPressed: disabled ? null : onChangeAvatar,
                      icon: const Icon(Icons.photo_camera_outlined, size: 16),
                      label: Text(buttonLabel),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        backgroundColor: TwitchDiscoveryColors.pillBg,
                        foregroundColor: OriginColors.text,
                        side: const BorderSide(
                          color: TwitchDiscoveryColors.pillBorder,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (pendingAvatar != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_rounded, size: 15, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            '保存资料后生效',
                            style: TextStyle(
                              color: accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarCirclePreview extends StatelessWidget {
  const _AvatarCirclePreview({
    required this.nickname,
    required this.avatarUrl,
    required this.pendingBytes,
    required this.accent,
  });

  final String nickname;
  final String avatarUrl;
  final Uint8List? pendingBytes;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final trimmed = nickname.trim();
    final initial = trimmed.isNotEmpty ? trimmed.characters.first : '玩';
    return Container(
      width: 64,
      height: 64,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: const Color(0xFFD4B16E).withValues(alpha: .48),
          width: 1.5,
        ),
      ),
      child: ClipOval(
        child: pendingBytes != null
            ? Image.memory(
                pendingBytes!,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                semanticLabel: '待保存头像预览',
              )
            : avatarUrl.startsWith('http://') ||
                  avatarUrl.startsWith('https://')
            ? OriginMedia(
                url: avatarUrl,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                placeholderIcon: Icons.person_outline,
                semanticLabel: '账号头像',
              )
            : Container(
                alignment: Alignment.center,
                color: accent.withValues(alpha: .16),
                child: Text(
                  initial,
                  style: TextStyle(
                    fontSize: 24,
                    color: accent,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
      ),
    );
  }
}
