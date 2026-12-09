import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_presets.dart';
import '../../features/chat/meme_sticker_repository.dart';
import '../twitch_discovery_ui.dart';

/// 输入短词（1-5 字）时在输入栏上方展示最多 8 张快捷表情联想，与 PC `CommunicationQuickStickerSuggestions` 一致。
class ChatQuickStickerStrip extends StatefulWidget {
  const ChatQuickStickerStrip({
    super.key,
    required this.query,
    required this.repository,
    required this.onSelectSticker,
    this.disabled = false,
    this.pickerOpen = false,
  });

  final String query;
  final MemeStickerRepository? repository;
  final Future<void> Function(MemeSticker sticker)? onSelectSticker;
  final bool disabled;
  final bool pickerOpen;

  @override
  State<ChatQuickStickerStrip> createState() => _ChatQuickStickerStripState();
}

class _ChatQuickStickerStripState extends State<ChatQuickStickerStrip> {
  Timer? _debounce;
  int _requestId = 0;
  List<MemeSticker> _items = const [];
  String? _sendingId;

  bool get _canSearch {
    final trimmed = widget.query.trim();
    return widget.repository != null &&
        widget.onSelectSticker != null &&
        !widget.disabled &&
        !widget.pickerOpen &&
        trimmed.isNotEmpty &&
        trimmed.characters.length <= chatQuickStickerMaxQueryLength;
  }

  @override
  void initState() {
    super.initState();
    _scheduleSearch();
  }

  @override
  void didUpdateWidget(covariant ChatQuickStickerStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query ||
        oldWidget.disabled != widget.disabled ||
        oldWidget.pickerOpen != widget.pickerOpen ||
        oldWidget.repository != widget.repository) {
      _scheduleSearch();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _scheduleSearch() {
    _debounce?.cancel();
    final requestId = ++_requestId;
    if (!_canSearch) {
      if (_items.isNotEmpty) setState(() => _items = const []);
      return;
    }
    final keyword = widget.query.trim();
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final page = await widget.repository!.getPage(keyword: keyword);
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _items = page.list.take(chatQuickStickerLimit).toList();
        });
      } catch (_) {
        // 快捷联想失败不打断文字聊天。
        if (mounted && requestId == _requestId && _items.isNotEmpty) {
          setState(() => _items = const []);
        }
      }
    });
  }

  Future<void> _select(MemeSticker sticker) async {
    if (_sendingId != null || widget.disabled || widget.onSelectSticker == null) {
      return;
    }
    setState(() => _sendingId = sticker.id);
    try {
      await widget.onSelectSticker!(sticker);
    } catch (_) {
      // 错误提示由调用方统一呈现。
    } finally {
      if (mounted) setState(() => _sendingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const Key('chat-quick-sticker-strip'),
      height: 68,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      decoration: const BoxDecoration(
        color: TwitchDiscoveryColors.deckSurface,
        border: Border(
          top: BorderSide(color: TwitchDiscoveryColors.pillBorder),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final sticker = _items[index];
          final mediaUrl = trustedMemeStickerMediaUrl(sticker);
          final busy = _sendingId == sticker.id;
          return Tooltip(
            message: '发送${sticker.title}',
            child: Material(
              color: TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                key: Key('quick-sticker-${sticker.id}'),
                borderRadius: BorderRadius.circular(10),
                onTap: _sendingId != null || widget.disabled
                    ? null
                    : () => _select(sticker),
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: busy
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : mediaUrl != null
                      ? Image.network(
                          mediaUrl,
                          fit: BoxFit.contain,
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.prefer,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              sticker.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            sticker.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
