import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_attachment_models.dart';
import '../../features/chat/chat_gift_policy.dart';
import '../../features/orders/room_models.dart';
import '../gift_sku_grid.dart';
import '../twitch_discovery_ui.dart';

/// 通用聊天消息内容渲染器：支持文字、表情包/图片（含上传进度、取消、重试、收藏与原图预览）、
/// 礼物卡片（`messageType == 9`，与 PC `RoomGiftMessage` 一致）以及文件/视频占位卡。
class ChatMessageContent extends StatelessWidget {
  const ChatMessageContent({
    super.key,
    required this.message,
    this.apiBaseUrl,
    this.accent = TwitchDiscoveryColors.companionViolet,
    this.favoritedStickerIds = const {},
    this.favoriteBusyMessageId,
    this.onFavoriteSticker,
    this.onCancelUpload,
    this.onRetryMessage,
  });

  final RoomChatMessage message;
  final String? apiBaseUrl;
  final Color accent;
  final Set<String> favoritedStickerIds;
  final String? favoriteBusyMessageId;
  final Future<void> Function(RoomChatMessage message, String stickerId)?
  onFavoriteSticker;
  final ValueChanged<RoomChatMessage>? onCancelUpload;
  final ValueChanged<RoomChatMessage>? onRetryMessage;

  @override
  Widget build(BuildContext context) {
    if (message.messageType == 4) {
      return _ChatImageBubble(
        message: message,
        apiBaseUrl: apiBaseUrl,
        favoritedStickerIds: favoritedStickerIds,
        favoriteBusy: favoriteBusyMessageId == message.id,
        onFavoriteSticker: onFavoriteSticker,
        onCancelUpload: onCancelUpload,
        onRetryMessage: onRetryMessage,
      );
    }
    if (message.messageType == 9) {
      return RoomGiftMessageCard(
        content: message.content,
        apiBaseUrl: apiBaseUrl,
      );
    }
    if (message.messageType == 5) {
      final attachment = message.attachmentContent;
      return _ChatFileCard(
        icon: Icons.insert_drive_file_outlined,
        title: attachment?.fileName ?? '文件',
        subtitle: attachment != null
            ? formatAttachmentSize(attachment.sizeBytes)
            : '附件',
      );
    }
    if (message.messageType == 6) {
      final attachment = message.attachmentContent;
      return _ChatFileCard(
        icon: Icons.play_circle_outline_rounded,
        title: attachment?.fileName ?? '视频',
        subtitle: attachment != null
            ? formatAttachmentSize(attachment.sizeBytes)
            : '视频消息',
      );
    }
    return Text(
      message.displayContent,
      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45),
    );
  }
}

/// 聊天图片/表情气泡：表情最大 160×160、普通图片最大 240×320，原比例缩放不裁切，点击查看原图。
class _ChatImageBubble extends StatelessWidget {
  const _ChatImageBubble({
    required this.message,
    required this.apiBaseUrl,
    required this.favoritedStickerIds,
    required this.favoriteBusy,
    this.onFavoriteSticker,
    this.onCancelUpload,
    this.onRetryMessage,
  });

  final RoomChatMessage message;
  final String? apiBaseUrl;
  final Set<String> favoritedStickerIds;
  final bool favoriteBusy;
  final Future<void> Function(RoomChatMessage message, String stickerId)?
  onFavoriteSticker;
  final ValueChanged<RoomChatMessage>? onCancelUpload;
  final ValueChanged<RoomChatMessage>? onRetryMessage;

