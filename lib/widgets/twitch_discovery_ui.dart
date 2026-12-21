import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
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
  static const serviceLime = OriginColors.accent;
  static const companionViolet = violetText;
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
    this.showLiveDot = false,
  });

  final T value;
  final Key buttonKey;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool showLiveDot;
}

/// Prominent Twitch-inspired top channel switcher with real-time gliding indicator.
class TwitchChannelSwitcher<T> extends StatelessWidget {
  const TwitchChannelSwitcher({
    super.key,
    required this.items,
    required this.selected,
    required this.pageProgress,
    required this.onSelect,
  });

  final List<TwitchChannelItem<T>> items;
  final T selected;
  final Listenable pageProgress;
  final ValueChanged<T> onSelect;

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
    final selectedIndex = items.indexWhere((item) => item.value == selected);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AnimatedBuilder(
      animation: pageProgress,
      builder: (context, _) {
        final rawPage = _currentPage(safeIndex);
        final clamped = rawPage.clamp(0.0, (items.length - 1).toDouble());
        final lower = clamped.floor();
        final upper = clamped.ceil();
        final t = clamped - lower;
        final activeAccent =
            Color.lerp(items[lower].accent, items[upper].accent, t) ??
            items[safeIndex].accent;

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(
                items.length <= 1
                    ? 0
                    : -0.68 + (clamped / (items.length - 1)) * 1.36,
                -0.9,
              ),
              radius: 1.5,
              colors: [
                Color.alphaBlend(
                  activeAccent.withValues(alpha: .08),
                  OriginColors.surface,
                ),
                OriginColors.surface,
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _ChannelPlate<T>(
                              item: items[i],
                              active: items[i].value == selected,
                              disableAnimations: disableAnimations,
                              onTap: () => onSelect(items[i].value),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    _GlidingChannelIndicator(
                      count: items.length,
                      progress: clamped,
                      color: activeAccent,
                    ),
                  ],
                ),
              ),
              const Divider(
                height: 1,
                thickness: 1,
                color: OriginColors.border,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChannelPlate<T> extends StatelessWidget {
  const _ChannelPlate({
    required this.item,
    required this.active,
    required this.disableAnimations,
    required this.onTap,
  });

  final TwitchChannelItem<T> item;
  final bool active;
  final bool disableAnimations;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final accent = item.accent;

    return Semantics(
      button: true,
      selected: active,
      label: '${item.label}，${item.subtitle}',
      child: TactilePressScale(
        pressedScale: 0.95,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: item.buttonKey,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: active
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.alphaBlend(
                          accent.withValues(alpha: .10),
                          OriginColors.surface,
                        ),
                        OriginColors.surface,
                      ],
                    )
                  : null,
              color: active ? null : OriginColors.bg,
              border: Border.all(
                color: active
                    ? accent.withValues(alpha: .46)
                    : OriginColors.border,
                width: active ? 1.3 : 1.0,
              ),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: .12),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      size: 16,
                      color: active ? accent : OriginColors.muted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active
                              ? OriginColors.text
                              : OriginColors.secondary,
                          fontSize: 15.5,
                          height: 1.15,
                          fontWeight: active
                              ? FontWeight.w900
                              : FontWeight.w800,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.showLiveDot) ...[
                      Container(
                        width: 5.5,
                        height: 5.5,
                        decoration: BoxDecoration(
                          color: active
                              ? accent
                              : TwitchDiscoveryColors.liveHot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active ? accent : OriginColors.muted,
                          fontSize: 10.5,
                          height: 1.1,
                          fontWeight: active
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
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

class _GlidingChannelIndicator extends StatelessWidget {
  const _GlidingChannelIndicator({
    required this.count,
    required this.progress,
    required this.color,
  });

  final int count;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox(height: 3);
    const gap = 8.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final itemWidth = (totalWidth - (gap * (count - 1))) / count;
        final barWidth = (itemWidth * 0.44).clamp(32.0, 52.0);
        final leftCenter = itemWidth / 2;
        final stride = itemWidth + gap;
        final centerX = lerpDouble(
          leftCenter,
          leftCenter + stride * (count - 1),
          count == 1 ? 0 : progress / (count - 1),
        )!;
        final left = (centerX - barWidth / 2).clamp(0.0, totalWidth - barWidth);

        return SizedBox(
          height: 3,
          width: double.infinity,
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: 0,
                width: barWidth,
                height: 2.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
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

/// Shared compact info-first service offer card used in Services and Companion Detail.
class TwitchServiceOfferCard extends StatelessWidget {
  const TwitchServiceOfferCard({
    super.key,
    required this.service,
    required this.currency,
    required this.onTap,
    this.footerActions,
    this.coverHeight = 158,
    this.startingPrice,
  });

  final ClubService service;
  final String currency;
  final VoidCallback onTap;
  final Widget? footerActions;
  final double coverHeight;
  final int? startingPrice;

  @override
  Widget build(BuildContext context) {
    final hasPrice = service.priceAvailable || startingPrice != null;
    final displayPrice = startingPrice ?? service.startingPrice;

    return TactilePressScale(
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: service.featured
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [OriginColors.limeWash, OriginColors.surface],
                  )
                : null,
            color: service.featured ? null : OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: service.featured
                  ? OriginColors.limeSoftBorder
                  : OriginColors.border,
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
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 82,
                          height: 82,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              OriginMedia(
                                url: service.coverUrl,
                                asset: service.coverAsset,
                                fit: BoxFit.cover,
                                semanticLabel: '${service.game} 游戏服务画面',
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x100F172A),
                                      Color(0x520F172A),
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
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: OriginColors.signal,
                                      borderRadius: BorderRadius.circular(999),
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
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    service.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.text,
                                      fontSize: 15.5,
                                      height: 1.25,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: hasPrice
                                            ? '$displayPrice'
                                            : '暂无报价',
                                        style: const TextStyle(
                                          color: OriginColors.accentDeep,
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w900,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      if (hasPrice)
                                        TextSpan(
                                          text: ' $currency起',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: OriginColors.secondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7.5,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.limeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: OriginColors.limeSoftBorder,
                                    ),
                                  ),
                                  child: Text(
                                    '${service.game} · ${service.category}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.accentDeep,
                                      fontSize: 10.5,
                                      height: 1.15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (service.primaryCategory.isNotEmpty)
                                  TagPill(
                                    label: service.primaryCategory,
                                    compact: true,
                                  ),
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
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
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
                                  fontSize: 11.5,
                                  height: 1.32,
                                ),
                              ),
                            ],
                            if (service.tags.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  for (final tag in service.tags.take(3))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: OriginColors.raised,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          color: OriginColors.secondary,
                                          fontSize: 10,
                                          height: 1.15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (footerActions != null) ...[
                    const SizedBox(height: 9),
                    const Divider(height: 1, color: OriginColors.divider),
                    const SizedBox(height: 9),
                    footerActions!,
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

/// Unified light surface empty state card for sub-pages and lists.
class TwitchEmptyState extends StatelessWidget {
  const TwitchEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.accent = OriginColors.accent,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      decoration: BoxDecoration(
        color: OriginColors.surface,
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: accent == OriginColors.accent
                  ? OriginColors.limeSoft
                  : accent.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: accent == OriginColors.accent
                    ? OriginColors.limeSoftBorder
                    : accent.withValues(alpha: .32),
              ),
            ),
            child: Icon(
              icon,
              color: accent == OriginColors.accent
                  ? OriginColors.accentDeep
                  : accent,
              size: 25,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: .48)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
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
