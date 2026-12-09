import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_presets.dart';
import '../../features/chat/meme_sticker_repository.dart';
import '../twitch_discovery_ui.dart';
import 'chat_emoji_sticker_panel.dart';
import 'chat_quick_sticker_strip.dart';

/// 在输入框当前光标/选区处插入 Unicode 表情或常用语，不超过长度上限。
void insertChatTextAtCursor(
  TextEditingController controller,
  String snippet, {
  int maxLength = chatMessageMaxLength,
}) {
  final current = controller.text;
  final selection = controller.selection;
  final start = selection.isValid ? selection.start.clamp(0, current.length) : current.length;
  final end = selection.isValid ? selection.end.clamp(start, current.length) : current.length;
  final available = maxLength - (current.length - (end - start));
  if (available <= 0) return;
  final inserted = snippet.length <= available
      ? snippet
      : snippet.substring(0, available);
  final nextText = current.replaceRange(start, end, inserted);
  final cursor = start + inserted.length;
  controller.value = TextEditingValue(
    text: nextText,
    selection: TextSelection.collapsed(offset: cursor),
  );
}

/// 通用聊天输入器，工具栏顺序对齐 PC 客户端：表情 → 图片 → 送礼物（可选）→ 发送。
class ChatComposerBar extends StatefulWidget {
  const ChatComposerBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onSend,
    required this.shortcuts,
    required this.userId,
    this.stickerRepository,
    this.onSelectSticker,
    this.onPickImages,
    this.onGift,
    this.giftChecking = false,
    this.giftDisabledReason,
    this.sending = false,
    this.disabled = false,
    this.accent = TwitchDiscoveryColors.companionViolet,
    this.onTextChanged,
    this.fieldKey,
    this.sendButtonKey,
    this.trailingActions = const [],
    this.compactSendIcon = false,
    this.backgroundColor,
  });

  final TextEditingController controller;
  final String hintText;
  final VoidCallback onSend;
  final List<String> shortcuts;
  final String userId;
  final MemeStickerRepository? stickerRepository;
  final Future<void> Function(MemeSticker sticker)? onSelectSticker;
  final VoidCallback? onPickImages;
  final VoidCallback? onGift;
  final bool giftChecking;
  final String? giftDisabledReason;
  final bool sending;
  final bool disabled;
  final Color accent;
  final ValueChanged<String>? onTextChanged;
  final Key? fieldKey;
  final Key? sendButtonKey;
  final List<Widget> trailingActions;
  final bool compactSendIcon;
  final Color? backgroundColor;

  @override
  State<ChatComposerBar> createState() => _ChatComposerBarState();
}

