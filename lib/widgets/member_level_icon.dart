import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../features/wallet/member_level_visual.dart';

/// PC 端 3D 金属立体会员等级 V 盾 Logo 图标，1:1 复刻 `MemberLevelIcon.tsx`。
class MemberLevelIcon extends StatefulWidget {
  const MemberLevelIcon({
    super.key,
    this.badgeColor,
    this.levelCode,
    this.levelRank,
    this.tierIndex,
    this.paidLevelCount,
    this.isMaxLevel = false,
    this.palette,
    this.size = 20,
    this.ornament,
    this.shimmer,
    this.decorative = true,
    this.semanticLabel,
  });

  final String? badgeColor;
  final int? levelCode;
  final int? levelRank;
  final int? tierIndex;
  final int? paidLevelCount;
  final bool isMaxLevel;
  final MemberMetallicPalette? palette;
  final double size;
  final int? ornament;
  final bool? shimmer;
  final bool decorative;
  final String? semanticLabel;

  @override
  State<MemberLevelIcon> createState() => _MemberLevelIconState();
}

class _MemberLevelIconState extends State<MemberLevelIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  int get _effectiveOrnament => resolveMemberOrnament(
    levelCode: widget.levelCode,
    levelRank: widget.levelRank,
    badgeColor: widget.palette?.baseHex ?? widget.badgeColor,
    tierIndex: widget.tierIndex,
    paidLevelCount: widget.paidLevelCount,
    isMaxLevel: widget.isMaxLevel,
    size: widget.size,
    override: widget.ornament,
  );

  bool _shouldShimmer(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return false;
    return widget.shimmer ?? (widget.size >= 36 && _effectiveOrnament >= 3);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant MemberLevelIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncController();
  }

  void _syncController() {
    final active = _shouldShimmer(context);
    if (active && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3800),
      )..repeat();
    } else if (!active && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette =
        widget.palette ??
        deriveMemberMetallicPalette(widget.badgeColor, widget.levelCode);
    final ornament = _effectiveOrnament;
    final compact = widget.size <= 18;
    final paintBox = CustomPaint(
      size: Size.square(widget.size),
      painter: _MemberLevelIconPainter(
        palette: palette,
        ornament: ornament,
        compact: compact,
        shimmerAnimation: _controller,
      ),
    );
    if (widget.decorative) {
      return ExcludeSemantics(child: paintBox);
    }
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? '会员等级图标',
      child: paintBox,
    );
  }
}

class _MemberLevelIconPainter extends CustomPainter {
  _MemberLevelIconPainter({
    required this.palette,
    required this.ornament,
    required this.compact,
    this.shimmerAnimation,
  }) : super(repaint: shimmerAnimation);

  final MemberMetallicPalette palette;
  final int ornament;
  final bool compact;
  final Animation<double>? shimmerAnimation;

  static final _ringOuter = _buildRingOuter();
  static final _ringInner = _buildRingInner();
  static final _ringEvenOdd = Path()
    ..fillType = PathFillType.evenOdd
    ..addPath(_ringOuter, Offset.zero)
    ..addPath(_ringInner, Offset.zero);
  static final _ringSpine = _buildRingSpine();
  static final _topSpecularArc = _buildTopSpecularArc();
  static final _bottomBounceArc = _buildBottomBounceArc();
  static final _rightRimArc = _buildRightRimArc();
  static final _earLeft = _buildEarLeft();
  static final _earRight = _buildEarRight();
  static final _earLeftGloss = _buildEarLeftGloss();
  static final _earRightGloss = _buildEarRightGloss();
  static final _vFull = _buildVFull();
  static final _vLeftOuter = _buildVLeftOuter();
  static final _vLeftInner = _buildVLeftInner();
  static final _vRightInner = _buildVRightInner();
  static final _vRightOuter = _buildVRightOuter();
  static final _allClip = Path()
    ..fillType = PathFillType.evenOdd
    ..addPath(_ringEvenOdd, Offset.zero)
    ..addPath(_earLeft, Offset.zero)
    ..addPath(_earRight, Offset.zero)
    ..addPath(_vFull, Offset.zero);

