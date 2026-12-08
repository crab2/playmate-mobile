import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// 当前元素在双屏切换动画中的角色。
enum HomeTransitionRole { idle, outgoing, incoming }

/// 向下传递双屏垂直切换进度与拖拽张力，让每个区块沿滑动方向有序错落划出与划入且互不重叠。
class HomeStageTransitionScope extends InheritedWidget {
  const HomeStageTransitionScope({
    super.key,
    required this.role,
    required this.progress,
    required this.slideDirection,
    required this.viewportHeight,
    required this.dragRatio,
    required this.startDragRatio,
    required super.child,
  });

  final HomeTransitionRole role;
  final double progress;

  /// `-1` 表示上滑切到次屏（旧屏自上而下依次向上划出，新屏自底部顺势向上划入）；
  /// `+1` 表示下滑返回首屏（旧屏自下而上依次向下划出，新屏自顶部顺势向下划入）。
  final int slideDirection;
  final double viewportHeight;

  /// 实时手势拖拽张力（负值表示向上拉动，正值表示向下拉动）。
  final double dragRatio;

  /// 触发切换瞬间的拖拽张力，用于让离场动效从跟手位置无缝衔接。
  final double startDragRatio;

  static HomeStageTransitionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeStageTransitionScope>();

  @override
  bool updateShouldNotify(covariant HomeStageTransitionScope oldWidget) =>
      oldWidget.role != role ||
      oldWidget.progress != progress ||
      oldWidget.slideDirection != slideDirection ||
      oldWidget.viewportHeight != viewportHeight ||
      oldWidget.dragRatio != dragRatio ||
      oldWidget.startDragRatio != startDragRatio;
}

/// 包装首页中的独立视觉行/模块：
/// - 上滑切屏（`slideDirection < 0`）时顶部元素率先向上划出、下方元素依次跟进，
///   新屏从底部自上而下依次划入，避免纵向元素重叠挤压；
/// - 下滑返回（`slideDirection > 0`）时底部元素率先向下划出、上方元素依次跟进，
///   新屏从顶部自下而上依次划入。
class HomeCascadeSlideBlock extends StatelessWidget {
  const HomeCascadeSlideBlock({
    super.key,
    required this.topOrder,
    required this.bottomOrder,
    required this.child,
  });

  /// 从顶往下的层级顺序：`0` 为最顶部，数值越大越靠底部。
  final int topOrder;

  /// 从底往上的层级顺序：`0` 为最底部，数值越大越靠顶部。
  final int bottomOrder;
  final Widget child;

  double _leadFactorForOrder(int leadOrder) =>
      (34.0 - leadOrder * 4.5).clamp(14.0, 34.0);

  @override
  Widget build(BuildContext context) {
    final scope = HomeStageTransitionScope.maybeOf(context);
    if (scope == null) return child;

    if (scope.role == HomeTransitionRole.idle) {
      if (scope.dragRatio.abs() < 0.001) return child;
      // 跟手拖拽时由滑动前沿元素轻微领跑，形成舒展无挤压的纵向张力
      final leadOrder = scope.dragRatio < 0 ? topOrder : bottomOrder;
      final shiftY = scope.dragRatio * _leadFactorForOrder(leadOrder);
      return Transform.translate(offset: Offset(0, shiftY), child: child);
    }

    final leadOrder = scope.slideDirection < 0 ? topOrder : bottomOrder;

    if (scope.role == HomeTransitionRole.outgoing) {
      final delay = (leadOrder * 0.045).clamp(0.0, 0.20);
      const slideSpan = 0.48;
      final raw = ((scope.progress - delay) / slideSpan).clamp(0.0, 1.0);
      final slideT = Curves.easeInCubic.transform(raw);
      final startDy = scope.startDragRatio * _leadFactorForOrder(leadOrder);
      final targetDy = scope.slideDirection * (scope.viewportHeight * 1.06);
      final dy = startDy + (targetDy - startDy) * slideT;
      final fadeRaw = ((raw - 0.56) / 0.44).clamp(0.0, 1.0);
      final opacity = (1.0 - Curves.easeIn.transform(fadeRaw)).clamp(0.0, 1.0);

      return Opacity(
        opacity: opacity,
        child: Transform.translate(offset: Offset(0, dy), child: child),
      );
    }

    // Incoming：新屏元素沿滑动方向依次滑入，前沿率先落位，后随元素顺滑收拢
    final delay = 0.22 + (leadOrder * 0.045).clamp(0.0, 0.20);
    final raw = ((scope.progress - delay) / (1.0 - delay)).clamp(0.0, 1.0);
    final slideT = Curves.easeOutCubic.transform(raw);
    final opacity = Curves.easeOut.transform((raw / 0.32).clamp(0.0, 1.0));

    // 上滑（-1）时新屏从底部（+height）划入；下滑（+1）时新屏从顶部（-height）划入
    final fromSign = -scope.slideDirection.toDouble();
    final dy = fromSign * (scope.viewportHeight * 1.04) * (1.0 - slideT);

    return Opacity(
      opacity: opacity,
      child: Transform.translate(offset: Offset(0, dy), child: child),
    );
  }
}

