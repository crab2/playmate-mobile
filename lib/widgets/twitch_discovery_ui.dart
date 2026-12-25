import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';

/// Semantic discovery colors aligned with Origin Club's crisp light esports design system.
abstract final class TwitchDiscoveryColors {
  static const deckBg = OriginColors.deck;
  static const deckSurface = OriginColors.raised;
  static const cardBg = OriginColors.surface;
  static const cardGlass = Color(0xFAFFFFFF);
  static const pillBg = OriginColors.raised;
  static const pillBorder = OriginColors.border;
  static const violet = OriginColors.violet;
  static const violetText = Color(0xFF6D28D9);
  static const liveRed = OriginColors.hot;
  static const liveHot = OriginColors.hot;
  static const supportMint = OriginColors.info;
  static const supportHighlight = Color(0xFF2DD4BF);
  static const serviceLime = OriginColors.accent;
  static const serviceHighlight = OriginColors.signal;
  static const companionViolet = violetText;
  static const companionHighlight = Color(0xFFC4B5FD);
}

/// Smoothly returns a channel scroll view to the top when its active tab is tapped again.
void animateScrollControllerToTop(
  BuildContext context,
  ScrollController controller,
) {
  if (!controller.hasClients) return;
  final position = controller.position;
  if (position.pixels <= 0.5) return;
  if (MediaQuery.disableAnimationsOf(context)) {
    controller.jumpTo(0);
    return;
  }
  controller.animateTo(
    0,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
  );
}

/// Descriptor for one top-level channel in [TwitchChannelSwitcher].
class TwitchChannelItem<T> {
  const TwitchChannelItem({
    required this.value,
    required this.buttonKey,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.accent,
    this.highlightColor,
    this.badgeText,
    this.showLiveDot = false,
  });

  final T value;
  final Key buttonKey;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color? highlightColor;
  final String? badgeText;
  final bool showLiveDot;

  Color get effectiveHighlight =>
      highlightColor ?? Color.lerp(accent, Colors.white, 0.42)!;
}

/// Clean, non-button left-aligned top channel TabBar with Origin Club Scheme A
/// decorative accents (slanted highlighter stroke, 4-point star spark, and
/// elastic slanted energy indicator) synchronized frame-by-frame with [PageView].
class TwitchChannelSwitcher<T> extends StatelessWidget {
  const TwitchChannelSwitcher({
    super.key,
    required this.items,
    required this.selected,
    required this.pageProgress,
    required this.onSelect,
    this.onReselect,
  });

  final List<TwitchChannelItem<T>> items;
  final T selected;
  final Listenable pageProgress;
  final ValueChanged<T> onSelect;
  final ValueChanged<T>? onReselect;

  double _currentPage(int selectedIndex) {
    if (pageProgress case final PageController controller) {
      if (controller.hasClients && controller.position.haveDimensions) {
        return controller.page ?? selectedIndex.toDouble();
      }
    }
    return selectedIndex.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final selectedIndex = items.indexWhere((item) => item.value == selected);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AnimatedBuilder(
      animation: pageProgress,
      builder: (context, _) {
        final rawPage = disableAnimations
            ? safeIndex.toDouble()
            : _currentPage(safeIndex);
        final clamped = rawPage.clamp(0.0, (items.length - 1).toDouble());
        final lower = clamped.floor();
        final upper = clamped.ceil();
        final t = clamped - lower;
        final activeAccent =
            Color.lerp(items[lower].accent, items[upper].accent, t) ??
            items[safeIndex].accent;
        final activeHighlight =
            Color.lerp(
              items[lower].effectiveHighlight,
              items[upper].effectiveHighlight,
              t,
            ) ??
            items[safeIndex].effectiveHighlight;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LeftAlignedChannelStrip(
              progress: clamped,
              activeAccent: activeAccent,
              activeHighlight: activeHighlight,
              children: [
                for (var i = 0; i < items.length; i++)
                  _OriginChannelTab<T>(
                    item: items[i],
                    selected: items[i].value == selected,
                    activeWeight: (1.0 - (clamped - i).abs()).clamp(0.0, 1.0),
                    onTap: () {
                      if (items[i].value == selected) {
                        onReselect?.call(items[i].value);
                      } else {
                        onSelect(items[i].value);
                      }
                    },
                  ),
              ],
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: OriginColors.border,
            ),
          ],
        );
      },
    );
  }
}