  static Path _buildRingOuter() => Path()
    ..moveTo(64, 106.5)
    ..cubicTo(41.8, 106.5, 24.2, 89.2, 24.2, 67)
    ..cubicTo(24.2, 44.5, 39.2, 26.8, 62.5, 22.8)
    ..cubicTo(74.5, 20.8, 86.0, 20.2, 92.6, 22.6)
    ..cubicTo(98.4, 24.8, 100.2, 30.0, 99.2, 35.8)
    ..cubicTo(98.8, 38.0, 99.4, 39.8, 100.8, 42.4)
    ..cubicTo(103.4, 47.4, 104.2, 57.0, 103.8, 67)
    ..cubicTo(103.0, 89.4, 86.2, 106.5, 64, 106.5)
    ..close();

  static Path _buildRingInner() => Path()
    ..moveTo(64, 96.4)
    ..cubicTo(80.5, 96.4, 93.8, 83.4, 93.8, 67)
    ..cubicTo(93.8, 57.2, 91.4, 48.0, 85.8, 42.2)
    ..cubicTo(84.8, 41.1, 85.0, 39.8, 86.5, 38.8)
    ..cubicTo(88.8, 37.4, 89.8, 35.0, 88.2, 33.0)
    ..cubicTo(86.6, 31.0, 81.4, 30.5, 73.0, 31.5)
    ..cubicTo(50.8, 34.0, 34.2, 48.6, 34.2, 67)
    ..cubicTo(34.2, 83.4, 47.5, 96.4, 64, 96.4)
    ..close();

  static Path _buildRingSpine() => Path()
    ..moveTo(64, 101.4)
    ..cubicTo(44.6, 101.4, 29.2, 86.2, 29.2, 67)
    ..cubicTo(29.2, 46.8, 43.6, 30.6, 65.8, 27.2)
    ..cubicTo(78.2, 25.3, 89.5, 25.2, 93.2, 27.6)
    ..cubicTo(95.6, 29.2, 96.0, 32.4, 94.2, 35.6)
    ..cubicTo(92.6, 38.4, 93.8, 41.0, 96.2, 45.2)
    ..cubicTo(98.4, 51.4, 99.0, 59.2, 98.8, 67)
    ..cubicTo(98.3, 86.4, 83.4, 101.4, 64, 101.4)
    ..close();

  static Path _buildTopSpecularArc() => Path()
    ..moveTo(32.5, 55.5)
    ..cubicTo(36.2, 39.5, 51.2, 28.4, 71.2, 25.8)
    ..cubicTo(80.5, 24.6, 88.8, 24.6, 93.5, 26.8);

  static Path _buildBottomBounceArc() => Path()
    ..moveTo(41.5, 94.2)
    ..cubicTo(51.5, 101.5, 76.5, 101.8, 87.2, 93.6);

  static Path _buildRightRimArc() => Path()
    ..moveTo(95.2, 44.5)
    ..cubicTo(99.6, 52.8, 101.2, 66.2, 98.2, 78.8);

  static Path _buildEarLeft() => Path()
    ..moveTo(19.6, 50.2)
    ..cubicTo(19.6, 48.0, 17.6, 47.4, 15.8, 49.0)
    ..cubicTo(10.6, 53.6, 8.6, 60.4, 8.6, 67.6)
    ..cubicTo(8.6, 74.8, 10.6, 81.6, 15.8, 86.2)
    ..cubicTo(17.6, 87.8, 19.6, 87.2, 19.6, 85.0)
    ..close();

  static Path _buildEarRight() => Path()
    ..moveTo(108.4, 50.2)
    ..cubicTo(108.4, 48.0, 110.4, 47.4, 112.2, 49.0)
    ..cubicTo(117.4, 53.6, 119.4, 60.4, 119.4, 67.6)
    ..cubicTo(119.4, 74.8, 117.4, 81.6, 112.2, 86.2)
    ..cubicTo(110.4, 87.8, 108.4, 87.2, 108.4, 85.0)
    ..close();

