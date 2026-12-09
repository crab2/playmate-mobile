import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/theme.dart';
import 'order_matching_painters.dart';
import 'twitch_discovery_ui.dart';

/// 订单「匹配中」流光动效统一时钟作用域。
///
/// 整页共享单个 [Ticker] 与 [ValueNotifier]（以秒为单位单调推进），
/// 让顶部极光卡片、雷达扫描、流光轨道、脉冲圆点与当前进度节点严格同频且零树重建；
/// 自动响应 [MediaQuery.disableAnimationsOf]、[TickerMode] 与应用前后台切换。
class OrderMatchingMotionScope extends StatefulWidget {
  const OrderMatchingMotionScope({
    super.key,
    required this.active,
    required this.child,
    this.debugSeconds,
  });

  final bool active;
  final Widget child;
  final double? debugSeconds;

  static OrderMatchingMotionClock? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_OrderMatchingMotionInherited>()
        ?.clock;
  }

  @override
  State<OrderMatchingMotionScope> createState() =>
      _OrderMatchingMotionScopeState();
}

class OrderMatchingMotionClock {
  const OrderMatchingMotionClock({
    required this.elapsedSeconds,
    required this.animated,
  });

  final ValueListenable<double> elapsedSeconds;
  final bool animated;
}

class _OrderMatchingMotionScopeState extends State<OrderMatchingMotionScope>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _restSeconds = 0.75;

  late final Ticker _ticker;
  late final ValueNotifier<double> _elapsedNotifier;
  Duration? _lastTick;
  bool _appResumed = true;
  bool _disableAnimations = false;
  bool _tickerEnabled = true;

  bool get _shouldAnimate =>
      widget.active &&
      widget.debugSeconds == null &&
      !_disableAnimations &&
      _tickerEnabled &&
      _appResumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _elapsedNotifier = ValueNotifier<double>(
      widget.debugSeconds ?? _restSeconds,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.of(context);
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant OrderMatchingMotionScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.debugSeconds != oldWidget.debugSeconds &&
        widget.debugSeconds != null) {
      _elapsedNotifier.value = widget.debugSeconds!;
    }
    if (oldWidget.active != widget.active ||
        oldWidget.debugSeconds != widget.debugSeconds) {
      _syncPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncPlayback();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dt <= 0) return;
    _elapsedNotifier.value += dt;
  }

  void _syncPlayback() {
    if (_shouldAnimate) {
      if (!_ticker.isActive) {
        _lastTick = null;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) {
        _ticker.stop(canceled: false);
        _lastTick = null;
      }
      if (widget.debugSeconds != null) {
        _elapsedNotifier.value = widget.debugSeconds!;
      } else if (_disableAnimations) {
        _elapsedNotifier.value = _restSeconds;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _elapsedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _OrderMatchingMotionInherited(
      clock: OrderMatchingMotionClock(
        elapsedSeconds: _elapsedNotifier,
        animated: _shouldAnimate,
      ),
      child: widget.child,
    );
  }
}

class _OrderMatchingMotionInherited extends InheritedWidget {
  const _OrderMatchingMotionInherited({
    required this.clock,
    required super.child,
  });

  final OrderMatchingMotionClock clock;

  @override
  bool updateShouldNotify(covariant _OrderMatchingMotionInherited oldWidget) =>
      oldWidget.clock.animated != clock.animated ||
      oldWidget.clock.elapsedSeconds != clock.elapsedSeconds;
}

/// 订单详情页「匹配中」流光极光 + 扫描雷达头部状态卡片（方案 B）。
class OrderMatchingHeroCard extends StatelessWidget {
  const OrderMatchingHeroCard({
    super.key,
    required this.statusLabel,
    required this.title,
    required this.description,
    required this.orderNumber,
    required this.onCopyOrderNumber,
    this.animate = true,
    this.debugSeconds,
  });

  final String statusLabel;
  final String title;
  final String description;
  final String orderNumber;
  final VoidCallback onCopyOrderNumber;
  final bool animate;
  final double? debugSeconds;

  @override
  Widget build(BuildContext context) {
    final existing = OrderMatchingMotionScope.maybeOf(context);
    if (existing != null && debugSeconds == null && animate) {
      return _OrderMatchingHeroCardView(
        clock: existing,
        statusLabel: statusLabel,
        title: title,
        description: description,
        orderNumber: orderNumber,
        onCopyOrderNumber: onCopyOrderNumber,
      );
    }
    return OrderMatchingMotionScope(
      active: animate,
      debugSeconds: debugSeconds,
      child: Builder(
        builder: (innerContext) => _OrderMatchingHeroCardView(
          clock: OrderMatchingMotionScope.maybeOf(innerContext)!,
          statusLabel: statusLabel,
          title: title,
          description: description,
          orderNumber: orderNumber,
          onCopyOrderNumber: onCopyOrderNumber,
        ),
      ),
    );
  }
}

class _OrderMatchingHeroCardView extends StatelessWidget {
  const _OrderMatchingHeroCardView({
    required this.clock,
    required this.statusLabel,
    required this.title,
    required this.description,
    required this.orderNumber,
    required this.onCopyOrderNumber,
  });

  final OrderMatchingMotionClock clock;
  final String statusLabel;
  final String title;
  final String description;
  final String orderNumber;
  final VoidCallback onCopyOrderNumber;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('order-matching-hero-card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          const BoxShadow(
            color: Color(0x5204090D),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
          BoxShadow(
            color: TwitchDiscoveryColors.violet.withValues(alpha: 0.18),
            blurRadius: 24,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          key: const Key('order-matching-aurora-paint'),
          painter: OrderMatchingAuroraPainter(
            elapsedSeconds: clock.elapsedSeconds,
            animated: clock.animated,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _MatchingLiveStatusPill(
                      label: statusLabel,
                      clock: clock,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          onTap: onCopyOrderNumber,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    orderNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.secondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: OriginColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MatchingShimmerTitle(title: title, clock: clock),
                          const SizedBox(height: 6),
                          Text(
                            description,
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 13,
                              height: 1.48,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: CustomPaint(
                          key: const Key('order-matching-radar-paint'),
                          painter: OrderMatchingRadarPainter(
                            elapsedSeconds: clock.elapsedSeconds,
                            animated: clock.animated,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ExcludeSemantics(
                  child: SizedBox(
                    width: double.infinity,
                    height: 3.5,
                    child: CustomPaint(
                      key: const Key('order-matching-energy-track'),
                      painter: OrderMatchingEnergyTrackPainter(
                        elapsedSeconds: clock.elapsedSeconds,
                        animated: clock.animated,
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

class _MatchingLiveStatusPill extends StatelessWidget {
  const _MatchingLiveStatusPill({required this.label, required this.clock});

  final String label;
  final OrderMatchingMotionClock clock;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('order-matching-status-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: OriginColors.signal.withValues(alpha: 0.12),
        border: Border.all(color: OriginColors.signal.withValues(alpha: 0.52)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CustomPaint(
              painter: OrderMatchingPulsePainter(
                elapsedSeconds: clock.elapsedSeconds,
                animated: clock.animated,
                color: OriginColors.signal,
                coreRadius: 3.0,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: OriginColors.signal,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchingShimmerTitle extends StatelessWidget {
  const _MatchingShimmerTitle({required this.title, required this.clock});

  final String title;
  final OrderMatchingMotionClock clock;

  static const _style = TextStyle(
    color: Colors.white,
    fontSize: 22,
    height: 1.2,
    fontWeight: FontWeight.w900,
  );

  @override
  Widget build(BuildContext context) {
    final text = Text(title, style: _style);
    if (!clock.animated) return text;
    return AnimatedBuilder(
      animation: clock.elapsedSeconds,
      child: text,
      builder: (context, child) {
        final raw = (clock.elapsedSeconds.value % 3.2) / 3.2;
        final pos = raw < 0.20 || raw > 0.72
            ? -1.6
            : -1.4 + Curves.easeInOut.transform((raw - 0.20) / 0.52) * 2.8;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(pos - 0.45, -0.2),
            end: Alignment(pos + 0.45, 0.2),
            colors: const [
              Colors.white,
              OriginColors.accentLight,
              Colors.white,
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// 轻量化行内呼吸脉冲圆点（复用当前页面 [OrderMatchingMotionScope] 时钟）。
class OrderMatchingInlinePulseDot extends StatelessWidget {
  const OrderMatchingInlinePulseDot({
    super.key,
    this.size = 11,
    this.coreRadius = 2.6,
    this.color = OriginColors.signal,
  });

  final double size;
  final double coreRadius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final clock = OrderMatchingMotionScope.maybeOf(context);
    if (clock == null) {
      return Container(
        width: coreRadius * 2,
        height: coreRadius * 2,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: OrderMatchingPulsePainter(
            elapsedSeconds: clock.elapsedSeconds,
            animated: clock.animated,
            color: color,
            coreRadius: coreRadius,
          ),
        ),
      ),
    );
  }
}

/// 时间线当前节点外扩呼吸脉冲环（复用 [OrderMatchingMotionScope] 时钟）。
class OrderMatchingTimelinePulseRing extends StatelessWidget {
  const OrderMatchingTimelinePulseRing({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = OrderMatchingMotionScope.maybeOf(context);
    if (clock == null || !clock.animated) return child;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          left: -7,
          right: -7,
          top: -7,
          bottom: -7,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: OrderMatchingPulsePainter(
                elapsedSeconds: clock.elapsedSeconds,
                animated: true,
                color: OriginColors.signal,
                coreRadius: 10.0,
                ringOnly: true,
                periodSeconds: 1.9,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 带轻盈流光掠过的「当前」步骤标签包装器（复用 [OrderMatchingMotionScope] 时钟）。
class OrderMatchingGlintSurface extends StatelessWidget {
  const OrderMatchingGlintSurface({
    super.key,
    required this.borderRadius,
    required this.child,
  });

  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = OrderMatchingMotionScope.maybeOf(context);
    if (clock == null || !clock.animated) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: clock.elapsedSeconds,
                builder: (context, _) {
                  final phase = (clock.elapsedSeconds.value % 2.6) / 2.6;
                  if (phase < 0.35 || phase > 0.78) {
                    return const SizedBox.shrink();
                  }
                  final u = (phase - 0.35) / 0.43;
                  final pos = -1.6 + Curves.easeInOut.transform(u) * 3.2;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(pos - 0.55, -0.4),
                        end: Alignment(pos + 0.55, 0.4),
                        colors: [
                          Colors.transparent,
                          Colors.white.withValues(alpha: 0.36),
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
    );
  }
}
