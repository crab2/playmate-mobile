import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:image_picker/image_picker.dart';

import 'chat_attachment_models.dart';
import 'chat_presets.dart';

/// 聊天图片选择器抽象，便于生产端接入系统相册/相机并在测试中注入替身。
abstract class ChatImagePicker {
  bool get supportsCamera;

  Future<List<ChatPickedImage>> pickFromGallery({
    int maxCount = chatMaxBatchImages,
  });

  Future<ChatPickedImage?> pickFromCamera();
}

class DeviceChatImagePicker implements ChatImagePicker {
  DeviceChatImagePicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  bool get supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<List<ChatPickedImage>> pickFromGallery({
    int maxCount = chatMaxBatchImages,
  }) async {
    final limit = maxCount.clamp(1, chatMaxBatchImages);
    final files = limit > 1
        ? await _picker.pickMultiImage(limit: limit)
        : [?await _picker.pickImage(source: ImageSource.gallery)];
    final result = <ChatPickedImage>[];
    for (final file in files.take(limit)) {
      final bytes = await file.readAsBytes();
      final name = file.name.trim().isNotEmpty ? file.name.trim() : 'image.png';
      final mime = inferChatImageMimeType(
        name,
        bytes,
        declaredMimeType: file.mimeType,
      );
      result.add(
        ChatPickedImage(
          fileName: name,
          mimeType: mime.isEmpty ? (file.mimeType ?? '') : mime,
          bytes: bytes,
        ),
      );
    }
    return result;
  }

  @override
  Future<ChatPickedImage?> pickFromCamera() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final name = file.name.trim().isNotEmpty ? file.name.trim() : 'camera.jpg';
    final mime = inferChatImageMimeType(
      name,
      bytes,
      declaredMimeType: file.mimeType,
    );
    return ChatPickedImage(
      fileName: name,
      mimeType: mime.isEmpty ? (file.mimeType ?? 'image/jpeg') : mime,
      bytes: bytes,
    );
  }
}
