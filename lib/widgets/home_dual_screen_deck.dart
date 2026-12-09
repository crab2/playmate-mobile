import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../features/discovery/home_swipe_hud_policy.dart';
import 'home_swipe_hud.dart';
import 'twitch_discovery_ui.dart';

export 'home_swipe_hud.dart'
    show
        HomeEdgeDragPortalGlow,
        HomeSwipeGestureHudOverlay,
        computeSwipeUpHudOpacity,
        computeSwipeUpHudPageOffset,
        computeSwipeUpHudSlideY,
        kHomeSwipeHudLiftDistance;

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
    this.startExtraDy = 0.0,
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

  /// 触发切换瞬间由首屏引导动画保留的起始纵向微移量（避免中途上滑切屏时发生单帧跳变）。
  final double startExtraDy;

  static HomeStageTransitionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeStageTransitionScope>();

  @override
  bool updateShouldNotify(covariant HomeStageTransitionScope oldWidget) =>
      oldWidget.role != role ||
      oldWidget.progress != progress ||
      oldWidget.slideDirection != slideDirection ||
      oldWidget.viewportHeight != viewportHeight ||
      oldWidget.dragRatio != dragRatio ||
      oldWidget.startDragRatio != startDragRatio ||
      oldWidget.startExtraDy != startExtraDy;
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
      final startDy =
          scope.startDragRatio * _leadFactorForOrder(leadOrder) +
          scope.startExtraDy;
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
/// - 载入或返回首屏时仅中间舞台向上平滑微移并停留约 1 秒，在底部浮现「上滑心愿匹配」引导，播完自然回落消失；次屏不再展示边缘手势 HUD。
class HomeDualScreenDeck extends StatefulWidget {
  const HomeDualScreenDeck({
    super.key,
    required this.activeIndex,
    required this.onActiveIndexChanged,
    required this.primaryScreen,
    required this.secondaryScreen,
    this.isActive = true,
    this.hudPolicy,
    this.onStageVisualChanged,
  });

  final int activeIndex;
  final ValueChanged<int> onActiveIndexChanged;
  final Widget primaryScreen;
  final Widget secondaryScreen;
  final bool isActive;
  final HomeSwipeHudPolicy? hudPolicy;
  final void Function(double morph, double dragTension)? onStageVisualChanged;

  @override
  State<HomeDualScreenDeck> createState() => HomeDualScreenDeckState();
}