  static Path _buildEarLeftGloss() => Path()
    ..moveTo(17.5, 51.2)
    ..cubicTo(12.8, 55.2, 11.2, 61.2, 11.2, 67.6)
    ..cubicTo(11.2, 74.0, 12.8, 80.0, 17.5, 84.0);

  static Path _buildEarRightGloss() => Path()
    ..moveTo(110.5, 51.2)
    ..cubicTo(115.2, 55.2, 116.8, 61.2, 116.8, 67.6)
    ..cubicTo(116.8, 74.0, 115.2, 80.0, 110.5, 84.0);

  static Path _buildVFull() => Path()
    ..moveTo(42.6, 51.2)
    ..lineTo(53.0, 51.2)
    ..lineTo(64.0, 71.2)
    ..lineTo(75.0, 51.2)
    ..lineTo(85.4, 51.2)
    ..lineTo(68.4, 83.2)
    ..cubicTo(66.6, 86.6, 61.4, 86.6, 59.6, 83.2)
    ..close();

  static Path _buildVLeftOuter() => Path()
    ..moveTo(42.6, 51.2)
    ..lineTo(47.8, 51.2)
    ..lineTo(64.0, 79.4)
    ..lineTo(61.2, 84.6)
    ..cubicTo(60.5, 84.3, 60.0, 83.8, 59.6, 83.2)
    ..close();

  static Path _buildVLeftInner() => Path()
    ..moveTo(47.8, 51.2)
    ..lineTo(53.0, 51.2)
    ..lineTo(64.0, 71.2)
    ..lineTo(64.0, 79.4)
    ..close();

  static Path _buildVRightInner() => Path()
    ..moveTo(64.0, 71.2)
    ..lineTo(75.0, 51.2)
    ..lineTo(80.2, 51.2)
    ..lineTo(64.0, 79.4)
    ..close();

  static Path _buildVRightOuter() => Path()
    ..moveTo(80.2, 51.2)
    ..lineTo(85.4, 51.2)
    ..lineTo(68.4, 83.2)
    ..cubicTo(67.6, 84.7, 65.9, 85.6, 64.0, 85.7)
    ..lineTo(64.0, 79.4)
    ..close();

  Shader _linearInBounds(
    Rect bounds,
    Alignment from,
    Alignment to,
    List<Color> colors,
    List<double> stops,
  ) {
    final p1 = Offset(
      bounds.left + bounds.width * ((from.x + 1) / 2),
      bounds.top + bounds.height * ((from.y + 1) / 2),
    );
    final p2 = Offset(
      bounds.left + bounds.width * ((to.x + 1) / 2),
      bounds.top + bounds.height * ((to.y + 1) / 2),
    );
    return ui.Gradient.linear(p1, p2, colors, stops);
  }

