import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'black_hole_refresh.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';
import 'service_consult_button.dart';
import 'twitch_discovery_ui.dart';

/// 找陪玩列表与滑卡布局外壳：
/// - 在滑卡模式（[fullScreenDeck] 为 `true`）下锁定当前视口高度，让标题、筛选条、3D 滑卡舞台与底栏操作区完整呈现在一整屏内；
/// - 在清单或空/加载态下将顶部标题与筛选项固定在视口上方，下方列表区域独立滚动并保留黑洞下拉刷新手势体验。
class DiscoveryDeckViewportShell extends StatelessWidget {
  const DiscoveryDeckViewportShell({
    super.key,
    required this.scrollKey,
    required this.scrollController,
    required this.onRefresh,
    required this.fullScreenDeck,
    required this.header,
    required this.deck,
    required this.bodySlivers,
    this.refreshAccentColor = BlackHoleRefreshTones.supportAccent,
    this.refreshSecondaryColor = BlackHoleRefreshTones.supportSecondary,
  });

  final Key scrollKey;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final bool fullScreenDeck;
  final Widget header;
  final Widget deck;
  final List<Widget> bodySlivers;
  final Color refreshAccentColor;
  final Color refreshSecondaryColor;

  @override
  Widget build(BuildContext context) {
    if (!fullScreenDeck) {
      return BlackHolePullToRefresh(
        accentColor: refreshAccentColor,
        secondaryColor: refreshSecondaryColor,
        onRefresh: onRefresh,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: header,
            ),
            Expanded(
              child: CustomScrollView(
                key: scrollKey,
                controller: scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                slivers: bodySlivers,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, viewport) {
        final deckFrameHeight = viewport.maxHeight.isFinite
            ? math.max(viewport.maxHeight, 480.0)
            : 620.0;

        return BlackHolePullToRefresh(
          accentColor: refreshAccentColor,
          secondaryColor: refreshSecondaryColor,
          onRefresh: onRefresh,
          child: CustomScrollView(
            key: scrollKey,
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: deckFrameHeight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: header,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                          child: deck,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 找陪玩服务子模块的列表与 3D 滑卡舞台切换胶囊按钮。
class DiscoveryViewModeToggle extends StatelessWidget {
  const DiscoveryViewModeToggle({
    super.key,
    this.toggleKey,
    required this.galleryMode,
    required this.accentColor,
    required this.onToggle,
  });

  final Key? toggleKey;
  final bool galleryMode;
  final Color accentColor;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    Widget segment({
      required IconData icon,
      required String label,
      required bool active,
    }) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: active ? OriginColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: active ? Border.all(color: OriginColors.border) : null,
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x140F172A),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: active ? accentColor : OriginColors.muted,
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                color: active ? OriginColors.text : OriginColors.muted,
                fontSize: 11,
                fontWeight: active ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return TactilePressScale(
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: toggleKey,
          onTap: () {
            HapticFeedback.selectionClick();
            onToggle();
          },
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: TwitchDiscoveryColors.deckSurface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: OriginColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                segment(
                  icon: Icons.view_list_rounded,
                  label: '列表',
                  active: !galleryMode,
                ),
                segment(
                  icon: Icons.view_carousel_rounded,
                  label: '滑卡',
                  active: galleryMode,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 服务子模块的 3D 横向层叠滑卡舞台（参考首页服务层叠轮播交互）。
class ServiceSpotlightDeck extends StatefulWidget {
  const ServiceSpotlightDeck({
    super.key,
    required this.services,
    required this.currencyName,
    required this.onOpenService,
    this.hasMore = false,
    this.loadingMore = false,
    this.loadMoreError,
    this.onLoadMore,
  });

  final List<ClubService> services;
  final String currencyName;
  final ValueChanged<ClubService> onOpenService;
  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreError;
  final VoidCallback? onLoadMore;

  @override
  State<ServiceSpotlightDeck> createState() => _ServiceSpotlightDeckState();
}

class _ServiceSpotlightDeckState extends State<ServiceSpotlightDeck> {
  int _activeIndex = 0;

  @override
  void didUpdateWidget(covariant ServiceSpotlightDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIndex >= widget.services.length) {
      _activeIndex = 0;
    }
  }

  void _onActiveChanged(int index) {
    setState(() => _activeIndex = index);
    if (widget.hasMore &&
        !widget.loadingMore &&
        widget.loadMoreError == null &&
        index >= widget.services.length - 2) {
      widget.onLoadMore?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.services.isEmpty) return const SizedBox.shrink();
    final safeIndex = _activeIndex.clamp(0, widget.services.length - 1);
    final activeService = widget.services[safeIndex];
    final showIndicator =
        widget.services.length > 1 ||
        widget.loadingMore ||
        widget.loadMoreError != null;

    final actionBar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OriginColors.border),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TactilePressScale(
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: OriginColors.raised,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: OriginColors.border),
                ),
                child: ServiceConsultButton(
                  compact: true,
                  intent: {'scene': 1, 'productId': activeService.id},
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TactilePressScale(
              hapticOnPress: true,
              child: SizedBox(
                height: 40,
                child: FilledButton(
                  onPressed: () => widget.onOpenService(activeService),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(44, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '立即下单',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 15),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.maxHeight.isFinite) {
          return Column(
            key: const Key('services-spotlight-deck'),
            mainAxisSize: MainAxisSize.min,
            children: [
              _OrbitalDeckStage(
                itemCount: widget.services.length,
                initialIndex: safeIndex,
                height: 292,
                cardWidthFraction: 0.72,
                maxCardWidth: 280,
                accentColor: TwitchDiscoveryColors.serviceLime,
                loadingMore: widget.loadingMore,
                loadMoreError: widget.loadMoreError,
                onLoadMore: widget.onLoadMore,
                onActiveChanged: _onActiveChanged,
                itemBuilder: (context, index, focusT, isCentered, focusThis) =>
                    _ServiceSpotlightCard(
                      service: widget.services[index],
                      currencyName: widget.currencyName,
                      focusT: focusT,
                      onTap: () {
                        if (isCentered) {
                          widget.onOpenService(widget.services[index]);
                        } else {
                          focusThis();
                        }
                      },
                    ),
              ),
              const SizedBox(height: 10),
              actionBar,
            ],
          );
        }

        return Column(
          key: const Key('services-spotlight-deck'),
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, stageConstraints) {
                  final indicatorAllowance = showIndicator ? 24.0 : 0.0;
                  final stageHeight = math.min(
                    336.0,
                    math.max(0.0, stageConstraints.maxHeight - indicatorAllowance),
                  );
                  return Center(
                    child: _OrbitalDeckStage(
                      itemCount: widget.services.length,
                      initialIndex: safeIndex,
                      height: stageHeight,
                      cardWidthFraction: 0.72,
                      maxCardWidth: 280,
                      accentColor: TwitchDiscoveryColors.serviceLime,
                      loadingMore: widget.loadingMore,
                      loadMoreError: widget.loadMoreError,
                      onLoadMore: widget.onLoadMore,
                      onActiveChanged: _onActiveChanged,
                      itemBuilder:
                          (context, index, focusT, isCentered, focusThis) =>
                              _ServiceSpotlightCard(
                                service: widget.services[index],
                                currencyName: widget.currencyName,
                                focusT: focusT,
                                onTap: () {
                                  if (isCentered) {
                                    widget.onOpenService(
                                      widget.services[index],
                                    );
                                  } else {
                                    focusThis();
                                  }
                                },
                              ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            actionBar,
          ],
        );
      },
    );
  }
}

class _OrbitalDeckStage extends StatefulWidget {
  const _OrbitalDeckStage({
    required this.itemCount,
    required this.initialIndex,
    required this.height,
    required this.cardWidthFraction,
    required this.maxCardWidth,
    required this.accentColor,
    required this.onActiveChanged,
    required this.itemBuilder,
    this.loadingMore = false,
    this.loadMoreError,
    this.onLoadMore,
  });

  final int itemCount;
  final int initialIndex;
  final double height;
  final double cardWidthFraction;
  final double maxCardWidth;
  final Color accentColor;
  final ValueChanged<int> onActiveChanged;
  final bool loadingMore;
  final String? loadMoreError;
  final VoidCallback? onLoadMore;
  final Widget Function(
    BuildContext context,
    int index,
    double focusT,
    bool isCentered,
    VoidCallback focusThis,
  )
  itemBuilder;

  @override
  State<_OrbitalDeckStage> createState() => _OrbitalDeckStageState();
}

class _OrbitalDeckStageState extends State<_OrbitalDeckStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settleController;
  double _virtualPage = 0.0;
  double _animStart = 0.0;
  double _animTarget = 0.0;
  int _lastNotified = 0;

  @override
  void initState() {
    super.initState();
    _virtualPage = widget.initialIndex.toDouble();
    _lastNotified = widget.initialIndex;
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(() {
        final t = Curves.easeOutCubic.transform(_settleController.value);
        setState(() {
          _virtualPage = _animStart + (_animTarget - _animStart) * t;
        });
        _syncActive();
      });
  }

  @override
  void didUpdateWidget(covariant _OrbitalDeckStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      _settleController.stop();
      final next = widget.itemCount <= 0
          ? 0
          : _virtualPage.round().clamp(0, widget.itemCount - 1);
      _virtualPage = next.toDouble();
      _lastNotified = next;
    }
  }

  @override
  void dispose() {
    _settleController.dispose();
    super.dispose();
  }

  void _syncActive() {
    if (widget.itemCount <= 0) return;
    final next = _virtualPage.round().clamp(0, widget.itemCount - 1);
    if (next != _lastNotified) {
      _lastNotified = next;
      widget.onActiveChanged(next);
    }
  }

  void _animateTo(int targetIndex, {bool haptic = true}) {
    if (widget.itemCount <= 0) return;
    final clamped = targetIndex.clamp(0, widget.itemCount - 1);
    if (haptic && clamped != _lastNotified) {
      HapticFeedback.selectionClick();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _settleController.stop();
      setState(() => _virtualPage = clamped.toDouble());
      _syncActive();
      return;
    }
    _animStart = _virtualPage;
    _animTarget = clamped.toDouble();
    _settleController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = widget.itemCount <= 0
        ? 0
        : _virtualPage.round().clamp(0, widget.itemCount - 1);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 358.0;
            final cardWidth = (totalWidth * widget.cardWidthFraction).clamp(
              186.0,
              widget.maxCardWidth,
            );
            const sideScale = 0.84;
            final sideOffset = cardWidth * 0.62;
            final dragSpan = math.max(120.0, cardWidth * 0.78);

            final entries = <({int index, double delta})>[];
            for (var i = 0; i < widget.itemCount; i++) {
              final delta = i - _virtualPage;
              if (delta.abs() <= 1.7) {
                entries.add((index: i, delta: delta));
              }
            }
            entries.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: widget.itemCount > 1
                  ? (_) => _settleController.stop()
                  : null,
              onHorizontalDragUpdate: widget.itemCount > 1
                  ? (d) {
                      final next = (_virtualPage - d.delta.dx / dragSpan).clamp(
                        -0.25,
                        (widget.itemCount - 1) + 0.25,
                      );
                      setState(() => _virtualPage = next);
                      _syncActive();
                    }
                  : null,
              onHorizontalDragEnd: widget.itemCount > 1
                  ? (d) {
                      final v = d.primaryVelocity ?? 0.0;
                      var target = _virtualPage.round();
                      if (v < -240) {
                        target = _virtualPage.floor() + 1;
                      } else if (v > 240) {
                        target = _virtualPage.ceil() - 1;
                      }
                      _animateTo(target);
                    }
                  : null,
              onHorizontalDragCancel: widget.itemCount > 1
                  ? () => _animateTo(_virtualPage.round(), haptic: false)
                  : null,
              child: SizedBox(
                width: totalWidth,
                height: widget.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    for (final entry in entries)
                      Builder(
                        builder: (context) {
                          final absDelta = entry.delta.abs();
                          final focusT = (1.0 - absDelta).clamp(0.0, 1.0);
                          final scale = (1.0 - (1.0 - sideScale) * absDelta)
                              .clamp(0.70, 1.0);
                          final opacity = (1.0 - absDelta * 0.28).clamp(
                            0.45,
                            1.0,
                          );
                          final tx = entry.delta * sideOffset;
                          final tilt = disableAnimations
                              ? 0.0
                              : -entry.delta * 0.12;
                          final matrix = Matrix4.identity()
                            ..setEntry(3, 2, 0.0014)
                            ..rotateY(tilt);

                          return Transform.translate(
                            offset: Offset(tx, absDelta * 8.0),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: matrix,
                              child: Transform.scale(
                                scale: scale,
                                child: Opacity(
                                  opacity: opacity,
                                  child: SizedBox(
                                    width: cardWidth,
                                    height: widget.height,
                                    child: widget.itemBuilder(
                                      context,
                                      entry.index,
                                      focusT,
                                      absDelta < 0.35,
                                      () => _animateTo(entry.index),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        if (widget.itemCount > 1 ||
            widget.loadingMore ||
            widget.loadMoreError != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.itemCount > 1) ...[
                  for (var i = 0; i < math.min(widget.itemCount, 7); i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    GestureDetector(
                      onTap: () => _animateTo(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == activeIndex ? 16 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i == activeIndex
                              ? widget.accentColor
                              : OriginColors.borderInput,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                ],
                Text(
                  '${activeIndex + 1} / ${widget.itemCount}',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (widget.loadingMore) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: widget.accentColor,
                    ),
                  ),
                ] else if (widget.loadMoreError != null &&
                    widget.onLoadMore != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: widget.onLoadMore,
                    child: Text(
                      '重试加载',
                      style: TextStyle(
                        color: widget.accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ServiceSpotlightCard extends StatelessWidget {
  const _ServiceSpotlightCard({
    required this.service,
    required this.currencyName,
    required this.focusT,
    required this.onTap,
  });

  final ClubService service;
  final String currencyName;
  final double focusT;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = focusT.clamp(0.0, 1.0);
    final borderColor = Color.lerp(
      OriginColors.border,
      TwitchDiscoveryColors.serviceLime.withValues(alpha: .42),
      t,
    )!;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.0 + t * 0.25),
        boxShadow: const [
          BoxShadow(
            color: Color(0x220F172A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: LayoutBuilder(
              builder: (context, cardConstraints) {
                final compactCard = cardConstraints.maxHeight < 228;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0xFF1A2232)),
                    OriginMedia(
                      url: service.coverUrl,
                      asset: service.coverAsset,
                      fit: BoxFit.cover,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x14111827),
                            Color(0x4D111827),
                            Color(0xD9111827),
                          ],
                          stops: [0.0, 0.48, 1.0],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(compactCard ? 10 : 13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              if (service.featured)
                                const TwitchLiveBadge(
                                  label: '热门首选',
                                  background: OriginColors.signal,
                                  foreground: OriginColors.ink,
                                )
                              else
                                TwitchFrostedStatPill(label: service.game),
                              const Spacer(),
                              TwitchFrostedStatPill(
                                icon: Icons.local_fire_department_rounded,
                                iconColor: OriginColors.signal,
                                label: '已售 ${service.soldCount ?? '—'}',
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compactCard ? 8 : 9,
                                  vertical: compactCard ? 2.5 : 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC111827),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: OriginColors.signal.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '${service.game} · ${service.category}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: OriginColors.signal,
                                    fontSize: compactCard ? 9.5 : 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              SizedBox(height: compactCard ? 5 : 7),
                              Text(
                                service.name,
                                maxLines: compactCard ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compactCard ? 15.5 : 18,
                                  height: 1.2,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              SizedBox(height: compactCard ? 3 : 5),
                              Text(
                                service.shortDescription,
                                maxLines: compactCard ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .86),
                                  fontSize: compactCard ? 11 : 12,
                                  height: 1.32,
                                ),
                              ),
                              SizedBox(height: compactCard ? 5 : 9),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${service.startingPrice} $currencyName起',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: OriginColors.signal,
                                        fontSize: compactCard ? 15 : 17,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (t > 0.4) ...[
                                    const SizedBox(width: 6),
                                    Opacity(
                                      opacity: ((t - 0.4) / 0.6).clamp(
                                        0.0,
                                        1.0,
                                      ),
                                      child: const Text(
                                        '详情 →',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
