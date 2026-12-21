import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_attachment_models.dart';
import '../../features/chat/chat_image_picker.dart';
import '../../features/chat/chat_presets.dart';
import '../twitch_discovery_ui.dart';

/// 触发选择待发送图片：移动端提供「相册（最多 3 张）」与「拍照」，桌面/Web 直接打开图片选择。
Future<List<ChatPickedImage>> pickChatImages(
  BuildContext context,
  ChatImagePicker picker,
) async {
  if (!picker.supportsCamera) {
    return picker.pickFromGallery(maxCount: chatMaxBatchImages);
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
              '发送图片',
              style: TextStyle(
                color: OriginColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '单张图片不超过 20 MB，每次最多选择 3 张',
              style: TextStyle(color: OriginColors.secondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            _SourceActionTile(
              icon: Icons.photo_library_outlined,
              title: '从相册选择',
              subtitle: '最多选择 3 张图片',
              onTap: () => Navigator.pop(sheetContext, 'gallery'),
            ),
            const SizedBox(height: 8),
            _SourceActionTile(
              icon: Icons.photo_camera_outlined,
              title: '拍照发送',
              subtitle: '使用相机拍摄一张图片',
              onTap: () => Navigator.pop(sheetContext, 'camera'),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == 'gallery') {
    return picker.pickFromGallery(maxCount: chatMaxBatchImages);
  }
  if (source == 'camera') {
    final photo = await picker.pickFromCamera();
    return photo == null ? const [] : [photo];
  }
  return const [];
}

class _SourceActionTile extends StatelessWidget {
  const _SourceActionTile({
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
