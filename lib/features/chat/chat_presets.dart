import 'dart:typed_data';

/// 与 PC 客户端 `COMMUNICATION_EMOJIS` 完全一致的常用 Unicode 表情。
const List<String> chatEmojis = [
  '😀',
  '😊',
  '😂',
  '🥳',
  '😍',
  '🤝',
  '👍',
  '👏',
  '🎮',
  '🎤',
  '🔥',
  '✨',
  '💜',
  '❤️',
  '✅',
  '🙏',
];

/// 与 PC 客户端 `COMMUNICATION_SHORTCUTS` 一致的客服咨询常用语。
const List<String> supportChatShortcuts = [
  '你好，请问现在方便吗？',
  '可以介绍一下服务内容吗？',
  '我想确认可预约时间',
  '谢谢，辛苦了',
];

/// 与 PC 客户端 `ROOM_SHORTCUTS` 一致的房间 / 陪玩聊天常用语。
const List<String> roomChatShortcuts = [
  '上号上号',
  '歪歪能听到吗',
  '来啦，已进房',
  '老板带我飞',
  '这把稳了',
  '稳住我们能赢',
  '老板小心，我保你',
  '奈斯！漂亮',
  '辛苦啦，合作愉快',
  '谢谢老板',
  '求个五星好评',
];

/// 与 PC 客户端 `src/shared/media-limits.json` 一致的图片大小上限（20 MiB）。
const int chatImageMaxBytes = 20 * 1024 * 1024;

/// 单次最多选择的图片张数，与 PC 客户端一致。
const int chatMaxBatchImages = 3;

/// 输入短词触发快捷表情联想的最大字符数，与 PC 客户端一致。
const int chatQuickStickerMaxQueryLength = 5;

/// 快捷表情联想展示上限，与 PC 客户端一致。
const int chatQuickStickerLimit = 8;

/// 消息文本长度上限，与 PC 客户端一致。
const int chatMessageMaxLength = 500;

/// 推断图片 MIME 类型：优先校验已知图片魔数，再依据声明类型和扩展名判断。
String inferChatImageMimeType(
  String fileName,
  Uint8List bytes, {
  String? declaredMimeType,
}) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  final declared = (declaredMimeType ?? '').trim().toLowerCase();
  if (declared.startsWith('image/')) {
    return declared == 'image/jpg' ? 'image/jpeg' : declared;
  }
  final lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.heic')) return 'image/heic';
  if (lower.endsWith('.bmp')) return 'image/bmp';
  return '';
}

/// 校验待发送图片：与 PC 客户端 `validateChatAttachmentFile` 保持一致。
String? validateChatImage({
  required Uint8List bytes,
  required String fileName,
  String? mimeType,
  int maxBytes = chatImageMaxBytes,
}) {
  if (bytes.isEmpty) return '不能发送空文件';
  final resolvedMime = inferChatImageMimeType(
    fileName,
    bytes,
    declaredMimeType: mimeType,
  );
  if (!resolvedMime.startsWith('image/')) {
    return '仅支持发送图片文件';
  }
  if (bytes.length > maxBytes) {
    final mb = (maxBytes / (1024 * 1024)).round().clamp(1, 1024);
    return '图片不能超过 ${mb}MB';
  }
  return null;
}