class _OriginChannelTab<T> extends StatelessWidget {
  const _OriginChannelTab({
    required this.item,
    required this.selected,
    required this.activeWeight,
    required this.onTap,
  });

  final TwitchChannelItem<T> item;
  final bool selected;
  final double activeWeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = item.accent;
    final highlight = item.effectiveHighlight;
    final hasBadgeText = item.badgeText != null && item.badgeText!.isNotEmpty;
    final hasRightMeta = hasBadgeText || item.showLiveDot;
    final textColor =
        Color.lerp(OriginColors.muted, OriginColors.text, activeWeight) ??
        OriginColors.text;
    final badgeColor =
        Color.lerp(const Color(0xFF94A3B8), accent, activeWeight) ?? accent;
    final dotColor =
        Color.lerp(OriginColors.hotDot, accent, activeWeight) ?? accent;
    final fontSize = lerpDouble(15.0, 18.0, activeWeight)!;
    final fontWeight = activeWeight >= 0.45 ? FontWeight.w900 : FontWeight.w600;
    final brushAlpha = highlight == OriginColors.signal ? 0.62 : 0.40;

    return Semantics(
      button: true,
      selected: selected,
      label: '${item.label}，${item.subtitle}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: item.buttonKey,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(12),
          splashColor: accent.withValues(alpha: 0.08),
          highlightColor: accent.withValues(alpha: 0.04),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                10,
                0,
                hasRightMeta ? 8 : 10,
                2,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Invisible sizing anchor prevents horizontal jitter during swipe.
                      ExcludeSemantics(
                        child: Opacity(
                          opacity: 0,
                          child: Text(
                            item.label,
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              fontSize: 18,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ),
                      if (activeWeight > 0.01)
                        Positioned(
                          left: 2,
                          right: -3,
                          bottom: 1,
                          height: 8,
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _SlantedBrushPainter(
                                color: highlight.withValues(
                                  alpha: brushAlpha * activeWeight,
                                ),
                                progress: activeWeight,
                              ),
                            ),
                          ),
                        ),
                      if (activeWeight > 0.01)
                        Positioned(
                          top: -5,
                          left: -11,
                          width: 13,
                          height: 13,
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _OriginStarSparkPainter(
                                accent: accent,
                                highlight: highlight,
                                weight: activeWeight,
                              ),
                            ),
                          ),
                        ),
                      Text(
                        item.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: fontSize,
                          height: 1.15,
                          fontWeight: fontWeight,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                  if (hasRightMeta) ...[
                    const SizedBox(width: 3),
                    Transform.translate(
                      offset: const Offset(0, -4.5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (item.showLiveDot)
                            SizedBox(
                              width: hasBadgeText ? 6 : 9,
                              height: hasBadgeText ? 6 : 9,
                              child: Center(
                                child: Container(
                                  width: hasBadgeText ? 5.5 : 9,
                                  height: hasBadgeText ? 5.5 : 9,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: hasBadgeText
                                        ? Colors.transparent
                                        : accent.withValues(
                                            alpha: 0.22 * activeWeight,
                                          ),
                                  ),
                                  child: Container(
                                    width: 5.5,
                                    height: 5.5,
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (item.showLiveDot && hasBadgeText)
                            const SizedBox(width: 2.5),
                          if (hasBadgeText)
                            Text(
                              item.badgeText!,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 11,
                                height: 1.0,
                                fontWeight: activeWeight >= 0.45
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlantedBrushPainter extends CustomPainter {
  const _SlantedBrushPainter({
    required this.color,
    required this.progress,
  });

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final width = size.width * lerpDouble(0.18, 1.0, t)!;
    if (width <= 0.5 || size.height <= 0.5) return;

    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.5);
    canvas.skew(-0.28, 0);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: width,
      height: size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size.height * 0.5)),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SlantedBrushPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}

class _OriginStarSparkPainter extends CustomPainter {
  const _OriginStarSparkPainter({
    required this.accent,
    required this.highlight,
    required this.weight,
  });

  final Color accent;
  final Color highlight;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(weight.clamp(0.0, 1.0));
    if (t <= 0.01) return;

    final scale = lerpDouble(0.24, 1.0, t)!;
    final rotation = lerpDouble(-0.48, 0.0, t)!;
    final center = Offset(size.width * 0.56, size.height * 0.50);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scale, scale);

    // Concave 4-point sparkle star in channel accent.
    final outer = size.width * 0.40;
    final inner = size.width * 0.125;
    final star = Path()
      ..moveTo(0, -outer)
      ..quadraticBezierTo(inner * 0.45, -inner * 0.45, outer, 0)
      ..quadraticBezierTo(inner * 0.45, inner * 0.45, 0, outer)
      ..quadraticBezierTo(-inner * 0.45, inner * 0.45, -outer, 0)
      ..quadraticBezierTo(-inner * 0.45, -inner * 0.45, 0, -outer)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = accent.withValues(alpha: t),
    );

    // Tiny companion satellite spark dot in upper-left.
    final dotCenter = Offset(-size.width * 0.34, -size.height * 0.28);
    canvas.drawCircle(
      dotCenter,
      1.55,
      Paint()..color = highlight.withValues(alpha: t),
    );
    canvas.drawCircle(
      dotCenter,
      1.55,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.65
        ..color = accent.withValues(alpha: 0.55 * t),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OriginStarSparkPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.highlight != highlight ||
      oldDelegate.weight != weight;
}

class _ChannelStripParentData extends ContainerBoxParentData<RenderBox> {}

/// Single-pass left-aligned channel strip that lays out compact tabs from the
/// left edge and paints both the gliding atmosphere wash and the slanted
/// elastic energy bar directly aligned to each laid-out tab's exact center.
class _LeftAlignedChannelStrip extends MultiChildRenderObjectWidget {
  const _LeftAlignedChannelStrip({
    required this.progress,
    required this.activeAccent,
    required this.activeHighlight,
    required super.children,
  });

  final double progress;
  final Color activeAccent;
  final Color activeHighlight;

  @override
  _RenderLeftAlignedChannelStrip createRenderObject(BuildContext context) {
    return _RenderLeftAlignedChannelStrip(
      progress: progress,
      activeAccent: activeAccent,
      activeHighlight: activeHighlight,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeftAlignedChannelStrip renderObject,
  ) {
    renderObject
      ..progress = progress
      ..activeAccent = activeAccent
      ..activeHighlight = activeHighlight;
  }
}

class _RenderLeftAlignedChannelStrip extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChannelStripParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChannelStripParentData> {
  _RenderLeftAlignedChannelStrip({
    required double progress,
    required Color activeAccent,
    required Color activeHighlight,
  }) : _progress = progress,
       _activeAccent = activeAccent,
       _activeHighlight = activeHighlight;

  static const double _barHeight = 50.0;
  static const double _horizontalPadding = 8.0;
  static const double _defaultGap = 6.0;

  double _progress;
  Color _activeAccent;
  Color _activeHighlight;
  List<double> _childCenters = const [];

  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsPaint();
  }

  set activeAccent(Color value) {
    if (_activeAccent == value) return;
    _activeAccent = value;
    markNeedsPaint();
  }

  set activeHighlight(Color value) {
    if (_activeHighlight == value) return;
    _activeHighlight = value;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChannelStripParentData) {
      child.parentData = _ChannelStripParentData();
    }
  }

  @override
  double computeMinIntrinsicHeight(double width) => _barHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _barHeight;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.minWidth;
    return constraints.constrain(Size(width, _barHeight));
  }

  @override
  void performLayout() {
    final maxWidth = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : 360.0;
    final availableWidth = math.max(0.0, maxWidth - _horizontalPadding * 2);
    final children = getChildrenAsList();

    final naturalConstraints = BoxConstraints(
      minHeight: 48,
      maxHeight: _barHeight,
      maxWidth: availableWidth,
    );

    var naturalTotalWidth = 0.0;
    for (final child in children) {
      child.layout(naturalConstraints, parentUsesSize: true);
      naturalTotalWidth += child.size.width;
    }

    final count = children.length;
    var gap = count > 1 ? _defaultGap : 0.0;
    if (count > 1 &&
        naturalTotalWidth + gap * (count - 1) > availableWidth) {
      gap = math.max(
        0.0,
        (availableWidth - naturalTotalWidth) / (count - 1),
      );
    }

    // Extreme narrow / huge text scale fallback: cap child width proportionally so zero overflow occurs.
    if (count > 0 && naturalTotalWidth > availableWidth && availableWidth > 0) {
      final scale = availableWidth / naturalTotalWidth;
      for (final child in children) {
        child.layout(
          BoxConstraints(
            minHeight: 48,
            maxHeight: _barHeight,
            maxWidth: math.max(1.0, child.size.width * scale),
          ),
          parentUsesSize: true,
        );
      }
      gap = 0.0;
    }

    final centers = <double>[];
    var dx = _horizontalPadding;
    for (final child in children) {
      final parentData = child.parentData! as _ChannelStripParentData;
      final dy = (_barHeight - child.size.height) * 0.5;
      parentData.offset = Offset(dx, dy);
      centers.add(dx + child.size.width * 0.5);
      dx += child.size.width + gap;
    }
    _childCenters = centers;

    size = constraints.constrain(Size(maxWidth, _barHeight));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final bounds = offset & size;

    // Base crisp white surface.
    canvas.drawRect(bounds, Paint()..color = OriginColors.surface);

    final count = _childCenters.length;
    if (count == 0) return;

    final clamped = _progress.clamp(0.0, (count - 1).toDouble());
    final lower = clamped.floor();
    final upper = clamped.ceil();
    final t = clamped - lower;
    final centerX =
        offset.dx + lerpDouble(_childCenters[lower], _childCenters[upper], t)!;

    // 1. Subtle radial daylight atmosphere wash following active left-aligned tab.
    const washRadius = 136.0;
    final washOrigin = Offset(centerX, offset.dy);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.topCenter,
          radius: 1.0,
          colors: [
            _activeHighlight.withValues(alpha: 0.14),
            _activeAccent.withValues(alpha: 0.035),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: washOrigin, radius: washRadius)),
    );

    // 2. Paint left-aligned channel tabs.
    defaultPaint(context, offset);

    // 3. Paint slanted dual-color gliding energy indicator with elastic mid-swipe stretch.
    final stretch = math.sin(t * math.pi);
    final barWidth = 26.0 + stretch * 22.0;
    const barHeight = 3.5;
    final barCenterY = offset.dy + size.height - 2.0 - barHeight * 0.5;

    canvas.save();
    canvas.translate(centerX, barCenterY);
    canvas.skew(-0.30, 0);
    final barRect = Rect.fromCenter(
      center: Offset.zero,
      width: barWidth,
      height: barHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        barRect,
        const Radius.circular(barHeight * 0.5),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [_activeHighlight, _activeAccent],
        ).createShader(barRect),
    );
    canvas.restore();
  }
}

