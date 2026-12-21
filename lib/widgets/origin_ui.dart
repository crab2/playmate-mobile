import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'game_backdrop.dart';

export 'game_backdrop.dart' show BackdropScene, GameVectorBackdrop;
export 'origin_top_message.dart'
    show
        OriginMessageTone,
        hideOriginMessage,
        inferOriginMessageTone,
        originTopMessageKey,
        showOriginMessage;

const pagePadding = EdgeInsets.fromLTRB(16, 12, 16, 32);
const defaultMediaAsset = 'assets/icons/account.png';
const defaultCompanionAvatarAsset = 'assets/companions/default-avatar.jpg';

String resolvedCompanionAvatarAsset(String asset) =>
    asset.isNotEmpty ? asset : defaultCompanionAvatarAsset;

class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 600;
        final width = wide ? 560.0 : constraints.maxWidth;
        return ColoredBox(
          color: OriginColors.deck,
          child: Center(
            child: Container(
              width: width,
              height: constraints.maxHeight,
              decoration: wide
                  ? const BoxDecoration(
                      border: Border.symmetric(
                        vertical: BorderSide(color: OriginColors.border),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: OriginColors.cardShadow,
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    )
                  : null,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class AppBackdrop extends StatelessWidget {
  const AppBackdrop({
    super.key,
    required this.child,
    this.safeTop = true,
    this.scene = BackdropScene.general,
    this.pageProgress,
    this.initialChannel = 0,
    this.phaseIndex = 0,
    this.isActive = true,
    this.homeController,
  });

  final Widget child;
  final bool safeTop;
  final BackdropScene scene;
  final Listenable? pageProgress;
  final int initialChannel;
  final int phaseIndex;
  final bool isActive;
  final HomeBackdropController? homeController;

  @override
  Widget build(BuildContext context) {
    return GameVectorBackdrop(
      scene: scene,
      safeTop: safeTop,
      pageProgress: pageProgress,
      initialChannel: initialChannel,
      phaseIndex: phaseIndex,
      isActive: isActive,
      homeController: homeController,
      child: child,
    );
  }
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.glow = false,
    this.color,
    this.radius = 16,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool glow;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    final glowBorder = isPlayerLime
        ? OriginColors.limeSoftBorder
        : CompanionColors.softBorder;
    final decoration = BoxDecoration(
      color: color ?? OriginColors.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: glow ? glowBorder : OriginColors.border,
        width: glow ? 1.4 : 1.0,
      ),
      boxShadow: [
        const BoxShadow(
          color: OriginColors.cardShadow,
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
        const BoxShadow(
          color: OriginColors.cardShadowSoft,
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
        if (glow)
          BoxShadow(
            color: (isPlayerLime ? OriginColors.accentLight : accent)
                .withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
      ],
    );
    if (onTap == null) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: padding,
        decoration: decoration,
        child: child,
      );
    }
    return TactilePressScale(
      pressedScale: 0.985,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: OriginColors.secondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isPlayerLime
                    ? const [OriginColors.signal, OriginColors.accent]
                    : const [CompanionColors.accentLight, CompanionColors.accent],
              ),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (action != null)
            TextButton.icon(
              onPressed: onAction,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded, size: 17),
              label: Text(action!),
              style: TextButton.styleFrom(
                foregroundColor: OriginColors.secondary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(0, 34),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class OriginMedia extends StatelessWidget {
  const OriginMedia({
    super.key,
    this.url = '',
    this.asset = '',
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.semanticLabel,
    this.placeholderIcon = Icons.image_outlined,
  });

  factory OriginMedia.forCompanion(
    Companion companion, {
    Key? key,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Alignment alignment = Alignment.center,
    String? semanticLabel,
  }) {
    return OriginMedia(
      key: key,
      url: companion.avatarUrl,
      asset: resolvedCompanionAvatarAsset(companion.avatarAsset),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel ?? '陪玩 ${companion.name}',
      placeholderIcon: Icons.person_rounded,
    );
  }

  final String url;
  final String asset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final String? semanticLabel;
  final IconData placeholderIcon;

  bool get _hasNetwork =>
      url.startsWith('http://') || url.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final media = _buildMedia();
    if (width == null && height == null) return media;
    return SizedBox(width: width, height: height, child: media);
  }

  Widget _buildMedia() {
    if (_hasNetwork) {
      return Image.network(
        url,
        // Public catalog media can be displayed by the browser even when the
        // image host does not expose its bytes to cross-origin requests.
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        fit: fit,
        alignment: alignment,
        semanticLabel: semanticLabel,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    if (asset.isNotEmpty) {
      return Image.asset(
        asset,
        fit: fit,
        alignment: alignment,
        semanticLabel: semanticLabel,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _fallback() {
    return Image.asset(
      asset.isNotEmpty ? asset : defaultMediaAsset,
      fit: asset.isNotEmpty ? fit : BoxFit.contain,
      alignment: alignment,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: OriginColors.raised,
      child: Center(
        child: Image.asset(
          defaultMediaAsset,
          width: 56,
          height: 56,
          fit: BoxFit.contain,
          semanticLabel: semanticLabel,
          errorBuilder: (_, _, _) =>
              Icon(placeholderIcon, color: OriginColors.muted, size: 28),
        ),
      ),
    );
  }
}

class AssetPlate extends StatelessWidget {
  const AssetPlate({
    super.key,
    required this.asset,
    this.size = 48,
    this.padding = 9,
  });

  final String asset;
  final double size;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final isCompanion =
        Theme.of(context).colorScheme.primary == CompanionColors.accent;
    final fileName = asset.split('/').last;
    final (bg, border, fg) = switch (fileName) {
      'support.png' => (
        OriginColors.infoSoft,
        OriginColors.infoBorder,
        OriginColors.infoDeep,
      ),
      'wallet.png' || 'pay.png' when !isCompanion => (
        OriginColors.goldSoft,
        OriginColors.warningBorder,
        OriginColors.goldDeep,
      ),
      'warning.png' => (
        OriginColors.warningSoft,
        OriginColors.warningBorder,
        OriginColors.warning,
      ),
      'success.png' => (
        OriginColors.successSoft,
        OriginColors.successBorder,
        OriginColors.success,
      ),
      _ when isCompanion => (
        CompanionColors.soft,
        CompanionColors.softBorder,
        CompanionColors.accentDeep,
      ),
      _ => (
        OriginColors.limeSoft,
        OriginColors.limeSoftBorder,
        OriginColors.accentDeep,
      ),
    };
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular((size * 0.28).clamp(10.0, 16.0)),
      ),
      child: Icon(
        _iconForAsset(asset),
        color: fg,
        size: size - (padding * 2),
      ),
    );
  }

  IconData _iconForAsset(String asset) => switch (asset.split('/').last) {
    'account.png' => Icons.person_rounded,
    'bolt.png' => Icons.bolt_rounded,
    'calendar.png' => Icons.calendar_month_rounded,
    'catalog.png' => Icons.grid_view_rounded,
    'chart.png' => Icons.bar_chart_rounded,
    'home.png' => Icons.home_rounded,
    'notify.png' => Icons.notifications_rounded,
    'pay.png' => Icons.payments_rounded,
    'shield.png' => Icons.verified_user_rounded,
    'success.png' => Icons.check_circle_rounded,
    'support.png' => Icons.headset_mic_rounded,
    'target.png' => Icons.sports_esports_rounded,
    'tasks.png' => Icons.receipt_long_rounded,
    'upload.png' => Icons.upload_file_rounded,
    'wallet.png' => Icons.diamond_rounded,
    'warning.png' => Icons.warning_amber_rounded,
    _ => Icons.bolt_rounded,
  };
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final button = TactilePressScale(
      enabled: onPressed != null,
      pressedScale: 0.975,
      hapticOnPress: true,
      child: SizedBox(
        height: 52,
        child: icon == null
            ? FilledButton(onPressed: onPressed, child: Text(label))
            : FilledButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 20),
                label: Text(label),
              ),
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone});

  final String label;
  final OrderTone tone;

  (Color fg, Color bg, Color border) get _palette => switch (tone) {
    OrderTone.warning => (
      OriginColors.warning,
      OriginColors.warningSoft,
      OriginColors.warningBorder,
    ),
    OrderTone.accent => (
      OriginColors.accentDeep,
      OriginColors.limeSoft,
      OriginColors.limeSoftBorder,
    ),
    OrderTone.success => (
      OriginColors.success,
      OriginColors.successSoft,
      OriginColors.successBorder,
    ),
    OrderTone.danger => (
      OriginColors.danger,
      OriginColors.dangerSoft,
      OriginColors.dangerBorder,
    ),
    OrderTone.muted => (
      OriginColors.secondary,
      OriginColors.raised,
      OriginColors.border,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (fg, bg, border) = _palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5.5),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class TagPill extends StatelessWidget {
  const TagPill({
    super.key,
    required this.label,
    this.active = false,
    this.compact = false,
  });

  final String label;
  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    final activeBg = isPlayerLime
        ? OriginColors.limeSoft
        : CompanionColors.soft;
    final activeBorder = isPlayerLime
        ? OriginColors.limeSoftBorder
        : CompanionColors.softBorder;
    final activeFg = isPlayerLime
        ? OriginColors.accentDeep
        : CompanionColors.accentDeep;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7.5 : 10,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: active ? activeBg : OriginColors.raised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? activeBorder : OriginColors.border,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: active ? activeFg : OriginColors.secondary,
          fontSize: compact ? 10 : 11,
          height: 1.15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class OriginChoiceChip extends StatelessWidget {
  const OriginChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: _StableChipLabel(label),
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class OriginFilterChip extends StatelessWidget {
  const OriginFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: _StableChipLabel(label),
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class _StableChipLabel extends StatelessWidget {
  const _StableChipLabel(this.label);

  final String label;

  double get _width {
    var width = 0.0;
    for (final rune in label.runes) {
      width += rune <= 0x7F ? 7 : 14;
    }
    return width < 28 ? 28 : width;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.visible,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class ServiceCard extends StatelessWidget {
  const ServiceCard({
    super.key,
    required this.service,
    required this.onTap,
    this.compact = false,
    this.startingPrice,
    this.currency = '钻石',
    this.actions,
  });

  final ClubService service;
  final VoidCallback onTap;
  final bool compact;
  final int? startingPrice;
  final String currency;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Surface(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            child: SizedBox(
              height: compact ? 112 : 142,
              width: double.infinity,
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
                        colors: [Colors.transparent, Color(0xCC0F172A)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 12,
                    child: TagPill(
                      label: '${service.game} · ${service.category}',
                      active: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        service.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                service.priceAvailable || startingPrice != null
                                ? '${startingPrice ?? service.startingPrice}'
                                : '暂无报价',
                            style: const TextStyle(
                              color: OriginColors.accentDeep,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (service.priceAvailable || startingPrice != null)
                            TextSpan(
                              text: ' $currency起',
                              style: const TextStyle(
                                fontSize: 12,
                                color: OriginColors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (actions != null)
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      if (service.featured)
                        const TagPill(label: '热门首选', active: true),
                      if (service.primaryCategory.isNotEmpty)
                        TagPill(label: service.primaryCategory),
                      Text('已售 ${service.soldCount ?? '—'}'),
                    ],
                  ),
                const SizedBox(height: 7),
                Text(
                  service.shortDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: service.tags
                      .map((tag) => TagPill(label: tag))
                      .toList(),
                ),
                if (actions != null) ...[const Divider(height: 22), actions!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DetailScaffold extends StatelessWidget {
  const DetailScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.bottom,
    this.actions,
    this.scene = BackdropScene.general,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? bottom;
  final List<Widget>? actions;
  final BackdropScene scene;

  @override
  Widget build(BuildContext context) {
    return AppFrame(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: subtitle == null || subtitle!.isEmpty
              ? Text(title)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 17,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11.5,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
          leadingWidth: 58,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: TactilePressScale(
                pressedScale: 0.92,
                child: IconButton(
                  tooltip: '返回',
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(38, 38),
                    backgroundColor: OriginColors.surface,
                    foregroundColor: OriginColors.text,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: OriginColors.border),
                    ),
                  ),
                ),
              ),
            ),
          ),
          actions: actions,
          shape: const Border(
            bottom: BorderSide(color: OriginColors.border),
          ),
        ),
        body: AppBackdrop(safeTop: false, scene: scene, child: body),
        bottomNavigationBar: bottom,
      ),
    );
  }
}

Future<T?> pushScreen<T>(BuildContext context, Widget screen) {
  final theme = Theme.of(context);
  return Navigator.of(context).push<T>(
    MaterialPageRoute(
      builder: (_) => Theme(data: theme, child: screen),
    ),
  );
}
