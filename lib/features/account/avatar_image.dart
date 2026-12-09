import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../chat/chat_presets.dart';

/// 与 PC 客户端 `avatarImage.ts` 完全对齐的头像裁切与校验参数。
const double avatarCropViewportSize = 360.0;
const int avatarOutputSize = 512;
const int avatarMinEffectiveSourceEdge = 256;
const int avatarMaxSourceBytes = 10 * 1024 * 1024;
const int avatarMaxSourcePixels = 40000000;
const int avatarMaxSourceEdge = 12000;
const double avatarMaxZoom = 3.0;
const Set<String> avatarAllowedMimeTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
};
const List<double> avatarPreviewSizes = [84, 52, 32];

class AvatarImageValidationException implements Exception {
  const AvatarImageValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AvatarImageSource {
  const AvatarImageSource({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final int width;
  final int height;
}

class AvatarCropTransform {
  const AvatarCropTransform({
    this.zoom = 1.0,
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.rotation = 0,
  });

  final double zoom;
  final double offsetX;
  final double offsetY;
  final int rotation;

  AvatarCropTransform copyWith({
    double? zoom,
    double? offsetX,
    double? offsetY,
    int? rotation,
  }) => AvatarCropTransform(
    zoom: zoom ?? this.zoom,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
    rotation: rotation ?? this.rotation,
  );
}

class AvatarCropLayout {
  const AvatarCropLayout({
    required this.rotatedWidth,
    required this.rotatedHeight,
    required this.baseScale,
    required this.displayWidth,
    required this.displayHeight,
    required this.maxOffsetX,
    required this.maxOffsetY,
  });

  final int rotatedWidth;
  final int rotatedHeight;
  final double baseScale;
  final double displayWidth;
  final double displayHeight;
  final double maxOffsetX;
  final double maxOffsetY;
}

class PendingAvatarUpload {
  const PendingAvatarUpload({
    required this.bytes,
    required this.fileName,
    this.mimeType = 'image/png',
    this.source,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final AvatarImageSource? source;
}

double _clampDouble(double value, double min, double max) {
  if (!value.isFinite) return min;
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

/// 将任意角度归一化为 `0 / 90 / 180 / 270`。
int normalizeAvatarRotation(num rotation) {
  final rounded = (rotation / 90).round() * 90;
  return ((rounded % 360) + 360) % 360;
}

({int width, int height}) resolveAvatarRotatedDimensions(
  int width,
  int height,
  int rotation,
) {
  final normalized = normalizeAvatarRotation(rotation);
  return normalized == 90 || normalized == 270
      ? (width: height, height: width)
      : (width: width, height: height);
}

double resolveAvatarMaxZoom(int width, int height) {
  return _clampDouble(
    math.min(width, height) / avatarMinEffectiveSourceEdge,
    1.0,
    avatarMaxZoom,
  );
}

double resolveAvatarCropPointerDelta(
  double displayDelta, [
  double displaySize = avatarCropViewportSize,
]) {
  return displayDelta * avatarCropViewportSize / math.max(1.0, displaySize);
}

AvatarCropLayout resolveAvatarCropLayout({
  required int sourceWidth,
  required int sourceHeight,
  double viewportSize = avatarCropViewportSize,
  required double zoom,
  required int rotation,
}) {
  final safeViewport = math.max(1.0, viewportSize);
  final safeWidth = math.max(1, sourceWidth);
  final safeHeight = math.max(1, sourceHeight);
  final rotated = resolveAvatarRotatedDimensions(
    safeWidth,
    safeHeight,
    rotation,
  );
  final baseScale = math.max(
    safeViewport / rotated.width,
    safeViewport / rotated.height,
  );
  final safeZoom = math.max(1.0, zoom);
  final displayWidth = rotated.width * baseScale * safeZoom;
  final displayHeight = rotated.height * baseScale * safeZoom;
  return AvatarCropLayout(
    rotatedWidth: rotated.width,
    rotatedHeight: rotated.height,
    baseScale: baseScale,
    displayWidth: displayWidth,
    displayHeight: displayHeight,
    maxOffsetX: math.max(0.0, (displayWidth - safeViewport) / 2),
    maxOffsetY: math.max(0.0, (displayHeight - safeViewport) / 2),
  );
}

ui.Offset clampAvatarCropOffset(ui.Offset offset, AvatarCropLayout layout) {
  return ui.Offset(
    layout.maxOffsetX > 0
        ? _clampDouble(offset.dx, -layout.maxOffsetX, layout.maxOffsetX)
        : 0.0,
    layout.maxOffsetY > 0
        ? _clampDouble(offset.dy, -layout.maxOffsetY, layout.maxOffsetY)
        : 0.0,
  );
}

/// 校验头像图片的格式、体积和分辨率，与 PC `inspectAvatarImage` 口径一致。
Future<AvatarImageSource> inspectAvatarImage({
  required Uint8List bytes,
  required String fileName,
  String? declaredMimeType,
}) async {
  final resolvedMime = inferChatImageMimeType(
    fileName,
    bytes,
    declaredMimeType: declaredMimeType,
  ).toLowerCase();
  if (!avatarAllowedMimeTypes.contains(resolvedMime)) {
    throw const AvatarImageValidationException(
      '仅支持 JPG、PNG 或 WebP 格式的头像图片',
    );
  }
  if (bytes.isEmpty || bytes.length > avatarMaxSourceBytes) {
    throw const AvatarImageValidationException('请选择不超过 10MB 的头像图片');
  }

  ui.Codec? codec;
  ui.Image? image;
  try {
    codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    image = frame.image;
    final width = image.width;
    final height = image.height;
    if (math.min(width, height) < avatarMinEffectiveSourceEdge) {
      throw const AvatarImageValidationException(
        '图片短边至少需要 $avatarMinEffectiveSourceEdge'
        'px',
      );
    }
    if (math.max(width, height) > avatarMaxSourceEdge ||
        width * height > avatarMaxSourcePixels) {
      throw const AvatarImageValidationException(
        '图片分辨率过高，请选择最长边不超过 12000px 且总像素不超过 4000 万的图片',
      );
    }
    return AvatarImageSource(
      bytes: bytes,
      fileName: fileName.trim().isEmpty ? 'avatar.png' : fileName.trim(),
      mimeType: resolvedMime,
      width: width,
      height: height,
    );
  } on AvatarImageValidationException {
    rethrow;
  } catch (_) {
    throw const AvatarImageValidationException('图片无法读取，请重新选择有效的头像图片');
  } finally {
    image?.dispose();
    codec?.dispose();
  }
}

/// 按当前裁切参数输出 512×512 PNG 头像字节，与 PC `createNormalizedAvatarFile` 一致。
Future<PendingAvatarUpload> createNormalizedAvatarUpload(
  AvatarImageSource source,
  AvatarCropTransform transform, {
  int? timestampMs,
}) async {
  final rotation = normalizeAvatarRotation(transform.rotation);
  final maxZoom = resolveAvatarMaxZoom(source.width, source.height);
  final zoom = _clampDouble(transform.zoom, 1.0, maxZoom);
  final layout = resolveAvatarCropLayout(
    sourceWidth: source.width,
    sourceHeight: source.height,
    zoom: zoom,
    rotation: rotation,
  );
  final offset = clampAvatarCropOffset(
    ui.Offset(transform.offsetX, transform.offsetY),
    layout,
  );

  ui.Codec? codec;
  ui.Image? decoded;
  ui.Image? rendered;
  try {
    codec = await ui.instantiateImageCodec(source.bytes);
    final frame = await codec.getNextFrame();
    decoded = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(
        0,
        0,
        avatarOutputSize.toDouble(),
        avatarOutputSize.toDouble(),
      ),
    );
    const outputScale = avatarOutputSize / avatarCropViewportSize;
    canvas.scale(outputScale, outputScale);
    canvas.translate(
      avatarCropViewportSize / 2 + offset.dx,
      avatarCropViewportSize / 2 + offset.dy,
    );
    canvas.rotate(rotation * math.pi / 180);
    canvas.scale(layout.baseScale * zoom, layout.baseScale * zoom);
    canvas.drawImage(
      decoded,
      ui.Offset(-decoded.width / 2, -decoded.height / 2),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );

    final picture = recorder.endRecording();
    try {
      rendered = await picture.toImage(avatarOutputSize, avatarOutputSize);
    } finally {
      picture.dispose();
    }
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw const AvatarImageValidationException('头像图片生成失败，请重新选择图片');
    }
    final ts = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    return PendingAvatarUpload(
      bytes: byteData.buffer.asUint8List(),
      fileName: 'avatar-$ts.png',
      mimeType: 'image/png',
      source: source,
    );
  } on AvatarImageValidationException {
    rethrow;
  } catch (_) {
    throw const AvatarImageValidationException('头像处理失败，请重新选择图片');
  } finally {
    rendered?.dispose();
    decoded?.dispose();
    codec?.dispose();
  }
}
