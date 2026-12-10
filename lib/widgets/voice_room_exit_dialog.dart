import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

enum VoiceRoomExitAction { minimize, leave }

const Key voiceExitDialogKey = Key('voice-exit-dialog');
const Key voiceExitDialogMinimizeKey = Key('voice-exit-dialog-minimize');
const Key voiceExitDialogLeaveKey = Key('voice-exit-dialog-leave');
const Key voiceExitDialogCancelKey = Key('voice-exit-dialog-cancel');

/// 点击语音房内「退出房间」按钮时弹出的操作确认弹框，提供「最小化房间」和「退出房间」。
Future<VoiceRoomExitAction?> showVoiceRoomExitDialog(
  BuildContext context, {
  bool isPreSale = false,
  bool isFulfillmentRoom = false,
}) {
  return showDialog<VoiceRoomExitAction>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _VoiceRoomExitDialog(
      isPreSale: isPreSale,
      isFulfillmentRoom: isFulfillmentRoom,
    ),
  );
}

class _VoiceRoomExitDialog extends StatelessWidget {
  const _VoiceRoomExitDialog({
    required this.isPreSale,
    required this.isFulfillmentRoom,
  });

  final bool isPreSale;
  final bool isFulfillmentRoom;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final description = isFulfillmentRoom
        ? '最小化房间可保持语音通话。退出房间会断开语音，进行中的服务仍会继续计时。'
        : isPreSale
        ? '最小化房间将在后台保持售前语音通话，点击悬浮图标可随时返回；退出房间将结束当前语音。'
        : '最小化房间将在后台保持语音通话，点击悬浮图标可随时返回；退出房间将断开当前语音连接。';

    return Dialog(
      key: voiceExitDialogKey,
      backgroundColor: const Color(0xFF15182B),
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: TwitchDiscoveryColors.pillBorder.withValues(alpha: 0.95),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 332),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.14),
                      border: Border.all(color: accent.withValues(alpha: 0.38)),
                    ),
                    child: Icon(
                      Icons.headset_mic_rounded,
                      color: accent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      '离开语音房',
                      style: TextStyle(
                        color: OriginColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    key: voiceExitDialogCancelKey,
                    tooltip: '取消',
                    onPressed: () => Navigator.of(context).pop(),
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: OriginColors.muted,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                description,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  key: voiceExitDialogMinimizeKey,
                  onPressed: () =>
                      Navigator.of(context).pop(VoiceRoomExitAction.minimize),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: OriginColors.bgDeep,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.close_fullscreen_rounded, size: 18),
                  label: const Text(
                    '最小化房间',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  key: voiceExitDialogLeaveKey,
                  onPressed: () =>
                      Navigator.of(context).pop(VoiceRoomExitAction.leave),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: OriginColors.danger,
                    backgroundColor: OriginColors.danger.withValues(alpha: 0.1),
                    side: BorderSide(
                      color: OriginColors.danger.withValues(alpha: 0.62),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.call_end_rounded, size: 18),
                  label: const Text(
                    '退出房间',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