  Shader _boxGradient(
    Path path,
    double x1,
    double y1,
    double x2,
    double y2,
    List<Color> colors,
    List<double> stops,
  ) {
    final b = path.getBounds();
    return ui.Gradient.linear(
      Offset(b.left + b.width * x1, b.top + b.height * y1),
      Offset(b.left + b.width * x2, b.top + b.height * y2),
      colors,
      stops,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final hasCrown = !compact && ornament >= 3;
    final viewBox = hasCrown
        ? const Rect.fromLTWH(5, 5, 118, 112)
        : const Rect.fromLTWH(5, 16, 118, 100);
    final scale = math.min(
      size.width / viewBox.width,
      size.height / viewBox.height,
    );
    final dx = (size.width - viewBox.width * scale) / 2.0;
    final dy = (size.height - viewBox.height * scale) / 2.0;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    canvas.translate(-viewBox.left, -viewBox.top);

    final softBlur = compact ? null : const MaskFilter.blur(BlurStyle.normal, 1.6);
    final microBlur = compact ? null : const MaskFilter.blur(BlurStyle.normal, 0.7);

    if (!compact) {
      final glowAlpha = ornament >= 2
          ? 0.26
          : ornament == 1
          ? 0.16
          : 0.08;
      canvas.drawCircle(
        const Offset(64, 66),
        54,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(64, 66),
            54,
            [
              palette.glow.withValues(alpha: glowAlpha),
              palette.glow.withValues(alpha: 0.04),
              palette.glow.withValues(alpha: 0),
            ],
            const [0.0, 0.72, 1.0],
          ),
      );
      canvas.save();
      canvas.translate(64, 112.5);
      canvas.scale(1.0, 5.2 / 33.0);
      canvas.drawCircle(
        Offset.zero,
        33,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            33,
            [
              palette.deep.withValues(alpha: 0.42),
              palette.dark.withValues(alpha: 0.16),
              palette.deep.withValues(alpha: 0),
            ],
            const [0.0, 0.6, 1.0],
          ),
      );
      canvas.restore();

      final dropPaint = Paint()
        ..color = palette.deep.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6);
      canvas.save();
      canvas.translate(0, 3.2);
      canvas.drawPath(_ringEvenOdd, dropPaint);
      canvas.drawPath(_earLeft, dropPaint);
      canvas.drawPath(_earRight, dropPaint);
      canvas.drawPath(_vFull, dropPaint);
      canvas.restore();
    }

    // 左耳罩
    _paintEar(
      canvas,
      earPath: _earLeft,
      glossPath: _earLeftGloss,
      colors: [
        palette.specular,
        palette.dark,
        palette.highlight,
        palette.mid,
        palette.deep,
      ],
      stops: const [0.0, 0.22, 0.48, 0.76, 1.0],
      x1: 0.0,
      x2: 1.0,
      highlightCenter: const Offset(15.2, 54.2),
      highlightAngleDeg: 18,
      highlightOpacity: 0.72,
      rimX: 18.8,
      rimOpacity: 0.75,
      microBlur: microBlur,
    );

    // 右耳罩
    _paintEar(
      canvas,
      earPath: _earRight,
      glossPath: _earRightGloss,
      colors: [
        palette.highlight,
        palette.mid,
        palette.dark,
        palette.light,
        palette.deep,
      ],
      stops: const [0.0, 0.26, 0.54, 0.82, 1.0],
      x1: 1.0,
      x2: 0.0,
      highlightCenter: const Offset(112.8, 54.2),
      highlightAngleDeg: -18,
      highlightOpacity: 0.68,
      rimX: 109.2,
      rimOpacity: 0.72,
      microBlur: microBlur,
    );

    // 主圆环
    final ringMainShader = _boxGradient(
      _ringOuter,
      0.18,
      0.08,
      0.84,
      0.94,
      [
        palette.specular,
        palette.highlight,
        palette.mid,
        palette.dark,
        palette.light,
        palette.warm,
        palette.deep,
        palette.mid,
      ],
      const [0.0, 0.14, 0.30, 0.48, 0.64, 0.80, 0.92, 1.0],
    );
    canvas.drawPath(_ringEvenOdd, Paint()..shader = ringMainShader);

    canvas.save();
    canvas.clipPath(_ringEvenOdd);
    canvas.drawPath(
      _ringOuter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = palette.deep.withValues(alpha: 0.65)
        ..maskFilter = softBlur,
    );
    canvas.drawPath(
      _ringInner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..color = palette.deep.withValues(alpha: 0.72)
        ..maskFilter = softBlur,
    );
    canvas.drawPath(
      _ringSpine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.4
        ..maskFilter = softBlur
        ..shader = _boxGradient(
          _ringSpine,
          0.15,
          0.12,
          0.88,
          0.85,
          [
            palette.specular.withValues(alpha: 0.95),
            palette.highlight.withValues(alpha: 0.48),
            palette.deep.withValues(alpha: 0.34),
            palette.light.withValues(alpha: 0.52),
            palette.deep.withValues(alpha: 0.62),
          ],
          const [0.0, 0.22, 0.50, 0.76, 1.0],
        ),
    );
    canvas.drawPath(
      _topSpecularArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..maskFilter = microBlur
        ..shader = _boxGradient(
          _topSpecularArc,
          0.0,
          0.0,
          1.0,
          0.30,
          [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.95),
            palette.specular.withValues(alpha: 0.92),
            palette.highlight.withValues(alpha: 0.7),
            Colors.white.withValues(alpha: 0),
          ],
          const [0.0, 0.28, 0.58, 0.88, 1.0],
        ),
    );
    canvas.drawPath(
      _topSpecularArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.88),
    );
    canvas.drawPath(
      _bottomBounceArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..maskFilter = microBlur
        ..shader = _boxGradient(
          _bottomBounceArc,
          0.0,
          0.5,
          1.0,
          0.5,
          [
            palette.highlight.withValues(alpha: 0),
            palette.highlight.withValues(alpha: 0.88),
            palette.highlight.withValues(alpha: 0),
          ],
          const [0.0, 0.5, 1.0],
        ),
    );
    canvas.drawPath(
      _rightRimArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..maskFilter = microBlur
        ..color = palette.highlight.withValues(alpha: 0.62),
    );
    _drawRotatedOval(
      canvas,
      center: const Offset(95.5, 28.2),
      rx: 3.4,
      ry: 2.2,
      angleDeg: 34,
      paint: Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..maskFilter = microBlur,
    );
    canvas.restore();

    canvas.drawPath(
      _ringOuter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = palette.highlight.withValues(alpha: 0.72),
    );
    canvas.drawPath(
      _ringInner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = palette.specular.withValues(alpha: 0.58),
    );

    // 中央 3D 棱面 V 字
    canvas.drawPath(_vFull, Paint()..color = palette.mid);
    canvas.drawPath(
      _vLeftOuter,
      Paint()
        ..shader = _boxGradient(
          _vLeftOuter,
          0.0,
          0.0,
          1.0,
          1.0,
          [palette.dark, palette.mid, palette.highlight, palette.warm],
          const [0.0, 0.38, 0.76, 1.0],
        ),
    );
    canvas.drawPath(
      _vLeftInner,
      Paint()
        ..shader = _boxGradient(
          _vLeftInner,
          0.15,
          0.0,
          0.85,
          1.0,
          [palette.specular, palette.light, palette.warm, palette.dark],
          const [0.0, 0.30, 0.70, 1.0],
        ),
    );
    canvas.drawPath(
      _vRightInner,
      Paint()
        ..shader = _boxGradient(
          _vRightInner,
          0.85,
          0.0,
          0.15,
          1.0,
          [palette.specular, palette.highlight, palette.mid, palette.deep],
          const [0.0, 0.28, 0.68, 1.0],
        ),
    );
    canvas.drawPath(
      _vRightOuter,
      Paint()
        ..shader = _boxGradient(
          _vRightOuter,
          1.0,
          0.0,
          0.0,
          1.0,
          [palette.highlight, palette.dark, palette.light, palette.mid],
          const [0.0, 0.34, 0.72, 1.0],
        ),
    );
    canvas.drawPath(
      Path()
        ..moveTo(47.8, 51.6)
        ..lineTo(64.0, 79.4)
        ..lineTo(80.2, 51.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.specular.withValues(alpha: 0.86),
    );
    canvas.drawLine(
      const Offset(80.6, 52.0),
      const Offset(66.2, 79.2),
      Paint()
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.72)
        ..maskFilter = microBlur,
    );
    canvas.drawLine(
      const Offset(43.2, 51.6),
      const Offset(52.6, 51.6),
      Paint()
        ..strokeWidth = 1.0
        ..color = palette.specular.withValues(alpha: 0.85),
    );
    canvas.drawLine(
      const Offset(75.4, 51.6),
      const Offset(84.8, 51.6),
      Paint()
        ..strokeWidth = 1.0
        ..color = palette.specular.withValues(alpha: 0.90),
    );
    canvas.drawCircle(
      const Offset(64.0, 79.6),
      2.5,
      Paint()
        ..color = palette.specular.withValues(alpha: 0.75)
        ..maskFilter = microBlur,
    );
    canvas.drawPath(
      _vFull,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..strokeJoin = StrokeJoin.round
        ..color = palette.deep.withValues(alpha: 0.55),
    );

    // 扫光动效（大尺寸高阶且未禁动画时启用）
    if (shimmerAnimation != null) {
      final t = shimmerAnimation!.value;
      if (t >= 0.15 && t <= 0.58) {
        final localT = ((t - 0.15) / 0.43).clamp(0.0, 1.0);
        final ease = Curves.easeInOutCubic.transform(localT);
        final tx = ui.lerpDouble(-110, 135, ease)!;
        final opacity = t < 0.32
            ? ui.lerpDouble(0, 0.72, (t - 0.15) / 0.17)!
            : ui.lerpDouble(0.72, 0, (t - 0.32) / 0.26)!;
        if (opacity > 0.01) {
          canvas.save();
          canvas.clipPath(_allClip);
          canvas.translate(tx, 0);
          canvas.skew(math.tan(-24 * math.pi / 180), 0);
          const sheenRect = Rect.fromLTWH(0, 10, 38, 110);
          canvas.drawRect(
            sheenRect,
            Paint()
              ..shader = _linearInBounds(
                sheenRect,
                Alignment.centerLeft,
                Alignment.centerRight,
                [
                  Colors.white.withValues(alpha: 0),
                  Colors.white.withValues(alpha: 0.82 * opacity),
                  Colors.white.withValues(alpha: 0),
                ],
                const [0.0, 0.48, 1.0],
              ),
          );
          canvas.restore();
        }
      }
    }

    // 二阶及以上星芒装饰
    if (!compact && ornament >= 2) {
      canvas.drawCircle(
        const Offset(34.2, 36.8),
        4.6,
        Paint()
          ..color = palette.specular.withValues(alpha: 0.26)
          ..maskFilter = softBlur,
      );
      _drawFourPointStar(
        canvas,
        center: const Offset(34.2, 36.8),
        radius: 6.4,
        color: palette.specular.withValues(alpha: 0.94),
      );
      canvas.drawCircle(
        const Offset(34.2, 36.8),
        1.4,
        Paint()..color = Colors.white.withValues(alpha: 0.94),
      );
    }

    // 三阶至尊微冠与副星芒
    if (!compact && ornament >= 3) {
      _drawFourPointStar(
        canvas,
        center: const Offset(97.8, 23.5),
        radius: 3.5,
        color: palette.specular.withValues(alpha: 0.92),
      );
      final crownPath = Path()
        ..moveTo(55.2, 14.6)
        ..lineTo(59.6, 10.6)
        ..lineTo(64.0, 14.4)
        ..lineTo(68.4, 10.6)
        ..lineTo(72.8, 14.6);
      canvas.drawPath(
        crownPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = ringMainShader,
      );
      canvas.drawLine(
        const Offset(56.8, 17.2),
        const Offset(71.2, 17.2),
        Paint()
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round
          ..color = palette.highlight.withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        const Offset(64.0, 8.8),
        1.65,
        Paint()..color = palette.specular.withValues(alpha: 0.92),
      );
      canvas.drawCircle(
        const Offset(59.6, 9.8),
        1.0,
        Paint()..color = palette.highlight.withValues(alpha: 0.92),
      );
      canvas.drawCircle(
        const Offset(68.4, 9.8),
        1.0,
        Paint()..color = palette.highlight.withValues(alpha: 0.92),
      );
    }

    canvas.restore();
  }

  void _paintEar(
    Canvas canvas, {
    required Path earPath,
    required Path glossPath,
    required List<Color> colors,
    required List<double> stops,
    required double x1,
    required double x2,
    required Offset highlightCenter,
    required double highlightAngleDeg,
    required double highlightOpacity,
    required double rimX,
    required double rimOpacity,
    required MaskFilter? microBlur,
  }) {
    canvas.drawPath(
      earPath,
      Paint()
        ..shader = _boxGradient(earPath, x1, 0.08, x2, 0.92, colors, stops),
    );
    canvas.drawPath(
      glossPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..maskFilter = microBlur
        ..shader = _boxGradient(
          glossPath,
          0.5,
          0.0,
          0.5,
          1.0,
          [
            Colors.white.withValues(alpha: 0.95),
            palette.highlight.withValues(alpha: 0.4),
            palette.mid.withValues(alpha: 0),
            palette.highlight.withValues(alpha: 0.35),
          ],
          const [0.0, 0.32, 0.72, 1.0],
        ),
    );
    _drawRotatedOval(
      canvas,
      center: highlightCenter,
      rx: 2.6,
      ry: 4.4,
      angleDeg: highlightAngleDeg,
      paint: Paint()
        ..color = palette.specular.withValues(alpha: highlightOpacity)
        ..maskFilter = microBlur,
    );
    canvas.drawLine(
      Offset(rimX, 50.2),
      Offset(rimX, 85.0),
      Paint()
        ..strokeWidth = 0.9
        ..color = palette.highlight.withValues(alpha: rimOpacity),
    );
    canvas.drawPath(
      earPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = palette.deep.withValues(alpha: 0.45),
    );
  }

  void _drawRotatedOval(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required double angleDeg,
    required Paint paint,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angleDeg * math.pi / 180.0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      paint,
    );
    canvas.restore();
  }

  void _drawFourPointStar(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final c = radius * 0.0625;
    final star = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + c,
        center.dy - c,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + c,
        center.dy + c,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - c,
        center.dy + c,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - c,
        center.dy - c,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MemberLevelIconPainter oldDelegate) =>
      oldDelegate.palette.baseHex != palette.baseHex ||
      oldDelegate.ornament != ornament ||
      oldDelegate.compact != compact ||
      oldDelegate.shimmerAnimation != shimmerAnimation;
}