/// 辅助函数：根据当前切屏阶段计算外层容器背板的柔和透明度，
/// 避免背景层与纵向划出/划入的模块生硬叠加。
double cascadeStageBackdropOpacity(BuildContext context) {
  final scope = HomeStageTransitionScope.maybeOf(context);
  if (scope == null || scope.role == HomeTransitionRole.idle) return 1.0;
  if (scope.role == HomeTransitionRole.outgoing) {
    final t = (scope.progress / 0.48).clamp(0.0, 1.0);
    return (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
  }
  final t = ((scope.progress - 0.28) / 0.42).clamp(0.0, 1.0);
  return Curves.easeOut.transform(t).clamp(0.0, 1.0);
}

/// 首页双屏舞台容器：
/// - 支持上滑/下滑手势与顶部标签切换「精选大厅」与「心愿匹配」；
/// - 切屏时页面元素沿纵向阶梯顺滑划出与划入，与横向卡片轮播零冲突；
/// - 载入或切换至新页时在对应边缘浮现轻量手势箭头 HUD 提示，播放完毕自动淡出消失。
class HomeDualScreenDeck extends StatefulWidget {
  const HomeDualScreenDeck({
    super.key,
    required this.activeIndex,
    required this.onActiveIndexChanged,
    required this.primaryScreen,
    required this.secondaryScreen,
  });

  final int activeIndex;
  final ValueChanged<int> onActiveIndexChanged;
  final Widget primaryScreen;
  final Widget secondaryScreen;

  @override
  State<HomeDualScreenDeck> createState() => HomeDualScreenDeckState();
}

class HomeDualScreenDeckState extends State<HomeDualScreenDeck>
    with TickerProviderStateMixin {
  late final AnimationController _transitionController;
  late final AnimationController _snapBackController;
  late final AnimationController _hudController;

  int _displayedIndex = 0;
  int? _outgoingIndex;
  int _slideDirection = -1;
  double _dragOffset = 0;
  double _snapStartOffset = 0;
  double _transitionStartDragRatio = 0;
  double _lastViewportHeight = 640.0;
  double _nestedOverscroll = 0;

  bool _hudVisible = false;
  int _hudTargetPage = 0;

  bool get isTransitioning =>
      _outgoingIndex != null && _transitionController.isAnimating;

  @override
  void initState() {
    super.initState();
    _displayedIndex = widget.activeIndex;

    _transitionController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 540),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() {
              _outgoingIndex = null;
              _dragOffset = 0;
              _transitionStartDragRatio = 0;
              _nestedOverscroll = 0;
            });
            // 切屏完成后，在新页面对应边缘播放一次手势箭头 HUD 提示
            _triggerSwipeHud(forPage: _displayedIndex);
          }
        });

    _snapBackController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final t = Curves.easeOutCubic.transform(_snapBackController.value);
          setState(() {
            _dragOffset = _snapStartOffset * (1.0 - t);
          });
        });

    _hudController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2300),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _hudVisible = false);
          }
        });

    // 首次载入首屏后展示一次底部上滑 HUD 提示，播完即消失
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _triggerSwipeHud(forPage: _displayedIndex);
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomeDualScreenDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeIndex != _displayedIndex) {
      _startTransitionTo(widget.activeIndex);
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _snapBackController.dispose();
    _hudController.dispose();
    super.dispose();
  }

  void _triggerSwipeHud({required int forPage}) {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_hudVisible) {
        setState(() => _hudVisible = false);
      }
      return;
    }
    setState(() {
      _hudTargetPage = forPage;
      _hudVisible = true;
    });
    _hudController.forward(from: 0);
  }

  void _dismissHudImmediately() {
    if (!_hudVisible) return;
    _hudController.stop();
    setState(() => _hudVisible = false);
  }

  double _dragRatioFor(double offset, double viewportHeight) {
    if (viewportHeight <= 0) return 0.0;
    return (offset / (viewportHeight * 0.34)).clamp(-1.0, 1.0);
  }

  void _startTransitionTo(int targetIndex) {
    final clamped = targetIndex.clamp(0, 1);
    if (clamped == _displayedIndex) return;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final dir = clamped > _displayedIndex ? -1 : 1;
    final startDragRatio = _dragRatioFor(_dragOffset, _lastViewportHeight);
    _snapBackController.stop();
    _dismissHudImmediately();

    if (disableAnimations) {
      _transitionController.stop();
      setState(() {
        _displayedIndex = clamped;
        _outgoingIndex = null;
        _slideDirection = dir;
        _dragOffset = 0;
        _transitionStartDragRatio = 0;
        _nestedOverscroll = 0;
      });
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _outgoingIndex = _displayedIndex;
      _displayedIndex = clamped;
      _slideDirection = dir;
      _transitionStartDragRatio = startDragRatio;
      _dragOffset = 0;
      _nestedOverscroll = 0;
    });
    _transitionController.forward(from: 0);
  }

  void _handleDragStart(DragStartDetails details) {
    if (isTransitioning) return;
    _snapBackController.stop();
    _dismissHudImmediately();
  }

  void _applyVerticalDelta(double delta, double height) {
    final next = _dragOffset + delta;
    // 首屏鼓励向上滑（负值）进入心愿匹配，次屏鼓励向下滑（正值）返回精选大厅，反方向轻阻尼
    final maxPull = height * 0.34;
    final double damped;
    if (_displayedIndex == 0 && next > 0) {
      damped = (next * 0.18).clamp(0.0, 24.0);
    } else if (_displayedIndex == 1 && next < 0) {
      damped = (next * 0.18).clamp(-24.0, 0.0);
    } else {
      damped = next.clamp(-maxPull, maxPull);
    }
    setState(() => _dragOffset = damped);
  }

  void _handleDragUpdate(DragUpdateDetails details, double height) {
    if (isTransitioning) return;
    _applyVerticalDelta(details.delta.dy, height);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (isTransitioning) return;
    final velocity = details.primaryVelocity ?? 0;

    if (_displayedIndex == 0 && (_dragOffset < -44 || velocity < -260)) {
      widget.onActiveIndexChanged(1);
      return;
    }
    if (_displayedIndex == 1 && (_dragOffset > 44 || velocity > 260)) {
      widget.onActiveIndexChanged(0);
      return;
    }

    _snapBackOrReset();
  }

  void _handleDragCancel() {
    _snapBackOrReset();
  }

  void _snapBackOrReset() {
    if (_dragOffset.abs() > 0.5) {
      _snapStartOffset = _dragOffset;
      _snapBackController.forward(from: 0);
    } else if (_dragOffset != 0) {
      setState(() => _dragOffset = 0);
    }
  }

  /// 兼容超矮屏启用内部纵向滚动时的边缘越界续滑切屏。
  bool _handleNestedScrollNotification(
    ScrollNotification notification,
    double height,
  ) {
    if (notification.metrics.axis != Axis.vertical || isTransitioning) {
      return false;
    }

    if (notification is OverscrollNotification) {
      final overscroll = notification.overscroll;
      if (_displayedIndex == 0 && overscroll > 0) {
        _snapBackController.stop();
        _dismissHudImmediately();
        _nestedOverscroll -= overscroll;
        _applyVerticalDelta(-overscroll, height);
      } else if (_displayedIndex == 1 && overscroll < 0) {
        _snapBackController.stop();
        _dismissHudImmediately();
        _nestedOverscroll -= overscroll;
        _applyVerticalDelta(-overscroll, height);
      }
    } else if (notification is ScrollEndNotification &&
        _nestedOverscroll.abs() > 0) {
      final accumulated = _nestedOverscroll;
      _nestedOverscroll = 0;
      if (_displayedIndex == 0 && accumulated < -44) {
        widget.onActiveIndexChanged(1);
      } else if (_displayedIndex == 1 && accumulated > 44) {
        widget.onActiveIndexChanged(0);
      } else {
        _snapBackOrReset();
      }
    }
    return false;
  }

  Widget _buildScreenSlot({
    required int index,
    required Widget child,
    required double viewportHeight,
  }) {
    final isOutgoing = _outgoingIndex == index;
    final isCurrent = _displayedIndex == index;
    final isVisible = isCurrent || isOutgoing;

    final HomeTransitionRole role;
    if (isOutgoing) {
      role = HomeTransitionRole.outgoing;
    } else if (isCurrent && _outgoingIndex != null) {
      role = HomeTransitionRole.incoming;
    } else {
      role = HomeTransitionRole.idle;
    }

    final dragRatio = role == HomeTransitionRole.idle
        ? _dragRatioFor(_dragOffset, viewportHeight)
        : 0.0;

    return Offstage(
      offstage: !isVisible,
      child: TickerMode(
        enabled: isVisible,
        child: IgnorePointer(
          ignoring: !isCurrent || _outgoingIndex != null,
          child: HomeStageTransitionScope(
            role: role,
            progress: _transitionController.value,
            slideDirection: _slideDirection,
            viewportHeight: viewportHeight,
            dragRatio: dragRatio,
            startDragRatio: isOutgoing ? _transitionStartDragRatio : 0.0,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 640.0;
        _lastViewportHeight = height;

        return NotificationListener<ScrollNotification>(
          onNotification: (notification) =>
              _handleNestedScrollNotification(notification, height),
          child: GestureDetector(
            key: const Key('home-dual-screen-gesture'),
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: _handleDragStart,
            onVerticalDragUpdate: (details) =>
                _handleDragUpdate(details, height),
            onVerticalDragEnd: _handleDragEnd,
            onVerticalDragCancel: _handleDragCancel,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _transitionController,
                _hudController,
              ]),
              builder: (context, _) {
                final pullIntensity =
                    (_dragOffset.abs() / (height * 0.22)).clamp(0.0, 1.0);
                final isPullingUp = _displayedIndex == 0 && _dragOffset < -2;
                final isPullingDown = _displayedIndex == 1 && _dragOffset > 2;

                return ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildScreenSlot(
                        index: 0,
                        child: widget.primaryScreen,
                        viewportHeight: height,
                      ),
                      _buildScreenSlot(
                        index: 1,
                        child: widget.secondaryScreen,
                        viewportHeight: height,
                      ),
                      // 仅在用户主动竖拖时显现的边缘柔光提示
                      if (_outgoingIndex == null &&
                          (isPullingUp || isPullingDown))
                        _EdgeDragPortalGlow(
                          onBottomEdge: _displayedIndex == 0,
                          accentColor: _displayedIndex == 0
                              ? TwitchDiscoveryColors.companionViolet
                              : OriginColors.signal,
                          pullIntensity: pullIntensity,
                        ),
                      // 屏幕底部/顶部手势箭头 HUD 提示：载入或滑入新页时展示，播完即自动消失
                      if (_hudVisible && _outgoingIndex == null)
                        _SwipeGestureHudOverlay(
                          key: Key(
                            _hudTargetPage == 0
                                ? 'home-swipe-hud-up'
                                : 'home-swipe-hud-down',
                          ),
                          isUpSwipe: _hudTargetPage == 0,
                          progress: _hudController.value,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// 屏幕底部/顶部边缘弱化手势引导 HUD：
/// - 无圆角矩形外框，紧贴屏幕底部或顶部边缘，采用低矮修长的横向构图，减少对主内容视觉干扰；
/// - 首屏底部弱提示「上滑切换」，次屏顶部弱提示「下滑返回」；
/// - 动画包含柔和渐入、两轮纤细矢量箭头微幅滑行脉冲，最后自动渐隐消失。
class _SwipeGestureHudOverlay extends StatelessWidget {
  const _SwipeGestureHudOverlay({
    super.key,
    required this.isUpSwipe,
    required this.progress,
  });

  final bool isUpSwipe;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final double envelope;
    if (progress < 0.16) {
      envelope = Curves.easeOut.transform(progress / 0.16);
    } else if (progress > 0.78) {
      envelope = (1.0 - Curves.easeIn.transform((progress - 0.78) / 0.22))
          .clamp(0.0, 1.0);
    } else {
      envelope = 1.0;
    }

    // 整体透明度上限弱化，避免抢夺主页面焦点
    final opacity = envelope * 0.64;
    if (opacity <= 0.005) return const SizedBox.shrink();

    final activeSpan = ((progress - 0.12) / 0.70).clamp(0.0, 1.0);
    final cycle = (activeSpan * 2.0) % 1.0;
    final glideT = Curves.easeInOutSine.transform(cycle);

    final accent = isUpSwipe
        ? TwitchDiscoveryColors.companionViolet
        : OriginColors.signal;
    final glyphColor = Color.lerp(Colors.white, accent, 0.34)!;
    final labelText = isUpSwipe ? '上滑切换' : '下滑返回';

    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: isUpSwipe
              ? Alignment.bottomCenter
              : Alignment.topCenter,
          child: Opacity(
            opacity: opacity,
            child: SizedBox(
              width: 184,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _EdgeWhisperRailPainter(
                        isUpSwipe: isUpSwipe,
                        accent: accent,
                        glyphColor: glyphColor,
                        glideT: glideT,
                        cycle: cycle,
                      ),
                    ),
                  ),
                  Positioned(
                    top: isUpSwipe ? null : 5,
                    bottom: isUpSwipe ? 5 : null,
                    left: 0,
                    right: 0,
                    child: Text(
                      labelText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: glyphColor.withValues(alpha: 0.62),
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 绘制无框、低矮修长、弱化的底部/顶部边缘手势引导矢量：
/// - 紧贴边缘的横向淡入淡出微光细线；
/// - 轻雾状单向边缘彩晕（无任何矩形边界）；
/// - 舒展纤细的双层级联尖角箭头，随滑动周期轻盈纵向位移。
class _EdgeWhisperRailPainter extends CustomPainter {
  const _EdgeWhisperRailPainter({
    required this.isUpSwipe,
    required this.accent,
    required this.glyphColor,
    required this.glideT,
    required this.cycle,
  });

  final bool isUpSwipe;
  final Color accent;
  final Color glyphColor;
  final double glideT;
  final double cycle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outerY = isUpSwipe ? h : 0.0;

    // 1. 极柔边缘呼吸光雾（左右两端淡出为 0，向页面内迅速淡出为 0，无任何框线感）
    final hazeCenter = Offset(w * 0.5, outerY);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawOval(
      Rect.fromCenter(center: hazeCenter, width: w * 0.96, height: h * 1.85),
      Paint()
        ..shader = RadialGradient(
          center: isUpSwipe ? Alignment.bottomCenter : Alignment.topCenter,
          radius: 1.0,
          colors: [
            accent.withValues(alpha: 0.13),
            accent.withValues(alpha: 0.04),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();

    // 2. 紧贴边缘的修长微光引导细线（1.2px，左右两端完全渐隐）
    final railY = isUpSwipe ? h - 1.2 : 1.2;
    canvas.drawLine(
      Offset(w * 0.12, railY),
      Offset(w * 0.88, railY),
      Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            accent.withValues(alpha: 0.34),
            glyphColor.withValues(alpha: 0.42),
            accent.withValues(alpha: 0.28),
            Colors.transparent,
          ],
          stops: const [0.0, 0.25, 0.50, 0.78, 1.0],
        ).createShader(Offset.zero & size),
    );

    // 3. 舒展、纤细的纵向方向箭头 + 柔和级联尾迹
    final dir = isUpSwipe ? -1.0 : 1.0;
    final travel = dir * (glideT * 4.4 - 2.2);
    final centerX = w * 0.5;
    const chevronHalfW = 19.0;
    const chevronSpanY = 5.5;
    final baseTipY = isUpSwipe ? 11.0 : h - 11.0;

    for (var i = 0; i < 2; i++) {
      final phase = (math.sin((cycle * math.pi * 2) - i * 1.15) + 1) * 0.5;
      final trailOffset = -dir * i * 5.0;
      final tipY = (baseTipY + travel + trailOffset).clamp(4.0, h - 4.0);
      final tailY = tipY - dir * chevronSpanY;
      final halfW = chevronHalfW * (i == 0 ? 1.0 : 0.76);
      final alpha = i == 0
          ? (0.44 + phase * 0.42)
          : (0.16 + phase * 0.26);

      final path = Path()
        ..moveTo(centerX - halfW, tailY)
        ..lineTo(centerX, tipY)
        ..lineTo(centerX + halfW, tailY);

      canvas.drawPath(
        path,
        Paint()
          ..color = Color.lerp(
            accent,
            glyphColor,
            i == 0 ? 0.65 : 0.35,
          )!.withValues(alpha: alpha)
          ..strokeWidth = i == 0 ? 1.65 : 1.15
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EdgeWhisperRailPainter oldDelegate) {
    return oldDelegate.isUpSwipe != isUpSwipe ||
        oldDelegate.accent != accent ||
        oldDelegate.glyphColor != glyphColor ||
        oldDelegate.glideT != glideT ||
        oldDelegate.cycle != cycle;
  }
}

/// 仅在用户主动竖拖时显现的边缘能量光晕。
class _EdgeDragPortalGlow extends StatelessWidget {
  const _EdgeDragPortalGlow({
    required this.onBottomEdge,
    required this.accentColor,
    required this.pullIntensity,
  });

  final bool onBottomEdge;
  final Color accentColor;
  final double pullIntensity;

  @override
  Widget build(BuildContext context) {
    final stripHeight = 10.0 + pullIntensity * 16.0;
    return Positioned(
      left: 0,
      right: 0,
      bottom: onBottomEdge ? 0 : null,
      top: onBottomEdge ? null : 0,
      height: stripHeight,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: onBottomEdge
                  ? Alignment.bottomCenter
                  : Alignment.topCenter,
              end: onBottomEdge ? Alignment.topCenter : Alignment.bottomCenter,
              colors: [
                accentColor.withValues(alpha: 0.32 * pullIntensity),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 首页顶部双屏轻量切换指示条（清晰标示当前位于「精选大厅」或「心愿匹配」，支持点击切换）。
class HomeScreenPageIndicator extends StatelessWidget {
  const HomeScreenPageIndicator({
    super.key,
    required this.activeIndex,
    required this.onlineCount,
    required this.onSelect,
    this.onOpenAllCompanions,
  });

  final int activeIndex;
  final int onlineCount;
  final ValueChanged<int> onSelect;
  final VoidCallback? onOpenAllCompanions;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: const Color(0xCC121922),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 0.9,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ScreenTabChip(
                  key: const Key('home-screen-tab-0'),
                  label: '精选大厅',
                  selected: activeIndex == 0,
                  accent: OriginColors.signal,
                  onTap: () => onSelect(0),
                ),
                const SizedBox(width: 2),
                _ScreenTabChip(
                  key: const Key('home-screen-tab-1'),
                  label: '心愿匹配',
                  selected: activeIndex == 1,
                  accent: TwitchDiscoveryColors.companionViolet,
                  onTap: () => onSelect(1),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (activeIndex == 1 && onOpenAllCompanions != null)
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('home-all-companions-action'),
                onTap: onOpenAllCompanions,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '全部陪玩',
                        style: TextStyle(
                          color: OriginColors.secondary.withValues(alpha: 0.9),
                          fontSize: 12,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 1),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: OriginColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _IndicatorDot(
                  active: activeIndex == 0,
                  color: OriginColors.signal,
                ),
                const SizedBox(width: 5),
                _IndicatorDot(
                  active: activeIndex == 1,
                  color: TwitchDiscoveryColors.companionViolet,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ScreenTabChip extends StatelessWidget {
  const _ScreenTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.65)
                  : Colors.transparent,
              width: 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : OriginColors.muted,
              fontSize: 12,
              height: 1.1,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _IndicatorDot extends StatelessWidget {
  const _IndicatorDot({required this.active, required this.color});

  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: active ? 18 : 6,
      height: 5,
      decoration: BoxDecoration(
        color: active ? color : Colors.white.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(999),
        boxShadow: active
            ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8)]
            : null,
      ),
    );
  }
}
