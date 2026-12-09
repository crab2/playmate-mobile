import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 顶部浮动提示的语义类型。
enum OriginMessageTone { info, success, warning, error }

const Key originTopMessageKey = Key('origin-top-message');

const _errorKeywords = <String>[
  '失败',
  '异常',
  '错误',
  '无效',
  '不足',
  '无法',
  '不可用',
  '无权',
  '没有权限',
  '不存在',
  '超时',
  '出错',
  '拒接',
];

const _warningKeywords = <String>[
  '请先',
  '请填写',
  '请具体',
  '请选择',
  '请核对',
  '请重新',
  '请稍后',
  '请稍候',
  '不能',
  '暂不支持',
  '暂未',
  '暂无',
  '尚未',
  '最多',
  '已选满',
  '已变化',
  '已失效',
  '已过期',
  '需连接',
  '不会写入',
  '没有可',
  '未准备好',
  '频繁',
  '受限',
];

const _successKeywords = <String>[
  '成功',
  '已收藏',
  '已提交',
  '已完成',
  '已保存',
  '已复制',
  '已更新',
  '已绑定',
  '已发送',
  '已重置',
  '已送给',
  '已转入',
  '已确认',
  '已核实',
  '已裁切',
  '已清除',
  '已通知',
];

/// 根据提示文案自动推断语义分级，无需逐一改造现有调用点。
OriginMessageTone inferOriginMessageTone(String message) {
  final text = message.trim();
  if (text.isEmpty) return OriginMessageTone.info;
  for (final keyword in _errorKeywords) {
    if (text.contains(keyword)) return OriginMessageTone.error;
  }
  for (final keyword in _warningKeywords) {
    if (text.contains(keyword)) return OriginMessageTone.warning;
  }
  for (final keyword in _successKeywords) {
    if (text.contains(keyword)) return OriginMessageTone.success;
  }
  return OriginMessageTone.info;
}

Duration _resolveMessageDuration(String message, OriginMessageTone tone) {
  if (tone == OriginMessageTone.error || message.length > 22) {
    return const Duration(milliseconds: 3200);
  }
  if (tone == OriginMessageTone.warning || message.length > 12) {
    return const Duration(milliseconds: 2600);
  }
  return const Duration(milliseconds: 2200);
}

class _ActiveOriginMessage {
  _ActiveOriginMessage({required this.id, required this.entry});

  final int id;
  final OverlayEntry entry;
  VoidCallback? cancelTimer;
  VoidCallback? dismissAnimated;

  void removeImmediately() {
    cancelTimer?.call();
    cancelTimer = null;
    dismissAnimated = null;
    if (entry.mounted) {
      entry.remove();
    }
    entry.dispose();
  }
}

int _originMessageSeq = 0;
_ActiveOriginMessage? _activeOriginMessage;

/// 关闭当前正在展示的顶部浮动提示。
void hideOriginMessage({bool animated = false}) {
  final active = _activeOriginMessage;
  if (active == null) return;
  if (animated && active.dismissAnimated != null) {
    active.dismissAnimated!.call();
    return;
  }
  _activeOriginMessage = null;
  active.removeImmediately();
}

/// 在屏幕顶部安全区下方展示浮动提示条，避免遮挡底部输入框与操作栏。
void showOriginMessage(
  BuildContext context,
  String message, {
  OriginMessageTone? tone,
  Duration? duration,
  IconData? icon,
}) {
  final trimmed = message.trim();
  if (trimmed.isEmpty) return;

  final resolvedTone = tone ?? inferOriginMessageTone(trimmed);
  final resolvedDuration =
      duration ?? _resolveMessageDuration(trimmed, resolvedTone);
  final overlay =
      Overlay.maybeOf(context, rootOverlay: true) ?? Overlay.maybeOf(context);

  if (overlay == null) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(trimmed), duration: resolvedDuration),
      );
    return;
  }

  final capturedTheme = Theme.of(context);
  hideOriginMessage();

  final id = ++_originMessageSeq;
  late final _ActiveOriginMessage handle;

  final entry = OverlayEntry(
    builder: (overlayContext) {
      return Theme(
        data: capturedTheme,
        child: _OriginTopMessageOverlay(
          key: ValueKey<int>(id),
          message: trimmed,
          tone: resolvedTone,
          icon: icon,
          duration: resolvedDuration,
          onBindControls: (cancelTimer, dismissAnimated) {
            handle.cancelTimer = cancelTimer;
            handle.dismissAnimated = dismissAnimated;
          },
          onDismissed: () {
            if (_activeOriginMessage?.id == id) {
              _activeOriginMessage = null;
              handle.removeImmediately();
            }
          },
          onDisposed: () {
            if (_activeOriginMessage?.id == id) {
              _activeOriginMessage = null;
            }
          },
        ),
      );
    },
  );

  handle = _ActiveOriginMessage(id: id, entry: entry);
  _activeOriginMessage = handle;
  overlay.insert(entry);
}