/// Lucide 风格矢量皇冠图标，匹配 PC 端 `会员等级` 标题与满级徽章图标。
class MemberCrownGlyph extends StatelessWidget {
  const MemberCrownGlyph({
    super.key,
    required this.color,
    this.size = 13,
    this.strokeWidth = 2.0,
  });

  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _CrownGlyphPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _CrownGlyphPainter extends CustomPainter {
  const _CrownGlyphPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final body = Path()
      ..moveTo(11.562, 3.266)
      ..cubicTo(11.797, 2.753, 12.203, 2.753, 12.438, 3.266)
      ..lineTo(15.26, 9.42)
      ..cubicTo(15.49, 9.91, 16.05, 10.05, 16.47, 9.72)
      ..lineTo(20.66, 6.42)
      ..cubicTo(21.11, 6.07, 21.68, 6.46, 21.56, 7.01)
      ..lineTo(19.65, 15.86)
      ..cubicTo(19.51, 16.52, 18.92, 17.0, 18.25, 17.0)
      ..lineTo(5.75, 17.0)
      ..cubicTo(5.08, 17.0, 4.49, 16.52, 4.35, 15.86)
      ..lineTo(2.44, 7.01)
      ..cubicTo(2.32, 6.46, 2.89, 6.07, 3.34, 6.42)
      ..lineTo(7.53, 9.72)
      ..cubicTo(7.95, 10.05, 8.51, 9.91, 8.74, 9.42)
      ..close();
    canvas.drawPath(body, paint);
    canvas.drawLine(const Offset(5, 21), const Offset(19, 21), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CrownGlyphPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
