import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import 'chat_attachment_models.dart';
import 'chat_presets.dart';

class ChatAttachmentRepository {
  ChatAttachmentRepository(this._api);

  final ApiClient _api;

  Future<ChatAttachmentUploadResult> uploadImage(
    ChatPickedImage image, {
    void Function(int percent)? onProgress,
    UploadCancelToken? cancelToken,
  }) async {
    final invalid = validateChatImage(
      bytes: image.bytes,
      fileName: image.fileName,
      mimeType: image.mimeType,
    );
    if (invalid != null) {
      throw ApiError(invalid, kind: ApiErrorKind.business);
    }
    final resolvedMime = inferChatImageMimeType(
      image.fileName,
      image.bytes,
      declaredMimeType: image.mimeType,
    );
    final fileName = image.fileName.trim().isEmpty
        ? 'image.png'
        : image.fileName.trim();
    final dto = asJsonMap(
      await _api.upload<dynamic>(
        '/client/infra/file/upload',
        MultipartFileUpload(
          fieldName: 'file',
          fileName: fileName,
          mimeType: resolvedMime.isEmpty ? 'image/png' : resolvedMime,
          bytes: image.bytes,
          fields: {
            'subBucket': chatAttachmentSubBucket,
            'fileName': fileName,
          },
          onProgress: onProgress,
          cancelToken: cancelToken,
        ),
      ),
    );
    final fileId = asId(dto['fileId']);
    if (fileId.isEmpty) {
      throw const ApiError(
        '暂未取得附件上传结果，请重新上传',
        kind: ApiErrorKind.protocol,
      );
    }
    return ChatAttachmentUploadResult(
      fileId: fileId,
      fileName: asString(dto['fileName'], fileName),
      sizeBytes: asInt(dto['sizeBytes'], image.bytes.length),
      mimeType: asString(
        dto['mimeType'],
        resolvedMime.isEmpty ? 'application/octet-stream' : resolvedMime,
      ),
      url: asString(dto['previewUrl']),
    );
  }
}