class _OriginTopMessageOverlay extends StatefulWidget {
  const _OriginTopMessageOverlay({
    super.key,
    required this.message,
    required this.tone,
    required this.duration,
    required this.onBindControls,
    required this.onDismissed,
    required this.onDisposed,
    this.icon,
  });

  final String message;
  final OriginMessageTone tone;
  final Duration duration;
  final IconData? icon;
  final void Function(VoidCallback cancelTimer, VoidCallback dismissAnimated)
  onBindControls;
  final VoidCallback onDismissed;
  final VoidCallback onDisposed;

  @override
  State<_OriginTopMessageOverlay> createState() =>
      _OriginTopMessageOverlayState();
}

class _OriginTopMessageOverlayState extends State<_OriginTopMessageOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  Timer? _autoDismissTimer;
  double _dragOffsetY = 0;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    widget.onBindControls(_cancelTimer, _dismiss);
    _autoDismissTimer = Timer(widget.duration, _dismiss);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_dismissing && _controller.status == AnimationStatus.dismissed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _cancelTimer();
    _curved.dispose();
    _controller.dispose();
    widget.onDisposed();
    super.dispose();
  }

  void _cancelTimer() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _cancelTimer();
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _controller.reverse();
      } catch (_) {
        // 路由或宿主提前销毁时直接清理即可。
      }
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_dismissing) return;
    final next = (_dragOffsetY + details.delta.dy).clamp(-56.0, 12.0);
    if (next != _dragOffsetY) {
      setState(() => _dragOffsetY = next);
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_dismissing) return;
    final velocityY = details.primaryVelocity ?? 0;
    if (_dragOffsetY <= -18 || velocityY < -180) {
      _dismiss();
      return;
    }
    if (_dragOffsetY != 0) {
      setState(() => _dragOffsetY = 0);
    }
  }

  void _handleDragCancel() {
    if (!_dismissing && _dragOffsetY != 0) {
      setState(() => _dragOffsetY = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxPillWidth = (screenWidth - 32).clamp(0.0, 420.0);

    return Positioned(
      top: topInset + 10,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedBuilder(
          animation: _curved,
          builder: (context, child) {
            final t = _curved.value;
            final slideY = (1.0 - t) * -22.0 + _dragOffsetY;
            final scale = 0.94 + 0.06 * t;
            return Transform.translate(
              offset: Offset(0, slideY),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topCenter,
                child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
              ),
            );
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxPillWidth),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismiss,
              onVerticalDragUpdate: _handleDragUpdate,
              onVerticalDragEnd: _handleDragEnd,
              onVerticalDragCancel: _handleDragCancel,
              child: Semantics(
                liveRegion: true,
                container: true,
                label: widget.message,
                child: _OriginTopMessagePill(
                  message: widget.message,
                  tone: widget.tone,
                  icon: widget.icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OriginTopMessagePill extends StatelessWidget {
  const _OriginTopMessagePill({
    required this.message,
    required this.tone,
    this.icon,
  });

  final String message;
  final OriginMessageTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (accent, defaultIcon) = switch (tone) {
      OriginMessageTone.success => (OriginColors.success, Icons.done_rounded),
      OriginMessageTone.warning => (
        OriginColors.warning,
        Icons.priority_high_rounded,
      ),
      OriginMessageTone.error => (OriginColors.danger, Icons.close_rounded),
      OriginMessageTone.info => (OriginColors.info, Icons.info_outline_rounded),
    };
    final resolvedIcon = icon ?? defaultIcon;
    const radius = BorderRadius.all(Radius.circular(22));

    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        key: originTopMessageKey,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.48),
              blurRadius: 24,
              spreadRadius: -3,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: accent.withValues(alpha: 0.16),
              blurRadius: 18,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.14),
                      const Color(0xF0151E2A),
                    ),
                    const Color(0xF20D141D),
                  ],
                ),
                border: Border.all(
                  color: accent.withValues(alpha: 0.42),
                  width: 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 15, 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.18),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.38),
                          width: 1,
                        ),
                      ),
                      child: Icon(resolvedIcon, size: 14.5, color: accent),
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