class HomeDualScreenDeckState extends State<HomeDualScreenDeck>
    with TickerProviderStateMixin {
  late final AnimationController _transitionController;
  late final AnimationController _snapBackController;
  late final AnimationController _hudController;
  late final AnimationController _hudSettleController;

  int _displayedIndex = 0;
  int? _outgoingIndex;
  int _slideDirection = -1;
  double _dragOffset = 0;
  double _snapStartOffset = 0;
  double _transitionStartDragRatio = 0;
  double _transitionStartExtraDy = 0;
  double _lastViewportHeight = 640.0;
  double _nestedOverscroll = 0;

  bool _hudVisible = false;
  double _hudSettleStartOffset = 0;
  bool _nextTransitionViaSwipeOrHud = false;
  late final HomeSwipeHudPolicy _fallbackHudPolicy = HomeSwipeHudPolicy();

  HomeSwipeHudPolicy get _hudPolicy => widget.hudPolicy ?? _fallbackHudPolicy;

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
        )
          ..addListener(_emitStageVisual)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() {
                _outgoingIndex = null;
                _dragOffset = 0;
                _transitionStartExtraDy = 0;
                _transitionStartDragRatio = 0;
                _nestedOverscroll = 0;
              });
              _emitStageVisual();
              // 返回首屏时仍交由频控规则决定，已展示过或已进入过次屏时不会重复播放
              _maybeTriggerSwipeHud(forPage: _displayedIndex);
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
          _emitStageVisual();
        });

    _hudController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1850),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _hudVisible = false);
          }
        });

    _hudSettleController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 180),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _hudSettleStartOffset = 0;
          }
        });

    // 首次载入首屏后由频控策略决定是否展示底部「上滑心愿匹配」引导
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _maybeTriggerSwipeHud(forPage: _displayedIndex);
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomeDualScreenDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeIndex != _displayedIndex) {
      _startTransitionTo(widget.activeIndex);
    } else if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _maybeTriggerSwipeHud(forPage: _displayedIndex);
        }
      });
    } else if (oldWidget.isActive && !widget.isActive) {
      _dismissHudImmediately(smoothSettle: false);
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _snapBackController.dispose();
    _hudController.dispose();
    _hudSettleController.dispose();
    super.dispose();
  }

  double get _effectiveHudPageOffset {
    if (_outgoingIndex != null) return 0.0;
    if (_hudVisible && _displayedIndex == 0) {
      return computeSwipeUpHudPageOffset(_hudController.value);
    }
    if (_hudSettleController.isAnimating && _hudSettleStartOffset != 0) {
      final t = Curves.easeOutCubic.transform(_hudSettleController.value);
      return _hudSettleStartOffset * (1.0 - t);
    }
    return 0.0;
  }

  void _maybeTriggerSwipeHud({required int forPage}) {
    if (!mounted) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final allowed =
        _outgoingIndex == null &&
        _hudPolicy.shouldAutoShow(
          isHomeActive: widget.isActive,
          pageIndex: forPage,
          disableAnimations: disableAnimations,
        );
    if (!allowed) {
      _hudController.stop();
      _hudSettleController.stop();
      _hudSettleStartOffset = 0;
      if (_hudVisible) {
        setState(() => _hudVisible = false);
      }
      return;
    }
    _hudPolicy.markShown();
    _hudSettleController.stop();
    _hudSettleStartOffset = 0;
    setState(() => _hudVisible = true);
    _hudController.forward(from: 0);
  }

  void _dismissHudImmediately({bool smoothSettle = true}) {
    if (!_hudVisible) return;
    _hudPolicy.suppressForSession();
    final currentOffset = _effectiveHudPageOffset;
    _hudController.stop();
    setState(() => _hudVisible = false);
    final disableAnimations =
        !mounted || MediaQuery.disableAnimationsOf(context);
    if (smoothSettle && !disableAnimations && currentOffset.abs() > 0.2) {
      _hudSettleStartOffset = currentOffset;
      _hudSettleController.forward(from: 0);
    } else {
      _hudSettleController.stop();
      _hudSettleStartOffset = 0;
    }
  }

  double _dragRatioFor(double offset, double viewportHeight) {
    if (viewportHeight <= 0) return 0.0;
    return (offset / (viewportHeight * 0.34)).clamp(-1.0, 1.0);
  }

  void _emitStageVisual() {
    final listener = widget.onStageVisualChanged;
    if (listener == null) return;
    if (_outgoingIndex != null) {
      final t = Curves.easeInOutCubic.transform(_transitionController.value);
      final from = _outgoingIndex!.toDouble();
      final to = _displayedIndex.toDouble();
      final morph = (from + (to - from) * t).clamp(0.0, 1.0);
      listener(morph, 0.0);
      return;
    }
    final dragRatio = _dragRatioFor(_dragOffset, _lastViewportHeight);
    final double morph;
    if (_displayedIndex == 0) {
      morph = (-dragRatio * 0.28).clamp(0.0, 0.32);
    } else {
      morph = (1.0 - dragRatio * 0.28).clamp(0.68, 1.0);
    }
    listener(morph, dragRatio);
  }

  void _requestScreenSwitch(int targetIndex, {bool viaSwipeOrHud = false}) {
    _nextTransitionViaSwipeOrHud = viaSwipeOrHud && targetIndex == 1;
    widget.onActiveIndexChanged(targetIndex);
  }

  void _startTransitionTo(int targetIndex) {
    final clamped = targetIndex.clamp(0, 1);
    final viaSwipeOrHud = _nextTransitionViaSwipeOrHud;
    _nextTransitionViaSwipeOrHud = false;
    if (clamped == _displayedIndex) return;

    if (clamped == 1) {
      _hudPolicy.markWishMatchEntered(viaSwipeOrHud: viaSwipeOrHud);
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final dir = clamped > _displayedIndex ? -1 : 1;
    final startDragRatio = _dragRatioFor(_dragOffset, _lastViewportHeight);
    final currentHudOffset = _displayedIndex == 0
        ? _effectiveHudPageOffset
        : 0.0;
    _snapBackController.stop();
    _dismissHudImmediately(smoothSettle: false);

    if (disableAnimations) {
      _transitionController.stop();
      setState(() {
        _displayedIndex = clamped;
        _outgoingIndex = null;
        _slideDirection = dir;
        _dragOffset = 0;
        _transitionStartDragRatio = 0;
        _transitionStartExtraDy = 0;
        _nestedOverscroll = 0;
      });
      _emitStageVisual();
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _outgoingIndex = _displayedIndex;
      _displayedIndex = clamped;
      _slideDirection = dir;
      _transitionStartDragRatio = startDragRatio;
      _transitionStartExtraDy = currentHudOffset;
      _dragOffset = 0;
      _nestedOverscroll = 0;
    });
    _transitionController.forward(from: 0);
    _emitStageVisual();
  }

  void _handleDragStart(DragStartDetails details) {
    if (isTransitioning) return;
    _nextTransitionViaSwipeOrHud = false;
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
    _emitStageVisual();
  }

  void _handleDragUpdate(DragUpdateDetails details, double height) {
    if (isTransitioning) return;
    _applyVerticalDelta(details.delta.dy, height);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (isTransitioning) return;
    final velocity = details.primaryVelocity ?? 0;

    if (_displayedIndex == 0 && (_dragOffset < -44 || velocity < -260)) {
      _requestScreenSwitch(1, viaSwipeOrHud: true);
      return;
    }
    if (_displayedIndex == 1 && (_dragOffset > 44 || velocity > 260)) {
      _requestScreenSwitch(0);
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
      _emitStageVisual();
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
        _requestScreenSwitch(1, viaSwipeOrHud: true);
      } else if (_displayedIndex == 1 && accumulated > 44) {
        _requestScreenSwitch(0);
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
    required double hudOffsetY,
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

    Widget slotContent = Transform.translate(
      key: index == 0 ? const Key('home-hud-page-nudge') : null,
      offset: Offset(0, index == 0 ? hudOffsetY : 0.0),
      child: HomeStageTransitionScope(
        role: role,
        progress: _transitionController.value,
        slideDirection: _slideDirection,
        viewportHeight: viewportHeight,
        dragRatio: dragRatio,
        startDragRatio: isOutgoing ? _transitionStartDragRatio : 0.0,
        startExtraDy: isOutgoing ? _transitionStartExtraDy : 0.0,
        child: child,
      ),
    );

    // 仅在首屏中间部分上移时于顶边做极浅柔和渐隐，避免内容直接顶入或生硬截断固定顶栏
    if (index == 0 && _outgoingIndex == null && hudOffsetY < -0.5) {
      final liftRatio =
          (-hudOffsetY / kHomeSwipeHudLiftDistance).clamp(0.0, 1.0);
      final fadeStop =
          ((14.0 * liftRatio) / math.max(120.0, viewportHeight)).clamp(
        0.004,
        0.08,
      );
      slotContent = ShaderMask(
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.transparent, Colors.white, Colors.white],
          stops: [0.0, fadeStop, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: slotContent,
      );
    }

    return Offstage(
      offstage: !isVisible,
      child: TickerMode(
        enabled: isVisible,
        child: IgnorePointer(
          ignoring: !isCurrent || _outgoingIndex != null,
          child: slotContent,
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
                _hudSettleController,
              ]),
              builder: (context, _) {
                final pullIntensity =
                    (_dragOffset.abs() / (height * 0.22)).clamp(0.0, 1.0);
                final isPullingUp = _displayedIndex == 0 && _dragOffset < -2;
                final isPullingDown = _displayedIndex == 1 && _dragOffset > 2;
                final hudOffsetY = _effectiveHudPageOffset;

                return ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildScreenSlot(
                        index: 0,
                        child: widget.primaryScreen,
                        viewportHeight: height,
                        hudOffsetY: hudOffsetY,
                      ),
                      _buildScreenSlot(
                        index: 1,
                        child: widget.secondaryScreen,
                        viewportHeight: height,
                        hudOffsetY: 0.0,
                      ),
                      // 仅在用户主动竖拖时显现的边缘柔光提示
                      if (_outgoingIndex == null &&
                          (isPullingUp || isPullingDown))
                        HomeEdgeDragPortalGlow(
                          onBottomEdge: _displayedIndex == 0,
                          accentColor: _displayedIndex == 0
                              ? TwitchDiscoveryColors.companionViolet
                              : OriginColors.signal,
                          pullIntensity: pullIntensity,
                        ),
                      // 仅在首屏满足展示频控规则时于底部留白区展示「上滑心愿匹配」引导 HUD，播完自动消失
                      if (_hudVisible &&
                          _outgoingIndex == null &&
                          _displayedIndex == 0)
                        HomeSwipeGestureHudOverlay(
                          key: const Key('home-swipe-hud-up'),
                          progress: _hudController.value,
                          onTap: () =>
                              _requestScreenSwitch(1, viaSwipeOrHud: true),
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