/// Twitch browse-style search field paired with an optional filter/sort trigger.
class TwitchSearchToolbar extends StatelessWidget {
  const TwitchSearchToolbar({
    super.key,
    required this.controller,
    required this.fieldKey,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    this.maxLength,
    this.onFilterPressed,
    this.filterTooltip = '筛选与排序',
    this.activeFilterCount = 0,
    this.accentColor = OriginColors.accent,
    this.compact = false,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final int? maxLength;
  final VoidCallback? onFilterPressed;
  final String filterTooltip;
  final int activeFilterCount;
  final Color accentColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            maxLength: maxLength,
            buildCounter:
                (
                  _, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) => null,
            onChanged: onChanged,
            style: TextStyle(
              color: OriginColors.text,
              fontSize: compact ? 13 : 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                color: OriginColors.muted,
                fontSize: compact ? 12.5 : 13.5,
              ),
              filled: true,
              fillColor: OriginColors.surface,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 14,
                vertical: compact ? 8.5 : 12,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: OriginColors.muted,
                size: compact ? 18 : 19,
              ),
              prefixIconConstraints: compact
                  ? const BoxConstraints(minWidth: 36, minHeight: 34)
                  : null,
              suffixIcon: controller.text.isEmpty || onClear == null
                  ? null
                  : IconButton(
                      tooltip: '清除搜索',
                      onPressed: onClear,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: OriginColors.secondary,
                      ),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: OriginColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: OriginColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: accentColor.withValues(alpha: .78),
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        if (onFilterPressed != null) ...[
          const SizedBox(width: 8),
          _FilterIconButton(
            tooltip: filterTooltip,
            activeCount: activeFilterCount,
            accentColor: accentColor,
            compact: compact,
            onPressed: onFilterPressed!,
          ),
        ],
      ],
    );
  }
}

