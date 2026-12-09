import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/json_codec.dart';
import '../../core/config/app_config.dart';

const String chatAttachmentSubBucket = 'chat-attachment';

final RegExp _stickerPathPattern = RegExp(
  r'/chat-attachment/stickers/[a-f0-9]{64}\.(png|jpe?g|gif|webp)$',
  caseSensitive: false,
);
final RegExp _httpSchemePattern = RegExp(r'^https?://', caseSensitive: false);

class ChatPickedImage {
  const ChatPickedImage({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
}

class ChatAttachmentUploadResult {
  const ChatAttachmentUploadResult({
    required this.fileId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.url,
    this.thumbnailUrl,
  });

  final String fileId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String url;
  final String? thumbnailUrl;
}

class ChatAttachmentContent {
  const ChatAttachmentContent({
    required this.fileId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.url,
    this.thumbnailUrl,
    this.stickerId,
    this.sha256,
  });

  final String fileId;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String url;
  final String? thumbnailUrl;
  final String? stickerId;
  final String? sha256;

  bool get isSticker =>
      (stickerId != null && stickerId!.isNotEmpty) ||
      isStickerAttachmentUrl(url);

  bool get isGif => mimeType.toLowerCase() == 'image/gif';
}

bool isStickerAttachmentUrl(String? url) {
  if (url == null || url.trim().isEmpty) return false;
  final parsed = Uri.tryParse(url.trim());
  if (parsed == null) return false;
  return _stickerPathPattern.hasMatch(parsed.path);
}

/// 解析聊天附件/表情消息 JSON，与 PC 客户端 `parseChatAttachmentContent` 一致。
ChatAttachmentContent? parseChatAttachmentContent(String? content) {
  if (content == null || content.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(content);
    if (decoded is! Map) return null;
    final json = asJsonMap(decoded);
    final fileId = asId(json['fileId']);
    final url = asString(json['url']);
    if (fileId.isEmpty || url.isEmpty) return null;
    final stickerId = asId(json['stickerId']);
    final sha256 = asString(json['sha256']);
    final thumbnail = asString(json['thumbnailUrl']);
    return ChatAttachmentContent(
      stickerId: stickerId.isEmpty ? null : stickerId,
      sha256: sha256.isEmpty ? null : sha256,
      fileId: fileId,
      fileName: asString(json['fileName'], '附件'),
      mimeType: asString(json['mimeType'], 'application/octet-stream'),
      sizeBytes: asInt(json['sizeBytes']),
      url: url,
      thumbnailUrl: thumbnail.isEmpty ? null : thumbnail,
    );
  } on FormatException {
    return null;
  }
}

/// 构造图片附件消息 JSON，与 PC 客户端 `buildAttachmentContentJson` 一致。
String buildAttachmentContentJson(ChatAttachmentUploadResult upload) {
  return jsonEncode({
    'fileId': upload.fileId,
    'fileName': upload.fileName,
    'mimeType': upload.mimeType,
    'sizeBytes': upload.sizeBytes,
    'url': upload.url,
    'thumbnailUrl': upload.thumbnailUrl,
  });
}

/// 构造公共表情发送载荷：严格只传 `stickerId`，与 PC 客户端一致。
String buildStickerMessageContentJson(String stickerId) {
  return jsonEncode({'stickerId': stickerId});
}

/// 解析相对或协议相对的媒体地址为完整 URL。
String resolveChatMediaUrl(String? source, {String? apiBaseUrl}) {
  final trimmed = (source ?? '').trim();
  if (trimmed.isEmpty) return '';
  if (_httpSchemePattern.hasMatch(trimmed)) return trimmed;
  final baseRaw = (apiBaseUrl ?? AppConfig.current.apiBaseUrl).trim();
  final parsedBase = Uri.tryParse(baseRaw);
  final base = parsedBase != null && parsedBase.hasScheme
      ? parsedBase
      : Uri.base.resolve(baseRaw);
  if (trimmed.startsWith('//')) {
    return '${base.scheme}:$trimmed';
  }
  if (trimmed.startsWith('/')) {
    return base.resolve(trimmed).toString();
  }
  return trimmed;
}

/// 生成普通图片的 OSS 缩略图地址，与 PC 客户端 `imagePreviewUrl` 一致；原图 URL 保留用于查看原图。
String chatImagePreviewUrl(
  String? source, {
  String? apiBaseUrl,
  bool preserveOriginal = false,
}) {
  final resolved = resolveChatMediaUrl(source, apiBaseUrl: apiBaseUrl);
  if (resolved.isEmpty || preserveOriginal) return resolved;
  final uri = Uri.tryParse(resolved);
  if (uri == null) return resolved;
  if (uri.scheme != 'http' && uri.scheme != 'https') return resolved;
  final nextQuery = Map<String, String>.from(uri.queryParameters);
  nextQuery['x-oss-process'] = 'image/resize,m_lfit,w_480,h_360,limit_1';
  return uri.replace(queryParameters: nextQuery).toString();
}

String formatAttachmentSize(int sizeBytes) {
  final size = sizeBytes < 0 ? 0 : sizeBytes;
  if (size >= 1024 * 1024) {
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  final kb = (size / 1024).round();
  return '${kb < 1 ? 1 : kb} KB';
}