class _ChatComposerBarState extends State<ChatComposerBar> {
  final FocusNode _focusNode = FocusNode();
  bool _pickerOpen = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _query = widget.controller.text;
    widget.controller.addListener(_syncQuery);
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant ChatComposerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncQuery);
      widget.controller.addListener(_syncQuery);
      _query = widget.controller.text;
    }
    if (widget.disabled && _pickerOpen) {
      _pickerOpen = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncQuery);
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _syncQuery() {
    if (!mounted) return;
    if (_query != widget.controller.text) {
      setState(() => _query = widget.controller.text);
    }
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus && _pickerOpen && mounted) {
      setState(() => _pickerOpen = false);
    }
  }

  void _togglePicker() {
    if (widget.disabled) return;
    if (_pickerOpen) {
      setState(() => _pickerOpen = false);
    } else {
      _focusNode.unfocus();
      setState(() => _pickerOpen = true);
    }
  }

  void _insert(String snippet) {
    insertChatTextAtCursor(widget.controller, snippet);
    widget.onTextChanged?.call(widget.controller.text);
  }

  Future<void> _selectSticker(MemeSticker sticker) async {
    if (widget.onSelectSticker == null) return;
    await widget.onSelectSticker!(sticker);
    if (mounted && _pickerOpen) {
      setState(() => _pickerOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveDisabled = widget.disabled || widget.sending;
    final giftDisabled =
        widget.disabled ||
        widget.giftChecking ||
        (widget.giftDisabledReason != null &&
            widget.giftDisabledReason!.isNotEmpty);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChatQuickStickerStrip(
          query: _query,
          repository: widget.stickerRepository,
          onSelectSticker: widget.onSelectSticker == null
              ? null
              : _selectSticker,
          disabled: widget.disabled,
          pickerOpen: _pickerOpen,
        ),
        TwitchBottomActionBar(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: widget.fieldKey,
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: !effectiveDisabled,
                minLines: 1,
                maxLines: 3,
                maxLength: chatMessageMaxLength,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) {
                  if (!effectiveDisabled) widget.onSend();
                },
                onChanged: widget.onTextChanged,
                style: const TextStyle(color: OriginColors.text, fontSize: 14),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: widget.hintText,
                  isDense: true,
                  filled: true,
                  fillColor:
                      widget.backgroundColor ?? TwitchDiscoveryColors.pillBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: TwitchDiscoveryColors.pillBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: TwitchDiscoveryColors.pillBorder,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: widget.accent, width: 1.35),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _ComposerToolButton(
                    key: const Key('chat-emoji-button'),
                    icon: _pickerOpen
                        ? Icons.keyboard_rounded
                        : Icons.sentiment_satisfied_alt_rounded,
                    tooltip: _pickerOpen ? '收起表情' : '选择表情或常用语',
                    active: _pickerOpen,
                    accent: widget.accent,
                    onPressed: widget.disabled ? null : _togglePicker,
                  ),
                  if (widget.onPickImages != null) ...[
                    const SizedBox(width: 6),
                    _ComposerToolButton(
                      key: const Key('chat-image-button'),
                      icon: Icons.image_outlined,
                      tooltip: '发送图片',
                      accent: widget.accent,
                      onPressed: widget.disabled
                          ? null
                          : () {
                              if (_pickerOpen) {
                                setState(() => _pickerOpen = false);
                              }
                              widget.onPickImages!();
                            },
                    ),
                  ],
                  if (widget.onGift != null) ...[
                    const SizedBox(width: 6),
                    _ComposerToolButton(
                      key: const Key('chat-gift-button'),
                      icon: Icons.card_giftcard_rounded,
                      tooltip: widget.giftChecking
                          ? '正在查看可收礼成员…'
                          : (widget.giftDisabledReason ?? '赠送礼物'),
                      accent: OriginColors.hot,
                      loading: widget.giftChecking,
                      onPressed: giftDisabled
                          ? null
                          : () {
                              if (_pickerOpen) {
                                setState(() => _pickerOpen = false);
                              }
                              widget.onGift!();
                            },
                    ),
                  ],
                  const Spacer(),
                  for (final action in widget.trailingActions) ...[
                    action,
                    const SizedBox(width: 6),
                  ],
                  if (widget.compactSendIcon)
                    SizedBox(
                      width: 40,
                      height: 36,
                      child: IconButton(
                        key: widget.sendButtonKey,
                        tooltip: '发送',
                        onPressed: effectiveDisabled ? null : widget.onSend,
                        icon: const Icon(Icons.send_rounded, size: 18),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: OriginColors.signal,
                          foregroundColor: OriginColors.bgDeep,
                          disabledBackgroundColor: TwitchDiscoveryColors.pillBg,
                          disabledForegroundColor: OriginColors.muted,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 36,
                      child: FilledButton(
                        key: widget.sendButtonKey,
                        onPressed: effectiveDisabled ? null : widget.onSend,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(62, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          backgroundColor: OriginColors.signal,
                          foregroundColor: OriginColors.bgDeep,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          '发送',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_pickerOpen && !widget.disabled)
          ChatEmojiStickerPanel(
            userId: widget.userId,
            shortcuts: widget.shortcuts,
            repository: widget.stickerRepository,
            onInsertText: _insert,
            onSelectSticker: widget.onSelectSticker == null
                ? null
                : _selectSticker,
            disabled: widget.disabled,
          ),
      ],
    );
  }
}

class _ComposerToolButton extends StatelessWidget {
  const _ComposerToolButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.accent,
    required this.onPressed,
    this.active = false,
    this.loading = false,
  });

  final IconData icon;
  final String tooltip;
  final Color accent;
  final VoidCallback? onPressed;
  final bool active;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? accent.withValues(alpha: .2)
            : TwitchDiscoveryColors.pillBg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Container(
            width: 38,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active
                    ? accent.withValues(alpha: .65)
                    : TwitchDiscoveryColors.pillBorder,
              ),
            ),
            child: Center(
              child: loading
                  ? const SizedBox.square(
                      dimension: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      icon,
                      size: 19,
                      color: !enabled
                          ? OriginColors.muted
                          : active
                          ? accent
                          : OriginColors.text,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