class _FilterIconButton extends StatelessWidget {
  const _FilterIconButton({
    required this.tooltip,
    required this.activeCount,
    required this.accentColor,
    required this.onPressed,
    this.compact = false,
  });

  final String tooltip;
  final int activeCount;
  final Color accentColor;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final active = activeCount > 0;
    final boxSize = compact ? 36.0 : 42.0;
    const radius = 12.0;
    final brightAccent = accentColor.computeLuminance() > 0.52;
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.longPress,
      child: TactilePressScale(
        pressedScale: 0.92,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: active
                  ? Color.alphaBlend(
                      accentColor.withValues(alpha: .12),
                      OriginColors.surface,
                    )
                  : OriginColors.surface,
              borderRadius: BorderRadius.circular(radius),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onPressed();
                },
                borderRadius: BorderRadius.circular(radius),
                child: Container(
                  width: boxSize,
                  height: boxSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: active
                          ? accentColor.withValues(alpha: .55)
                          : OriginColors.border,
                    ),
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    size: compact ? 18 : 19,
                    color: active
                        ? (brightAccent
                              ? OriginColors.accentDeep
                              : accentColor)
                        : OriginColors.secondary,
                  ),
                ),
              ),
            ),
            if (active)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  padding: const EdgeInsets.symmetric(horizontal: 4.5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: OriginColors.surface, width: 1.5),
                  ),
                  child: Text(
                    '$activeCount',
                    style: TextStyle(
                      color: brightAccent ? OriginColors.ink : Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal category pill chip used in Twitch-style filter strips.
class TwitchCategoryPill extends StatelessWidget {
  const TwitchCategoryPill({
    super.key,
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
    // 玩家端使用 serviceLime + 深字语义时，实底胶囊自动升级为 Stitch 活力青柠 #C8F53B 配 #111827 深炭字。
    final useSportyLimeFill =
        !outlinedSelected &&
        (selectedColor == OriginColors.signal ||
            (selectedColor == TwitchDiscoveryColors.serviceLime &&
                selectedTextColor == OriginColors.bgDeep));
    final resolvedFill = useSportyLimeFill
        ? OriginColors.signal
        : selectedColor;
    final fillIsLight = resolvedFill.computeLuminance() > 0.50;
    final bgColor = selected
        ? (outlinedSelected
              ? Color.alphaBlend(
                  selectedColor.withValues(alpha: .12),
                  OriginColors.surface,
                )
              : resolvedFill)
        : OriginColors.surface;
    final borderColor = selected
        ? (outlinedSelected
              ? selectedColor.withValues(alpha: .52)
              : (useSportyLimeFill ? OriginColors.limeBorder : resolvedFill))
        : OriginColors.border;
    final fgColor = selected
        ? (outlinedSelected
              ? (selectedColor.computeLuminance() > 0.50
                    ? OriginColors.accentDeep
                    : selectedColor)
              : (fillIsLight ? OriginColors.ink : Colors.white))
        : OriginColors.secondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: BoxConstraints(minHeight: compact ? 28 : 34),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12.5,
            vertical: compact ? 4.5 : 7,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                Icon(
                  leadingIcon,
                  size: compact ? 13 : 14,
                  color: fgColor,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: fgColor,
                  fontSize: compact ? 11.5 : 12,
                  height: 1.15,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 3),
                Icon(
                  trailingIcon,
                  size: compact ? 14 : 15,
                  color: fgColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// High-contrast live/status pill modeled after Twitch stream badges.
class TwitchLiveBadge extends StatelessWidget {
  const TwitchLiveBadge({
    super.key,
    required this.label,
    required this.background,
    this.foreground = Colors.white,
    this.showDot = true,
    this.compact = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool showDot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x240F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: compact ? 5 : 6,
              height: compact ? 5 : 6,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: compact ? 4 : 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 9.5 : 10.5,
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark translucent telemetry chip overlaid on stream previews.
class TwitchFrostedStatPill extends StatelessWidget {
  const TwitchFrostedStatPill({
    super.key,
    required this.label,
    this.icon,
    this.iconColor = OriginColors.signal,
    this.textColor = Colors.white,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color iconColor;
  final Color textColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: const Color(0xD9111827),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: iconColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 11,
                height: 1.1,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: child,
      ),
    );
  }
}

/// Reusable dark Twitch-style option picker sheet.
Future<T?> showTwitchOptionSheet<T>(
  BuildContext context, {
  required String title,
  required T selected,
  required Map<T, String> options,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: TwitchDiscoveryColors.cardBg,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: OriginColors.border),
    ),
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const Divider(height: 1),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            children: [
              for (final entry in options.entries)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: entry.key == selected,
                  selectedTileColor: OriginColors.limeSoft,
                  title: Text(
                    entry.value,
                    style: TextStyle(
                      color: entry.key == selected
                          ? OriginColors.accentDeep
                          : OriginColors.text,
                      fontWeight: entry.key == selected
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                  trailing: entry.key == selected
                      ? const Icon(
                          Icons.check_rounded,
                          color: OriginColors.accent,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, entry.key),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Section header modeled after the redesigned module home screens.
class TwitchSectionHeader extends StatelessWidget {
  const TwitchSectionHeader({
    super.key,
    required this.title,
    this.accent = OriginColors.accent,
    this.badgeText,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.only(top: 20, bottom: 10),
  });

  final String title;
  final Color accent;
  final String? badgeText;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 17,
            decoration: BoxDecoration(
              gradient: accent == OriginColors.accent
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [OriginColors.signal, OriginColors.accent],
                    )
                  : null,
              color: accent == OriginColors.accent ? null : accent,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OriginColors.text,
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (badgeText != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
              decoration: BoxDecoration(
                color: accent == OriginColors.accent
                    ? OriginColors.limeSoft
                    : accent.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: accent == OriginColors.accent
                      ? OriginColors.limeSoftBorder
                      : accent.withValues(alpha: .32),
                ),
              ),
              child: Text(
                badgeText!,
                style: TextStyle(
                  color: accent == OriginColors.accent
                      ? OriginColors.accentDeep
                      : accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: trailing == null ? TextAlign.right : TextAlign.left,
                style: const TextStyle(
                  color: OriginColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else
            const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Crisp light esports surface container consistent across home and discovery modules.
class TwitchCard extends StatelessWidget {
  const TwitchCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.backgroundColor,
    this.glowColor,
    this.borderRadius = 16,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;
  final Color? glowColor;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: backgroundColor ?? TwitchDiscoveryColors.cardBg,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color:
            borderColor ??
            (glowColor != null
                ? glowColor!.withValues(alpha: .34)
                : TwitchDiscoveryColors.pillBorder),
      ),
      boxShadow: const [
        BoxShadow(
          color: OriginColors.cardShadow,
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: OriginColors.cardShadowSoft,
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
      ],
    );
    if (onTap == null) {
      return Container(padding: padding, decoration: decoration, child: child);
    }
    return TactilePressScale(
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(borderRadius),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Option descriptor for [TwitchSegmentedControl].
class TwitchSegmentOption<T> {
  const TwitchSegmentOption({
    required this.value,
    required this.label,
    this.buttonKey,
    this.icon,
    this.enabled = true,
  });

  final T value;
  final String label;
  final Key? buttonKey;
  final IconData? icon;
  final bool enabled;
}

/// Sliding Twitch-styled segmented toggle matching the Orders filter bar.
class TwitchSegmentedControl<T> extends StatelessWidget {
  const TwitchSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 46,
    this.accentColor = OriginColors.accent,
    this.highlightColor = OriginColors.signal,
  });

  final List<TwitchSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final Color accentColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final selectedIndex = options.indexWhere((item) => item.value == selected);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: OriginColors.deck,
        border: Border.all(color: OriginColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / options.length;
          final resolvedBarAccent = accentColor.computeLuminance() > 0.55
              ? OriginColors.accent
              : accentColor;
          return Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: safeIndex.toDouble()),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                builder: (context, position, child) => Transform.translate(
                  offset: Offset(segmentWidth * position, 0),
                  child: child,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: segmentWidth,
                    height: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: OriginColors.surface,
                          border: Border.all(color: OriginColors.border),
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 2.5),
                            child: Container(
                              width: 22,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: resolvedBarAccent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: options.map((option) {
                  final isSelected = option.value == selected;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      enabled: option.enabled,
                      label: option.label,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: option.buttonKey,
                          onTap: option.enabled
                              ? () {
                                  HapticFeedback.selectionClick();
                                  onChanged(option.value);
                                }
                              : null,
                          borderRadius: BorderRadius.circular(11),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (option.icon != null) ...[
                                    Icon(
                                      option.icon,
                                      size: 15,
                                      color: !option.enabled
                                          ? OriginColors.disabledText
                                          : isSelected
                                          ? resolvedBarAccent
                                          : OriginColors.secondary,
                                    ),
                                    const SizedBox(width: 5),
                                  ],
                                  Flexible(
                                    child: Text(
                                      option.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: !option.enabled
                                            ? OriginColors.disabledText
                                            : isSelected
                                            ? OriginColors.text
                                            : OriginColors.secondary,
                                        fontSize: 12.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w900
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Sticky bottom action bar with frosted dark backdrop and top divider.
class TwitchBottomActionBar extends StatelessWidget {
  const TwitchBottomActionBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 11, 16, 12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFAFFFFFF),
        border: Border(
          top: BorderSide(color: OriginColors.border),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Opens a clean light-surface modal bottom sheet.
Future<T?> showTwitchModalSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: OriginColors.surface,
    barrierColor: OriginColors.barrier,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: OriginColors.border),
    ),
    builder: builder,
  );
}

/// Shared frameless, open-canvas service offer row used in Services and Companion Detail.
class TwitchServiceOfferCard extends StatelessWidget {
  const TwitchServiceOfferCard({
    super.key,
    required this.service,
    required this.currency,
    required this.onTap,
    this.footerActions,
    this.trailingAction,
    this.coverHeight = 158,
    this.startingPrice,
  });

  final ClubService service;
  final String currency;
  final VoidCallback onTap;
  final Widget? footerActions;
  final Widget? trailingAction;
  final double coverHeight;
  final int? startingPrice;

  @override
  Widget build(BuildContext context) {
    final hasPrice = service.priceAvailable || startingPrice != null;
    final displayPrice = startingPrice ?? service.startingPrice;
    final priceBlock = Text.rich(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      TextSpan(
        children: [
          TextSpan(
            text: hasPrice ? '$displayPrice' : '暂无报价',
            style: TextStyle(
              color: hasPrice ? OriginColors.accentDeep : OriginColors.muted,
              fontSize: hasPrice ? 19 : 13,
              height: 1.05,
              fontWeight: hasPrice ? FontWeight.w900 : FontWeight.w700,
              letterSpacing: hasPrice ? -0.3 : 0,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (hasPrice)
            TextSpan(
              text: ' $currency起',
              style: const TextStyle(
                fontSize: 11,
                color: OriginColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );

    return TactilePressScale(
      pressedScale: 0.99,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(12),
          splashColor: OriginColors.accent.withValues(alpha: 0.06),
          highlightColor: OriginColors.pressed.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 88,
                        height: 88,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            OriginMedia(
                              url: service.coverUrl,
                              asset: service.coverAsset,
                              fit: BoxFit.cover,
                              semanticLabel: '${service.game} 游戏服务画面',
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0x140F172A),
                                  width: 0.8,
                                ),
                                gradient: const LinearGradient(
                                  begin: Alignment.center,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Color(0x280F172A),
                                  ],
                                ),
                              ),
                            ),
                            if (service.featured)
                              Positioned(
                                left: 5,
                                top: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5.5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.signal,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    '热推',
                                    style: TextStyle(
                                      color: OriginColors.ink,
                                      fontSize: 9.5,
                                      height: 1.05,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            service.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.text,
                              fontSize: 15.5,
                              height: 1.25,
                              letterSpacing: -0.15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${service.game} · ${service.category}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OriginColors.accent,
                                  fontSize: 11.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (service.primaryCategory.isNotEmpty) ...[
                                const Text(
                                  '·',
                                  style: TextStyle(
                                    color: OriginColors.borderStrong,
                                    fontSize: 11,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  service.primaryCategory,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OriginColors.secondary,
                                    fontSize: 11,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.local_fire_department_rounded,
                                    size: 12,
                                    color: OriginColors.gold,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '已售 ${service.soldCount ?? '—'}',
                                    style: const TextStyle(
                                      color: OriginColors.muted,
                                      fontSize: 11,
                                      height: 1.2,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (service.shortDescription.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              service.shortDescription,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                          if (service.tags.isNotEmpty) ...[
                            const SizedBox(height: 7),
                            Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              children: [
                                for (final tag in service.tags.take(3))
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6.5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x0D0F172A),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      tag,
                                      style: const TextStyle(
                                        color: OriginColors.secondary,
                                        fontSize: 10,
                                        height: 1.15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (trailingAction == null &&
                              footerActions == null) ...[
                            const SizedBox(height: 8),
                            priceBlock,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (trailingAction != null) ...[
                  const SizedBox(height: 11),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: priceBlock),
                      const SizedBox(width: 10),
                      trailingAction!,
                    ],
                  ),
                ] else if (footerActions != null) ...[
                  const SizedBox(height: 10),
                  priceBlock,
                  const SizedBox(height: 9),
                  footerActions!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified tinted notice / error / status banner matching the 4 main tabs.
class TwitchNoticeBanner extends StatelessWidget {
  const TwitchNoticeBanner({
    super.key,
    required this.message,
    this.title,
    this.tone = OriginColors.warning,
    this.icon = Icons.info_outline_rounded,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? title;
  final Color tone;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final fg = tone.computeLuminance() > 0.55 ? OriginColors.accentDeep : tone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          fg.withValues(alpha: .07),
          OriginColors.surface,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: .28)),
      ),
      child: Row(
        crossAxisAlignment: title == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: title == null ? 0 : 2),
            child: Icon(icon, color: fg, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null && title!.isNotEmpty) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  message,
                  style: TextStyle(
                    color: title == null ? fg : OriginColors.secondary,
                    fontSize: 12.5,
                    height: 1.45,
                    fontWeight: title == null ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                foregroundColor: fg,
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Unified flat empty state for sub-pages, lists, and sheets.
class TwitchEmptyState extends StatelessWidget {
  const TwitchEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.accent = OriginColors.accent,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bool isBrandAccent = accent == OriginColors.accent;
    final Color foreground = isBrandAccent ? OriginColors.accentDeep : accent;
    final Color tintFill = isBrandAccent
        ? OriginColors.limeSoft
        : accent.withValues(alpha: .08);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tintFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: foreground, size: 24),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: OriginColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                TextButton(
                  key: actionKey,
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: foreground,
                    backgroundColor: tintFill,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    minimumSize: const Size(0, 38),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Structured key-value row with optional leading icon and tabular figures.
class TwitchInfoRow extends StatelessWidget {
  const TwitchInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.iconColor = TwitchDiscoveryColors.supportMint,
    this.valueColor,
    this.valueLeading,
    this.showDivider = false,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color iconColor;
  final Color? valueColor;
  final Widget? valueLeading;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final valueText = Text(
      value,
      textAlign: TextAlign.right,
      style: TextStyle(
        color: valueColor ?? OriginColors.text,
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: OriginColors.divider),
              ),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 15, color: iconColor),
            ),
            const SizedBox(width: 9),
          ],
          Padding(
            padding: EdgeInsets.only(top: icon != null ? 3 : 0),
            child: Text(
              label,
              style: const TextStyle(
                color: OriginColors.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: icon != null ? 3 : 0),
              child: valueLeading == null
                  ? valueText
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        valueLeading!,
                        const SizedBox(width: 5),
                        Flexible(child: valueText),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
