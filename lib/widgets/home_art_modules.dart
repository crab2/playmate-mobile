import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import 'ranking_art_widgets.dart';

export 'home_ranking_dual_row.dart';

/// 首页顶部广告 Banner 轮播模块（使用定制电竞/黑金美术底图）。
class HomePromoBannerCarousel extends StatefulWidget {
  const HomePromoBannerCarousel({
    super.key,
    required this.ads,
    required this.onTapAd,
    this.height = 146,
  });

  final List<HomePromoAd> ads;
  final ValueChanged<HomePromoAd> onTapAd;
  final double height;

  @override
  State<HomePromoBannerCarousel> createState() =>
      _HomePromoBannerCarouselState();
}

class _HomePromoBannerCarouselState extends State<HomePromoBannerCarousel> {
  late final PageController _controller;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    if (index == _currentIndex || !_controller.hasClients) return;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ads.isEmpty) return const SizedBox.shrink();
    final activeAd = widget.ads[_currentIndex.clamp(0, widget.ads.length - 1)];

    return Container(
      key: const Key('home-promo-banner-module'),
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: activeAd.accentColor.withValues(alpha: .42),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: activeAd.accentColor.withValues(alpha: .16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              key: const Key('home-promo-banner-pageview'),
              controller: _controller,
              itemCount: widget.ads.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final ad = widget.ads[index];
                return _PromoBannerSlide(
                  ad: ad,
                  index: index,
                  onTap: () => widget.onTapAd(ad),
                );
              },
            ),
            if (widget.ads.length > 1)
              Positioned(
                right: 12,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xB8070B10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.ads.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        GestureDetector(
                          key: Key('home-promo-dot-$i'),
                          onTap: () => _jumpTo(i),
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: i == _currentIndex ? 16 : 6,
                            height: 5,
                            decoration: BoxDecoration(
                              color: i == _currentIndex
                                  ? activeAd.accentColor
                                  : Colors.white.withValues(alpha: .35),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PromoBannerSlide extends StatelessWidget {
  const _PromoBannerSlide({
    required this.ad,
    required this.index,
    required this.onTap,
  });

  final HomePromoAd ad;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('home-promo-slide-$index'),
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ArtBackdropLayer(
              asset: ad.artAsset,
              fallbackColors: [
                const Color(0xFF0A0F18),
                ad.secondaryColor.withValues(alpha: .36),
                const Color(0xFF070B10),
              ],
              scrimColors: const [
                Color(0xEE070B10),
                Color(0xC8070B10),
                Color(0x38070B10),
              ],
              scrimStops: const [0, .54, 1],
              alignment: Alignment.centerRight,
              imageOpacity: 0.94,
            ),
            CustomPaint(
              painter: TacticalStageOverlayPainter(
                primaryGlow: ad.accentColor,
                secondaryGlow: ad.secondaryColor,
                diamondLattice: index == 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ad.accentColor.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: ad.accentColor.withValues(alpha: .65),
                          ),
                        ),
                        child: Text(
                          ad.tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ad.accentColor,
                            fontSize: 10,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x99070B10),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .16),
                          ),
                        ),
                        child: const Text(
                          '精选活动',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.72,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ad.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ad.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFD2DDD9),
                            fontSize: 11.5,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: ad.accentColor,
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: [
                        BoxShadow(
                          color: ad.accentColor.withValues(alpha: .32),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ad.ctaLabel,
                          style: const TextStyle(
                            color: OriginColors.bgDeep,
                            fontSize: 11,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: OriginColors.bgDeep,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
