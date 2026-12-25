import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'home_service_cover_card.dart';

/// 筛选首页「推荐服务」展示序列：优先展示标记为 [ClubService.featured] 的服务，
/// 再按原序补齐，最多返回 [maxCount] 项以避免底部分页指示点过密。
List<ClubService> selectRecommendedServices(
  List<ClubService> services, {
  int maxCount = 8,
}) {
  if (services.isEmpty || maxCount <= 0) return const [];
  final featured = <ClubService>[];
  final others = <ClubService>[];
  for (final service in services) {
    if (service.featured) {
      featured.add(service);
    } else {
      others.add(service);
    }
  }
  return [...featured, ...others].take(maxCount).toList(growable: false);
}

/// 首页「推荐服务」紧凑型层叠居中轮播（Coverflow Carousel）：
/// - 中间主卡居中放大高亮，左右相邻服务卡缩放并轻微叠压在主卡两侧露边；
/// - 底部展示动态分页圆点，支持点击圆点、点击侧卡与左右手势滑动切换；
/// - 默认每 4.2 秒轻柔自动切换至下一项，手势交互或离开首屏时自动暂停。
class HomeServiceCoverCarousel extends StatefulWidget {
  const HomeServiceCoverCarousel({
    super.key,
    required this.services,
    required this.currencyName,
    required this.onTapService,
    this.cardHeight = 152,
    this.dotsGap,
    this.compact = false,
    this.autoPlayActive = true,
    this.autoPlayInterval = const Duration(milliseconds: 4200),
  });

  final List<ClubService> services;
  final String currencyName;
  final ValueChanged<ClubService> onTapService;
  final double cardHeight;
  final double? dotsGap;
  final bool compact;
  final bool autoPlayActive;
  final Duration autoPlayInterval;

  @override
  State<HomeServiceCoverCarousel> createState() =>
      _HomeServiceCoverCarouselState();
}

