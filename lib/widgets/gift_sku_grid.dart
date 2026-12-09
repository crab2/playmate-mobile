import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/wallet/companion_gifts.dart';
import 'twitch_discovery_ui.dart';

/// 礼物资产图标：支持网络图片 URL、相对路径与文字/Emoji 回退，与 PC 客户端 `GiftIcon` 一致。
class GiftSkuIcon extends StatelessWidget {
  const GiftSkuIcon({
    super.key,
    required this.icon,
    this.apiBaseUrl,
    this.size = 40,
    this.selected = false,
  });

  final String icon;
  final String? apiBaseUrl;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final trimmed = icon.trim();
    if (isGiftIconUrl(trimmed)) {
      final url = resolveGiftIconUrl(trimmed, apiBaseUrl: apiBaseUrl);
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: size,
          child: Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
            errorBuilder: (_, _, _) => Icon(
              Icons.card_giftcard_rounded,
              size: size * 0.65,
              color: selected ? Colors.white : TwitchDiscoveryColors.violetText,
            ),
          ),
        ),
      );
    }

    final glyph = trimmed.isEmpty ? '♡' : trimmed;
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: Text(
          glyph,
          maxLines: 1,
          overflow: TextOverflow.clip,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: size * 0.7,
            height: 1,
            color: selected ? Colors.white : OriginColors.text,
          ),
        ),
      ),
    );
  }
}

/// 礼物资产项多列选择网格，列数断点与卡片视觉对齐 PC 客户端 `GiftSendModal`。
class GiftSkuGrid extends StatelessWidget {
  const GiftSkuGrid({
    super.key,
    required this.gifts,
    required this.selected,
    required this.quantity,
    required this.currency,
    required this.enabled,
    required this.onSelect,
    this.apiBaseUrl,
  });

  final List<CompanionGift> gifts;
  final CompanionGift? selected;
  final int quantity;
  final String currency;
  final bool enabled;
  final ValueChanged<CompanionGift> onSelect;
  final String? apiBaseUrl;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth <= 344
            ? 3
            : constraints.maxWidth <= 444
            ? 4
            : 5;
        final rowCount = (gifts.length + columns - 1) ~/ columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var row = 0; row < rowCount; row++) ...[
              if (row > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var col = 0; col < columns; col++) ...[
                      if (col > 0) const SizedBox(width: 8),
                      Expanded(
                        child: row * columns + col < gifts.length
                            ? _GiftOptionCard(
                                gift: gifts[row * columns + col],
                                currency: currency,
                                apiBaseUrl: apiBaseUrl,
                                selected:
                                    selected == gifts[row * columns + col],
                                quantity: quantity,
                                enabled: enabled,
                                onTap: () =>
                                    onSelect(gifts[row * columns + col]),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _GiftOptionCard extends StatelessWidget {
  const _GiftOptionCard({
    required this.gift,
    required this.currency,
    required this.selected,
    required this.quantity,
    required this.enabled,
    required this.onTap,
    this.apiBaseUrl,
  });

  final CompanionGift gift;
  final String currency;
  final String? apiBaseUrl;
  final bool selected;
  final int quantity;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final qtyText = quantity > 0 ? formatGiftCardQuantity(quantity) : '—';
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Tooltip(
        message: '${gift.name} · ${gift.price} $currency',
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: enabled || selected ? 1 : 0.55,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: Key('gift-option-${gift.id}'),
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 104),
                padding: const EdgeInsets.fromLTRB(6, 5, 6, 7),
                decoration: BoxDecoration(
                  color: selected ? null : TwitchDiscoveryColors.pillBg,
                  gradient: selected
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            TwitchDiscoveryColors.violet.withValues(alpha: .28),
                            TwitchDiscoveryColors.violet.withValues(alpha: .14),
                          ],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? TwitchDiscoveryColors.violet
                        : TwitchDiscoveryColors.pillBorder,
                    width: selected ? 1.4 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 16,
                      child: selected
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  '×',
                                  style: TextStyle(
                                    color: OriginColors.secondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    qtyText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: TwitchDiscoveryColors.violetText,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      height: 1,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : null,
                    ),
                    const SizedBox(height: 2),
                    GiftSkuIcon(
                      key: Key('gift-icon-${gift.id}'),
                      icon: gift.icon,
                      apiBaseUrl: apiBaseUrl,
                      size: 40,
                      selected: selected,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      gift.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected ? Colors.white : OriginColors.text,
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${gift.price} $currency',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected
                            ? OriginColors.signal
                            : OriginColors.secondary,
                        fontSize: 11,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
  }
}
