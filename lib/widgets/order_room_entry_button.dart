import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// 扁平化翠绿高交互感「进入订单房」按钮。
///
/// 采用克制不刺眼的扁平实底翠绿 `#15803D`（[OriginColors.success]，纯白文字对比度 ≥ 5.0:1），
/// 搭配轻量紧凑尺寸（列表态 `34px` 高、详情通栏态 `46px` 高）：
/// - 左侧半透明圆形语音徽章 + 品牌青柠 `#C8F53B` 实时提示点；
/// - 右侧纯白高对比圆形箭头引导，悬停展开扁平绿环、箭标前移并触发单次斜向扫光；
/// - 按压执行 `0.95` 等比回缩、底色切换 `#116A33` 与轻触震动反馈；
/// - 所有动画均为有限时长或交互驱动，不阻塞测试帧稳定且兼容减少动画模式。
class OrderRoomEntryButton extends StatefulWidget {
  const OrderRoomEntryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.headset_mic_rounded,
    this.compact = false,
    this.showLiveDot = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  /// `true` 为订单列表卡片右下角紧凑胶囊；`false` 为订单详情底部通栏按钮。
  final bool compact;

  /// 在左侧语音徽章右上角展示品牌青柠色实时提示点。
  final bool showLiveDot;

  @override
  State<OrderRoomEntryButton> createState() => _OrderRoomEntryButtonState();
}

