import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// 无侵入式点击弹性缩放反馈包装器：
/// 使用被动 [Listener] 监听按压起落，不争夺 [InkWell] / [PageView] / [Scrollable] 手势竞技场。
class TactilePressScale extends StatefulWidget {
  const TactilePressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.955,
    this.enabled = true,
    this.hapticOnPress = false,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;
  final bool hapticOnPress;

  @override
  State<TactilePressScale> createState() => _TactilePressScaleState();
}

class _TactilePressScaleState extends State<TactilePressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!mounted || !widget.enabled || _pressed == next) return;
    if (next && widget.hapticOnPress) {
      HapticFeedback.selectionClick();
    }
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: !disableAnimations && _pressed ? widget.pressedScale : 1.0,
        duration: disableAnimations
            ? Duration.zero
            : Duration(milliseconds: _pressed ? 95 : 190),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// 列表项与筛选结果切换时的轻盈错落显隐容器（有限时长，不阻塞测试帧稳定）。
class StaggeredRevealItem extends StatefulWidget {
  const StaggeredRevealItem({
    super.key,
    required this.index,
    required this.epoch,
    required this.child,
  });

  final int index;
  final int epoch;
  final Widget child;

  @override
  State<StaggeredRevealItem> createState() => _StaggeredRevealItemState();
}

class _StaggeredRevealItemState extends State<StaggeredRevealItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 220 + (widget.index.clamp(0, 5) * 38)),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant StaggeredRevealItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final start = (widget.index.clamp(0, 5) * 0.06).clamp(0.0, 0.30);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final raw = ((_controller.value - start) / (1.0 - start)).clamp(
          0.0,
          1.0,
        );
        final t = Curves.easeOutCubic.transform(raw);
        return Opacity(
          opacity: (0.28 + t * 0.72).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 14.0),
            child: child,
          ),
        );
      },
    );
  }
}

/// 带流光扫掠与弹性按压的高亮引导主按钮（支持主动触发一次流光暗示以吸引点击）。
class ShimmerActionButton extends StatefulWidget {
  const ShimmerActionButton({
    super.key,
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradientColors = const [OriginColors.signal, Color(0xFFD6FA5C)],
    this.foregroundColor = OriginColors.ink,
    this.height = 46,
    this.glintToken = 0,
  });

  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final List<Color> gradientColors;
  final Color foregroundColor;
  final double height;
  final int glintToken;

  @override
  State<ShimmerActionButton> createState() => _ShimmerActionButtonState();
}

class _ShimmerActionButtonState extends State<ShimmerActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glintController;

  @override
  void initState() {
    super.initState();
    _glintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        _glintController.forward(from: 0);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ShimmerActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glintToken != widget.glintToken &&
        !MediaQuery.disableAnimationsOf(context)) {
      _glintController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _glintController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final primary = widget.gradientColors.first;

    return TactilePressScale(
      enabled: enabled,
      hapticOnPress: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: enabled
              ? LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: widget.gradientColors,
                )
              : null,
          color: enabled ? null : OriginColors.disabledFill,
          border: enabled
              ? Border.all(
                  color: primary.computeLuminance() > 0.55
                      ? OriginColors.limeBorder
                      : primary.withValues(alpha: .15),
                )
              : null,
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: primary.withValues(alpha: .20),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: widget.buttonKey,
                  onTap: widget.onPressed,
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: widget.height,
                    width: double.infinity,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.icon != null) ...[
                              Icon(
                                widget.icon,
                                size: 17,
                                color: enabled
                                    ? widget.foregroundColor
                                    : OriginColors.disabledText,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: enabled
                                      ? widget.foregroundColor
                                      : OriginColors.disabledText,
                                  fontSize: 14,
                                  height: 1.1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: enabled
                                  ? widget.foregroundColor
                                  : OriginColors.disabledText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (enabled)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _glintController,
                      builder: (context, _) {
                        final v = _glintController.value;
                        if (!_glintController.isAnimating || v <= 0.01 || v >= 0.99) {
                          return const SizedBox.shrink();
                        }
                        final pos = -1.2 + v * 2.4;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(pos - 0.4, -0.5),
                              end: Alignment(pos + 0.4, 0.5),
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.34),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 带左右边缘渐变隐没与交互弹性的横向筛选胶囊条，交互手感与首页「心愿条」一致。
class EdgeFadedFilterStrip extends StatelessWidget {
  const EdgeFadedFilterStrip({
    super.key,
    required this.children,
    this.height = 38,
  });

  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0.0, 0.93, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(right: 16),
          child: Row(children: children),
        ),
      ),
    );
  }
}

/// 具备轻盈按压弹性与微震动反馈的筛选胶囊，增强点击反馈质感。
class TactileFilterPill extends StatelessWidget {
  const TactileFilterPill({
    super.key,
    this.pillKey,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor = OriginColors.signal,
    this.selectedTextColor = OriginColors.ink,
    this.outlinedSelected = false,
    this.leadingIcon,
    this.trailingIcon,
    this.compact = false,
  });

  final Key? pillKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color selectedTextColor;
  final bool outlinedSelected;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return TactilePressScale(
      pressedScale: 0.94,
      child: TwitchCategoryPill(
        key: pillKey,
        label: label,
        selected: selected,
        selectedColor: selectedColor,
        selectedTextColor: selectedTextColor,
        outlinedSelected: outlinedSelected,
        leadingIcon: leadingIcon,
        trailingIcon: trailingIcon,
        compact: compact,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
      ),
    );
  }
}
