import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_attachment_models.dart';
import '../../features/chat/chat_image_picker.dart';
import '../twitch_discovery_ui.dart';

/// 触发选择头像图片：移动端提供「从相册选择」与「拍照」，桌面/Web 直接打开文件选择。
Future<ChatPickedImage?> pickAvatarImage(
  BuildContext context,
  ChatImagePicker picker,
) async {
  if (!picker.supportsCamera) {
    final picked = await picker.pickFromGallery(maxCount: 1);
    return picked.firstOrNull;
  }
  final source = await showTwitchModalSheet<String>(
    context,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '更换头像',
              style: TextStyle(
                color: OriginColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '支持 JPG、PNG 或 WebP 格式，不超过 10 MB，短边至少 256px',
              style: TextStyle(color: OriginColors.secondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            _AvatarSourceTile(
              icon: Icons.photo_library_outlined,
              title: '从相册选择',
              subtitle: '选择一张清晰头像照片并进行裁切',
              onTap: () => Navigator.pop(sheetContext, 'gallery'),
            ),
            const SizedBox(height: 8),
            _AvatarSourceTile(
              icon: Icons.photo_camera_outlined,
              title: '拍照',
              subtitle: '使用相机拍摄头像照片',
              onTap: () => Navigator.pop(sheetContext, 'camera'),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == 'gallery') {
    final picked = await picker.pickFromGallery(maxCount: 1);
    return picked.firstOrNull;
  }
  if (source == 'camera') {
    return picker.pickFromCamera();
  }
  return null;
}

class _AvatarSourceTile extends StatelessWidget {
  const _AvatarSourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TwitchDiscoveryColors.pillBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TwitchDiscoveryColors.pillBorder),
          ),
          child: Row(
            children: [
              Icon(icon, color: OriginColors.accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: OriginColors.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
