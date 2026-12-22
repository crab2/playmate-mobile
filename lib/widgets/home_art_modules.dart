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
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final ad in widget.ads) {
      if (ad.artAsset.isNotEmpty) {
        precacheImage(AssetImage(ad.artAsset), context);
      }
    }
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
            PageView.builder(
              key: const Key('home-promo-banner-pageview'),
              controller: _controller,
              itemCount: widget.ads.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final ad = widget.ads[index];
                return _PromoBannerPosterSlide(
                  ad: ad,
                  index: index,
                  onTap: () => widget.onTapAd(ad),
                );
              },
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
        final rightReserve = (constraints.maxWidth * 0.35).clamp(96.0, 178.0);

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
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          scrimColor.withValues(alpha: 0.54),
                          scrimColor.withValues(alpha: 0.22),
                          scrimColor.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.54, 0.76],
                      ),
                    ),
                  ),
                ),
              ),
              // 海报背景巨幅英文水印层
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${ad.tag}  ·  ${ad.ctaLabel} ›',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: kickerColor,
                            fontSize: tight ? 9.5 : (compact ? 10 : 11),
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                        SizedBox(height: tight ? 2.5 : (compact ? 4.5 : 6)),
                        _BracketFramedHeadline(
                          title: ad.title,
                          compact: compact,
                          tight: tight,
                        ),
                        SizedBox(height: tight ? 2.5 : (compact ? 4.5 : 6)),
                        Text(
                          ad.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: tight ? 9.0 : (compact ? 9.5 : 10.5),
                            height: 1.15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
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
