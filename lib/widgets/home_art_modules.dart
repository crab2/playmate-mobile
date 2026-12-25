import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/ranking/ranking_models.dart';
import 'discovery_interactions.dart';

export 'home_ranking_dual_row.dart';

/// 首页顶部活动主推 Banner 轮播模块（扁平无描边无投影电竞海报风格）：
/// - 全幅高饱和度 3D 电竞海报底图 + 背景巨幅英文水印 + 取景角标大字标题；
/// - 模块无外描边、无投影阴影，底部居中极简分页指示点。
class HomePromoBannerCarousel extends StatefulWidget {
  const HomePromoBannerCarousel({
    super.key,
    required this.ads,
    required this.onTapAd,
    this.height = 126,
    this.autoPlayActive = false,
    this.autoPlayInterval = const Duration(milliseconds: 5500),
  });

  final List<HomePromoAd> ads;
  final ValueChanged<HomePromoAd> onTapAd;
  final double height;
  final bool autoPlayActive;
  final Duration autoPlayInterval;

  @override
  State<HomePromoBannerCarousel> createState() =>
      _HomePromoBannerCarouselState();
}

class _HomePromoBannerCarouselState extends State<HomePromoBannerCarousel> {
  late final PageController _controller;
  Timer? _autoPlayTimer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final ad in widget.ads) {
      if (ad.artAsset.isNotEmpty) {
        precacheImage(AssetImage(ad.artAsset), context);
      }
    }
    _syncAutoPlay();
  }

  @override
  void didUpdateWidget(covariant HomePromoBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ads.isNotEmpty && _currentIndex >= widget.ads.length) {
      _currentIndex = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
    if (oldWidget.ads.length != widget.ads.length ||
        oldWidget.autoPlayActive != widget.autoPlayActive ||
        oldWidget.autoPlayInterval != widget.autoPlayInterval) {
      _syncAutoPlay();
    }
  }

  @override
  void dispose() {
    _cancelAutoPlay();
    _controller.dispose();
    super.dispose();
  }

  void _cancelAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
  }

  void _syncAutoPlay() {
    _cancelAutoPlay();
    if (!mounted ||
        !widget.autoPlayActive ||
        widget.ads.length <= 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _autoPlayTimer = Timer.periodic(widget.autoPlayInterval, (_) {
      if (!mounted || !_controller.hasClients || widget.ads.length <= 1) return;
      final next = (_currentIndex + 1) % widget.ads.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _jumpTo(int index) {
    if (index == _currentIndex || !_controller.hasClients) return;
    _syncAutoPlay();
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ads.isEmpty) return const SizedBox.shrink();
    final safeIdx = _currentIndex.clamp(0, widget.ads.length - 1);

    return SizedBox(
      key: const Key('home-promo-banner-module'),
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: PageView.builder(
                key: const Key('home-promo-banner-pageview'),
                controller: _controller,
                itemCount: widget.ads.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                  _syncAutoPlay();
                },
                itemBuilder: (context, index) {
                  final ad = widget.ads[index];
                  return _PromoBannerPosterSlide(
                    ad: ad,
                    index: index,
                    onTap: () => widget.onTapAd(ad),
                  );
                },
              ),
            ),
            if (widget.ads.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: widget.height < 96 ? 6 : 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.ads.length; i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      GestureDetector(
                        key: Key('home-promo-dot-$i'),
                        onTap: () => _jumpTo(i),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          width: i == safeIdx ? 15 : 5,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: i == safeIdx
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PromoBannerPosterSlide extends StatelessWidget {
  const _PromoBannerPosterSlide({
    required this.ad,
    required this.index,
    required this.onTap,
  });

  final HomePromoAd ad;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (
      fallbackGradient,
      scrimColor,
      kickerColor,
      watermarkText,
    ) = switch (index % 3) {
      0 => (
        const [Color(0xFF065F46), Color(0xFF15803D), Color(0xFF65A30D)],
        const Color(0xFF053B2B),
        const Color(0xFFD9F99D),
        'ORIGIN ACE',
      ),
      1 => (
        const [Color(0xFF9A3412), Color(0xFFC2410C), Color(0xFFD97706)],
        const Color(0xFF6E2109),
        const Color(0xFFFEF08A),
        'VIP HONOR',
      ),
      _ => (
        const [Color(0xFF0F766E), Color(0xFF0284C7), Color(0xFF14B8A6)],
        const Color(0xFF0A4A5C),
        const Color(0xFF99F6E4),
        'FAST SQUAD',
      ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.maxHeight < 96;
        final compact =
            tight || constraints.maxWidth < 330 || constraints.maxHeight < 116;
        final hasNetworkImage =
            ad.imageUrl.startsWith('http://') ||
            ad.imageUrl.startsWith('https://');
        final hasLocalArt = ad.artAsset.isNotEmpty;
        final hasHeadline = ad.title.isNotEmpty;
        final hasSubtitle = ad.subtitle.isNotEmpty;
        final hasCopy = hasHeadline || hasSubtitle || ad.tag.isNotEmpty;
        final kickerParts = <String>[
          if (ad.tag.isNotEmpty) ad.tag,
          if (hasCopy && ad.ctaLabel.isNotEmpty) '${ad.ctaLabel} ›',
        ];
        final kickerText = kickerParts.join('  ·  ');
        final showTextOverlay = hasCopy;
        final rightReserve = hasLocalArt
            ? (constraints.maxWidth * 0.35).clamp(96.0, 178.0)
            : (hasNetworkImage
                  ? (constraints.maxWidth * 0.20).clamp(24.0, 88.0)
                  : (tight ? 14.0 : 18.0));

        return TactilePressScale(
          pressedScale: 0.988,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: fallbackGradient,
                  ),
                ),
              ),
              if (hasNetworkImage)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Image.network(
                      ad.imageUrl,
                      key: Key('home-promo-banner-net-$index'),
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                )
              else if (hasLocalArt)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: Image.asset(
                      ad.artAsset,
                      key: Key('home-promo-banner-art-$index'),
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              // 左侧扁平海报暗调托底，保证纯白取景框大标题高对比醒目
              if (showTextOverlay)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            scrimColor.withValues(
                              alpha: hasNetworkImage ? 0.68 : 0.54,
                            ),
                            scrimColor.withValues(
                              alpha: hasNetworkImage ? 0.36 : 0.22,
                            ),
                            scrimColor.withValues(alpha: 0.0),
                          ],
                          stops: hasNetworkImage
                              ? const [0.0, 0.64, 0.92]
                              : const [0.0, 0.54, 0.76],
                        ),
                      ),
                    ),
                  ),
                ),
              // 海报背景巨幅英文水印层（纯图无文字海报不叠加水印）
              if (showTextOverlay && !hasNetworkImage)
                Positioned(
                  left: 10,
                  top: -4,
                  right: 10,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Text(
                        watermarkText,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.10),
                          fontSize: tight ? 32 : (compact ? 38 : 46),
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: Key('home-promo-slide-$index'),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap();
                  },
                  splashColor: Colors.white.withValues(alpha: 0.10),
                  highlightColor: Colors.white.withValues(alpha: 0.05),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      tight ? 12 : (compact ? 14 : 18),
                      tight ? 6 : (compact ? 9 : 12),
                      rightReserve,
                      tight ? 13 : (compact ? 15 : 18),
                    ),
                    child: showTextOverlay
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (kickerText.isNotEmpty) ...[
                                Text(
                                  kickerText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: kickerColor,
                                    fontSize: tight
                                        ? 9.5
                                        : (compact ? 10 : 11),
                                    height: 1.12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                SizedBox(
                                  height: tight ? 2.5 : (compact ? 4.5 : 6),
                                ),
                              ],
                              if (hasHeadline)
                                Flexible(
                                  child: _BracketFramedHeadline(
                                    title: ad.title,
                                    compact: compact,
                                    tight: tight,
                                  ),
                                ),
                              if (hasSubtitle) ...[
                                SizedBox(
                                  height: tight ? 2.5 : (compact ? 4.5 : 6),
                                ),
                                Text(
                                  ad.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    fontSize: tight
                                        ? 9.0
                                        : (compact ? 9.5 : 10.5),
                                    height: 1.15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          )
                        : const SizedBox.expand(),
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

/// 赛事海报四角取景框大字标题（对标赛事海报 `[ 全民争霸赛 ]` 视觉符号，纯扁平无阴影）。
class _BracketFramedHeadline extends StatelessWidget {
  const _BracketFramedHeadline({
    required this.title,
    required this.compact,
    this.tight = false,
  });

  final String title;
  final bool compact;
  final bool tight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _CornerBracketsPainter(),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tight ? 7 : (compact ? 8 : 10),
          vertical: tight ? 2.0 : (compact ? 3.5 : 4.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: 1,
            style: TextStyle(
              color: Colors.white,
              fontSize: tight ? 14.5 : (compact ? 16.5 : 19.5),
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    const arm = 6.5;
    final w = size.width;
    final h = size.height;

    // 左上
    canvas.drawPath(
      Path()
        ..moveTo(0, arm)
        ..lineTo(0, 0)
        ..lineTo(arm, 0),
      paint,
    );
    // 右上
    canvas.drawPath(
      Path()
        ..moveTo(w - arm, 0)
        ..lineTo(w, 0)
        ..lineTo(w, arm),
      paint,
    );
    // 左下
    canvas.drawPath(
      Path()
        ..moveTo(0, h - arm)
        ..lineTo(0, h)
        ..lineTo(arm, h),
      paint,
    );
    // 右下
    canvas.drawPath(
      Path()
        ..moveTo(w - arm, h)
        ..lineTo(w, h)
        ..lineTo(w, h - arm),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) => false;
}