class _OrderRoomEntryButtonState extends State<OrderRoomEntryButton>
    with SingleTickerProviderStateMixin {
  static const _bgResting = OriginColors.success; // #15803D
  static const _bgHover = Color(0xFF168A41);
  static const _bgPressed = Color(0xFF116A33);
  static const _ringHover = Color(0x2B16A34A);
  static const _ringFocus = Color(0x474A7A00);
  static const _liveDotColor = OriginColors.signal; // #C8F53B

  late final AnimationController _sheenController;
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _startedEntranceSheen = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _startedEntranceSheen || !_enabled) return;
      _startedEntranceSheen = true;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _sheenController.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _sheenController.dispose();
    super.dispose();
  }

  void _setPressed(bool next) {
    if (!mounted || !_enabled || _pressed == next) return;
    if (next) {
      HapticFeedback.lightImpact();
    }
    setState(() => _pressed = next);
  }

  void _setHovered(bool next) {
    if (!mounted || !_enabled || _hovered == next) return;
    setState(() => _hovered = next);
    if (next &&
        !_sheenController.isAnimating &&
        !MediaQuery.disableAnimationsOf(context)) {
      _sheenController.forward(from: 0);
    }
  }

  void _setFocused(bool next) {
    if (!mounted || _focused == next) return;
    setState(() => _focused = next);
  }

  Color _backgroundColor() {
    if (!_enabled) return OriginColors.disabledFill;
    if (_pressed) return _bgPressed;
    if (_hovered) return _bgHover;
    return _bgResting;
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final compact = widget.compact;
    final height = compact ? 34.0 : 46.0;
    final radius = BorderRadius.circular(compact ? 999 : 12);
    final enabled = _enabled;
    final bgColor = _backgroundColor();
    final foreground = enabled ? Colors.white : OriginColors.disabledText;

    final circleSize = compact ? 22.0 : 28.0;
    final iconSize = compact ? 12.5 : 15.5;
    final arrowSize = compact ? 13.0 : 16.5;

    final scale = !enabled || disableAnimations
        ? 1.0
        : _pressed
        ? 0.95
        : 1.0;

    final arrowShift = !enabled || disableAnimations
        ? 0.0
        : _pressed
        ? 2.0
        : _hovered
        ? 1.6
        : 0.0;

    final duration = disableAnimations
        ? Duration.zero
        : Duration(milliseconds: _pressed ? 80 : 175);
    final curve = _pressed ? Curves.easeOutCubic : Curves.easeOutBack;

    final ringShadow = enabled && (_focused || (_hovered && !_pressed))
        ? [
            BoxShadow(
              color: _focused ? _ringFocus : _ringHover,
              blurRadius: 0,
              spreadRadius: _focused ? 3.0 : 2.5,
            ),
          ]
        : null;

    final iconBadge = _FlatRoomIconBadge(
      size: circleSize,
      icon: widget.icon,
      iconSize: iconSize,
      foreground: foreground,
      enabled: enabled,
      showLiveDot: widget.showLiveDot && enabled,
      liveDotColor: _liveDotColor,
      cutoutColor: bgColor,
      emphasized: (_hovered || _pressed) && enabled,
      duration: duration,
    );

    final arrowChip = AnimatedBuilder(
      animation: _sheenController,
      builder: (context, child) {
        var entranceNudge = 0.0;
        if (!disableAnimations && enabled && _sheenController.isAnimating) {
          final v = _sheenController.value;
          if (v > 0.22 && v < 0.85) {
            final t = (v - 0.22) / 0.63;
            entranceNudge = math.sin(t * math.pi) * 1.6;
          }
        }
        return AnimatedContainer(
          duration: duration,
          curve: curve,
          width: circleSize,
          height: circleSize,
          decoration: BoxDecoration(
            color: enabled ? Colors.white : Colors.black.withValues(alpha: 0.05),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Transform.translate(
            offset: Offset(arrowShift + entranceNudge, 0),
            child: child,
          ),
        );
      },
      child: Icon(
        Icons.arrow_forward_rounded,
        size: arrowSize,
        color: enabled ? bgColor : OriginColors.disabledText,
      ),
    );

    final labelWidget = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: foreground,
        fontSize: compact ? 12.5 : 14.5,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: compact ? 0.1 : 0.2,
      ),
    );

    final content = compact
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                iconBadge,
                const SizedBox(width: 6),
                Flexible(child: labelWidget),
                const SizedBox(width: 7),
                arrowChip,
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Row(
              children: [
                iconBadge,
                const SizedBox(width: 9),
                Expanded(child: Center(child: labelWidget)),
                const SizedBox(width: 9),
                arrowChip,
              ],
            ),
          );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: scale,
        duration: duration,
        curve: curve,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          height: height,
          width: compact ? null : double.infinity,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: radius,
            boxShadow: ringShadow,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (enabled && !disableAnimations)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _sheenController,
                        builder: (context, _) {
                          final v = _sheenController.value;
                          if (!_sheenController.isAnimating ||
                              v <= 0.08 ||
                              v >= 0.90) {
                            return const SizedBox.shrink();
                          }
                          final progress = (v - 0.08) / 0.82;
                          final center = -1.5 + progress * 3.0;
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment(center - 0.42, -0.7),
                                end: Alignment(center + 0.42, 0.7),
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withValues(alpha: 0.22),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onPressed,
                    onHover: _setHovered,
                    onFocusChange: _setFocused,
                    borderRadius: radius,
                    mouseCursor: enabled
                        ? SystemMouseCursors.click
                        : SystemMouseCursors.basic,
                    splashColor: Colors.white.withValues(alpha: 0.20),
                    highlightColor: Colors.transparent,
                    child: SizedBox(
                      height: height,
                      width: compact ? null : double.infinity,
                      child: Center(
                        widthFactor: compact ? 1.0 : null,
                        child: content,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FlatRoomIconBadge extends StatelessWidget {
  const _FlatRoomIconBadge({
    required this.size,
    required this.icon,
    required this.iconSize,
    required this.foreground,
    required this.enabled,
    required this.showLiveDot,
    required this.liveDotColor,
    required this.cutoutColor,
    required this.emphasized,
    required this.duration,
  });

  final double size;
  final IconData icon;
  final double iconSize;
  final Color foreground;
  final bool enabled;
  final bool showLiveDot;
  final Color liveDotColor;
  final Color cutoutColor;
  final bool emphasized;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final dotSize = size * 0.30;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: duration,
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: enabled
                  ? Colors.white.withValues(alpha: emphasized ? 0.26 : 0.18)
                  : Colors.black.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: iconSize, color: foreground),
          ),
          if (showLiveDot)
            Positioned(
              right: -0.5,
              top: -0.5,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: liveDotColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: cutoutColor, width: 1.25),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