  @override
  Widget build(BuildContext context) {
    final attachment = message.attachmentContent;
    final isSticker = attachment?.isSticker == true;
    final maxW = isSticker ? 160.0 : 240.0;
    final maxH = isSticker ? 160.0 : 320.0;
    final rawUrl = attachment?.url ?? '';
    final originalUrl = resolveChatMediaUrl(rawUrl, apiBaseUrl: apiBaseUrl);
    final previewUrl = chatImagePreviewUrl(
      rawUrl,
      apiBaseUrl: apiBaseUrl,
      preserveOriginal: isSticker || attachment?.isGif == true,
    );
    final localBytes = message.localImageBytes;
    final canOpenLightbox = localBytes != null || originalUrl.isNotEmpty;
    final stickerId = attachment?.stickerId;
    final canFavorite =
        !message.isSending &&
        !message.isFailed &&
        stickerId != null &&
        stickerId.isNotEmpty &&
        originalUrl.isNotEmpty &&
        onFavoriteSticker != null;
    final favorited =
        stickerId != null && favoritedStickerIds.contains(stickerId);

    Widget imageWidget;
    if (previewUrl.isNotEmpty) {
      imageWidget = Image.network(
        previewUrl,
        fit: BoxFit.contain,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          if (localBytes != null) {
            return Image.memory(localBytes, fit: BoxFit.contain);
          }
          return SizedBox(
            width: isSticker ? 110 : 160,
            height: isSticker ? 110 : 120,
            child: const Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => localBytes != null
            ? Image.memory(localBytes, fit: BoxFit.contain)
            : _ImageErrorPlaceholder(label: attachment?.fileName ?? '图片加载失败'),
      );
    } else if (localBytes != null) {
      imageWidget = Image.memory(localBytes, fit: BoxFit.contain);
    } else {
      imageWidget = _ImageErrorPlaceholder(
        label: attachment?.fileName ?? (isSticker ? '表情' : '图片'),
      );
    }

    return Column(
      crossAxisAlignment: message.mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (message.mine && message.isSending) ...[
              _UploadStatusIndicator(progress: message.uploadProgress),
              const SizedBox(width: 8),
            ],
            Stack(
              clipBehavior: Clip.none,
              children: [
                GestureDetector(
                  onTap: canOpenLightbox
                      ? () => showChatImageLightbox(
                          context,
                          imageUrl: originalUrl,
                          localBytes: localBytes,
                          title: attachment?.fileName ?? (isSticker ? '表情' : '图片'),
                        )
                      : null,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxW,
                      maxHeight: maxH,
                      minWidth: 56,
                      minHeight: 56,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(isSticker ? 10 : 12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: isSticker
                              ? Colors.transparent
                              : TwitchDiscoveryColors.pillBg,
                        ),
                        child: imageWidget,
                      ),
                    ),
                  ),
                ),
                if (message.isSending &&
                    message.uploadProgress != null &&
                    onCancelUpload != null)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      color: Colors.black.withValues(alpha: .65),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: Key('cancel-upload-${message.clientMessageId}'),
                        customBorder: const CircleBorder(),
                        onTap: () => onCancelUpload!(message),
                        child: const SizedBox(
                          width: 24,
                          height: 24,
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (canFavorite)
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Tooltip(
                      message: favorited ? '已收藏表情包' : '收藏表情包',
                      child: Material(
                        color: Colors.black.withValues(alpha: .62),
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: Key('favorite-bubble-sticker-${message.id}'),
                          customBorder: const CircleBorder(),
                          onTap: favoriteBusy
                              ? null
                              : () => onFavoriteSticker!(message, stickerId),
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: Center(
                              child: favoriteBusy
                                  ? const SizedBox.square(
                                      dimension: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                      ),
                                    )
                                  : Icon(
                                      favorited
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 14,
                                      color: favorited
                                          ? OriginColors.hot
                                          : Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (message.isFailed) ...[
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 13,
                color: OriginColors.danger,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  message.errorMessage?.isNotEmpty == true
                      ? message.errorMessage!
                      : '发送失败',
                  style: const TextStyle(
                    color: OriginColors.danger,
                    fontSize: 11,
                  ),
                ),
              ),
              if (onRetryMessage != null) ...[
                const SizedBox(width: 6),
                InkWell(
                  key: Key('retry-message-${message.clientMessageId}'),
                  onTap: () => onRetryMessage!(message),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      '重试',
                      style: TextStyle(
                        color: OriginColors.signal,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _UploadStatusIndicator extends StatelessWidget {
  const _UploadStatusIndicator({this.progress});

  final int? progress;

  @override
  Widget build(BuildContext context) {
    final value = progress != null && progress! > 0
        ? (progress!.clamp(1, 99) / 100.0)
        : null;
    return SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(
        value: value,
        strokeWidth: 2,
        color: OriginColors.secondary,
      ),
    );
  }
}

class _ImageErrorPlaceholder extends StatelessWidget {
  const _ImageErrorPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 84,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.pillBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.broken_image_outlined,
            size: 22,
            color: OriginColors.muted,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: OriginColors.secondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ChatFileCard extends StatelessWidget {
  const _ChatFileCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: OriginColors.signal),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: OriginColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 公屏礼物消息卡，与 PC `RoomGiftMessage.tsx` 紧凑布局一致（礼物图 + 名称/数量 + 收礼人，超过 3 人可展开）。
class RoomGiftMessageCard extends StatefulWidget {
  const RoomGiftMessageCard({
    super.key,
    required this.content,
    this.apiBaseUrl,
  });

  final String content;
  final String? apiBaseUrl;

  @override
  State<RoomGiftMessageCard> createState() => _RoomGiftMessageCardState();
}

class _RoomGiftMessageCardState extends State<RoomGiftMessageCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final receipt = parseRoomGiftReceipt(widget.content);
    if (receipt == null) {
      return const Text(
        '[礼物] 赠礼记录暂不可展示',
        style: TextStyle(color: OriginColors.secondary, fontSize: 13),
      );
    }
    final allNames = receipt.recipients.map((item) => item.name).join('、');
    final qtyPrefix = receipt.recipients.length > 1 ? '每人 ' : '';
    final qtyLabel = '$qtyPrefix× ${formatGroupedInt(receipt.quantity)}';

    return Container(
      key: const Key('room-gift-message-card'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            OriginColors.hot.withValues(alpha: .18),
            TwitchDiscoveryColors.violet.withValues(alpha: .16),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: OriginColors.hot.withValues(alpha: .42)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .24),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: receipt.giftIcon.trim().isNotEmpty
                  ? GiftSkuIcon(
                      icon: receipt.giftIcon,
                      apiBaseUrl: widget.apiBaseUrl,
                      size: 34,
                      selected: true,
                    )
                  : const Icon(
                      Icons.card_giftcard_rounded,
                      size: 26,
                      color: OriginColors.hot,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      receipt.giftName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      qtyLabel,
                      style: const TextStyle(
                        color: OriginColors.signal,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                if (receipt.recipients.length > 3)
                  InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '送给 ${receipt.recipients.take(2).map((item) => item.name).join('、')} 等 ${receipt.recipients.length} 人',
                                style: const TextStyle(
                                  color: OriginColors.secondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Icon(
                              _expanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 16,
                              color: OriginColors.secondary,
                            ),
                          ],
                        ),
                        if (_expanded) ...[
                          const SizedBox(height: 3),
                          Text(
                            allNames,
                            style: const TextStyle(
                              color: OriginColors.text,
                              fontSize: 11.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  Text(
                    '送给 $allNames',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 点击图片查看原图弹层（支持双指缩放与拖拽）。
Future<void> showChatImageLightbox(
  BuildContext context, {
  required String imageUrl,
  Uint8List? localBytes,
  String title = '原图',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .9),
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(dialogContext),
            child: ColoredBox(
              color: Colors.transparent,
              child: Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: localBytes != null && imageUrl.isEmpty
                      ? Image.memory(localBytes, fit: BoxFit.contain)
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.prefer,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            if (localBytes != null) {
                              return Image.memory(
                                localBytes,
                                fit: BoxFit.contain,
                              );
                            }
                            return const CircularProgressIndicator();
                          },
                          errorBuilder: (_, _, _) => localBytes != null
                              ? Image.memory(localBytes, fit: BoxFit.contain)
                              : const Text(
                                  '图片加载失败',
                                  style: TextStyle(color: Colors.white70),
                                ),
                        ),
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(dialogContext).top + 12,
            right: 14,
            child: IconButton(
              key: const Key('chat-image-lightbox-close'),
              tooltip: '关闭原图',
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: .6),
              ),
            ),
          ),
          if (title.isNotEmpty)
            Positioned(
              left: 16,
              right: 64,
              top: MediaQuery.paddingOf(dialogContext).top + 20,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