class _HomeServiceCoverCarouselState extends State<HomeServiceCoverCarousel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settleController;
  late List<ClubService> _items;

  double _virtualPage = 0.0;
  double _animStartPage = 0.0;
  double _animTargetPage = 0.0;
  bool _isDragging = false;
  Timer? _autoPlayTimer;

  int get _activeIndex {
    if (_items.isEmpty) return 0;
    return _normalizeIndex(_virtualPage.round(), _items.length);
  }

  @override
  void initState() {
    super.initState();
    _items = selectRecommendedServices(widget.services);
    _settleController =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 360),
          )
          ..addListener(() {
            final t = Curves.easeOutCubic.transform(_settleController.value);
            setState(() {
              _virtualPage =
                  _animStartPage + (_animTargetPage - _animStartPage) * t;
            });
          })
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              _virtualPage = _normalizePage(_animTargetPage, _items.length);
              _scheduleAutoPlay();
            }
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleAutoPlay();
  }

  @override
  void didUpdateWidget(covariant HomeServiceCoverCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextItems = selectRecommendedServices(widget.services);
    final listChanged = !_sameServiceIds(_items, nextItems);
    if (listChanged) {
      _items = nextItems;
      _settleController.stop();
      _virtualPage = _items.isEmpty
          ? 0.0
          : _normalizeIndex(_virtualPage.round(), _items.length).toDouble();
    }
    if (listChanged ||
        oldWidget.autoPlayActive != widget.autoPlayActive ||
        oldWidget.autoPlayInterval != widget.autoPlayInterval) {
      _scheduleAutoPlay();
    }
  }

  @override
  void dispose() {
    _cancelAutoPlay();
    _settleController.dispose();
    super.dispose();
  }

  bool _sameServiceIds(List<ClubService> a, List<ClubService> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  int _normalizeIndex(int index, int count) {
    if (count <= 0) return 0;
    return ((index % count) + count) % count;
  }

  double _normalizePage(double page, int count) {
    if (count <= 0) return 0.0;
    if (count < 3) return page.clamp(0.0, (count - 1).toDouble());
    final mod = page % count;
    return mod < 0 ? mod + count : mod;
  }

  double _signedDelta(int index, double page, int count) {
    if (count < 3) return index - page;
    var diff = (index - page) % count;
    if (diff < 0) diff += count;
    if (diff > count / 2) diff -= count;
    return diff;
  }

  void _cancelAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
  }

  void _scheduleAutoPlay() {
    _cancelAutoPlay();
    if (!mounted ||
        !widget.autoPlayActive ||
        _isDragging ||
        _items.length < 2 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _autoPlayTimer = Timer(widget.autoPlayInterval, _advanceAutoPlay);
  }

  void _advanceAutoPlay() {
    if (!mounted || !widget.autoPlayActive || _isDragging || _items.length < 2) {
      return;
    }
    if (_items.length == 2) {
      final next = _activeIndex == 0 ? 1 : 0;
      _animateToTarget(next.toDouble());
      return;
    }
    _animateToTarget(_virtualPage.roundToDouble() + 1.0);
  }

  void _animateToTarget(double targetPage, {bool haptic = false}) {
    if (_items.length < 2) return;
    _cancelAutoPlay();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (haptic) HapticFeedback.selectionClick();
    if (disableAnimations) {
      _settleController.stop();
      setState(() {
        _virtualPage = _normalizePage(targetPage, _items.length);
      });
      _scheduleAutoPlay();
      return;
    }
    _animStartPage = _virtualPage;
    _animTargetPage = targetPage;
    _settleController.forward(from: 0);
  }

  void _jumpToIndex(int index) {
    if (_items.length < 2) return;
    if (_items.length < 3) {
      _animateToTarget(index.toDouble(), haptic: true);
      return;
    }
    final delta = _signedDelta(index, _virtualPage, _items.length);
    if (delta.abs() < 0.001) return;
    _animateToTarget(_virtualPage + delta, haptic: true);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_items.length < 2) return;
    _isDragging = true;
    _cancelAutoPlay();
    _settleController.stop();
  }

  void _handleDragUpdate(DragUpdateDetails details, double dragSpan) {
    if (_items.length < 2 || dragSpan <= 0) return;
    final next = _virtualPage - details.delta.dx / dragSpan;
    setState(() {
      _virtualPage = _items.length < 3
          ? next.clamp(-0.22, (_items.length - 1) + 0.22)
          : next;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_items.length < 2) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0.0;
    double target = _virtualPage.roundToDouble();
    if (velocity < -240) {
      target = _virtualPage.floorToDouble() + 1.0;
    } else if (velocity > 240) {
      target = _virtualPage.ceilToDouble() - 1.0;
    }
    if (_items.length < 3) {
      target = target.clamp(0.0, (_items.length - 1).toDouble());
    }
    _animateToTarget(target, haptic: target.round() != _activeIndex);
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    final target = _items.length < 3
        ? _virtualPage.roundToDouble().clamp(
            0.0,
            (_items.length - 1).toDouble(),
          )
        : _virtualPage.roundToDouble();
    _animateToTarget(target);
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return SizedBox(
        key: const Key('home-services-empty'),
        height: widget.cardHeight,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 24,
                color: OriginColors.muted,
              ),
              SizedBox(height: 8),
              Text(
                '暂无推荐服务',
                style: TextStyle(color: OriginColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final active = _activeIndex;
    return Column(
      key: const Key('home-service-carousel'),
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 358.0;
            final centerWidth = _items.length == 1
                ? math.min(totalWidth, 320.0)
                : (totalWidth * 0.72).clamp(200.0, 282.0);
            const sideScale = 0.83;
            final sideShift = math.max(
              0.0,
              (totalWidth - centerWidth * sideScale) / 2,
            );
            final dragSpan = math.max(120.0, centerWidth * 0.72);

            final entries = <({int index, double delta})>[];
            for (var i = 0; i < _items.length; i++) {
              final delta = _signedDelta(i, _virtualPage, _items.length);
              if (delta.abs() <= 1.65) {
                entries.add((index: i, delta: delta));
              }
            }
            // 由远及近排序绘制，确保居中主卡始终叠压在左右副卡最前方
            entries.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));

            Widget stage = SizedBox(
              key: const Key('home-service-carousel-stage'),
              width: totalWidth,
              height: widget.cardHeight,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  for (final entry in entries)
                    _buildCardLayer(
                      index: entry.index,
                      delta: entry.delta,
                      centerWidth: centerWidth,
                      sideScale: sideScale,
                      sideShift: sideShift,
                    ),
                ],
              ),
            );

            if (_items.length >= 2) {
              stage = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: _handleDragStart,
                onHorizontalDragUpdate: (d) => _handleDragUpdate(d, dragSpan),
                onHorizontalDragEnd: _handleDragEnd,
                onHorizontalDragCancel: _handleDragCancel,
                child: stage,
              );
            }
            return stage;
          },
        ),
        if (_items.length > 1) ...[
          SizedBox(height: widget.dotsGap ?? (widget.compact ? 5 : 6)),
          _CarouselDotsIndicator(
            count: _items.length,
            activeIndex: active,
            onSelect: _jumpToIndex,
          ),
        ],
      ],
    );
  }

  Widget _buildCardLayer({
    required int index,
    required double delta,
    required double centerWidth,
    required double sideScale,
    required double sideShift,
  }) {
    final service = _items[index];
    final absDelta = delta.abs();
    final focusT = (1.0 - absDelta).clamp(0.0, 1.0);
    final scale = absDelta <= 1.0
        ? 1.0 - (1.0 - sideScale) * absDelta
        : (sideScale - (absDelta - 1.0) * 0.16).clamp(0.66, sideScale);
    final translateX = delta.clamp(-1.25, 1.25) * sideShift;
    final opacity = absDelta <= 1.0
        ? 1.0 - absDelta * 0.08
        : (0.92 - (absDelta - 1.0) * 1.65).clamp(0.0, 0.92);

    if (opacity <= 0.01) return const SizedBox.shrink();

    final isCentered = absDelta < 0.35;
    return Transform.translate(
      offset: Offset(translateX, 0),
      child: Transform.scale(
        scale: scale,
        child: Opacity(
          opacity: opacity,
          child: SizedBox(
            width: centerWidth,
            height: widget.cardHeight,
            child: HomeServiceCoverCard(
              cardKey: Key(
                isCentered
                    ? 'home-service-card-active-${service.id}'
                    : 'home-service-card-${service.id}',
              ),
              service: service,
              currencyName: widget.currencyName,
              focusT: focusT,
              compact: widget.compact,
              onTap: () {
                if (isCentered) {
                  widget.onTapService(service);
                } else {
                  _jumpToIndex(index);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CarouselDotsIndicator extends StatelessWidget {
  const _CarouselDotsIndicator({
    required this.count,
    required this.activeIndex,
    required this.onSelect,
  });

  final int count;
  final int activeIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            GestureDetector(
              key: Key('home-service-dot-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: i == activeIndex ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i == activeIndex
                        ? const Color(0xFF1C1C1E)
                        : const Color(0xFFC7C7CC),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
