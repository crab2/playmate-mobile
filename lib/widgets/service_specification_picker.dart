import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// Select an existing SKU by its ordered dimensions. Later choices are
/// reconciled only against the remaining published rows.
class ServiceSpecificationPicker extends StatelessWidget {
  const ServiceSpecificationPicker({
    super.key,
    required this.skus,
    required this.order,
    required this.selected,
    required this.onChanged,
    this.exactLevel = false,
  });
  final List<ServiceSku> skus;
  final List<String> order;
  final ServiceSku? selected;
  final bool exactLevel;
  final ValueChanged<ServiceSku> onChanged;

  @override
  Widget build(BuildContext context) {
    if (skus.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text(
          '当前服务暂无可购买规格',
          style: TextStyle(color: OriginColors.secondary),
        ),
      );
    }
    final dimensions = <String, String>{
      for (final row in skus)
        for (final o in row.options) o.dimension: o.label,
    };
    final ordered = {
      ...order.where(dimensions.containsKey),
      ...dimensions.keys,
    }.toList();
    List<ServiceSku> matches = skus;
    final rows = <Widget>[];
    String? value(ServiceSku? sku, String id) =>
        sku?.options.where((o) => o.dimension == id).firstOrNull?.value;
    void pick(List<ServiceSku> pool, String id, String next) {
      var possible = pool.where((s) => value(s, id) == next).toList();
      for (final later in ordered.skip(ordered.indexOf(id) + 1)) {
        final preferred = possible
            .where((s) => value(s, later) == value(selected, later))
            .toList();
        if (preferred.isNotEmpty) possible = preferred;
      }
      onChanged(possible.first);
    }

    for (final dim in ordered) {
      final pool = matches;
      final opts = {
        for (final s in pool)
          for (final o in s.options)
            if (o.dimension == dim) o.value: o.text,
      };
      final current = value(selected, dim);
      rows.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              exactLevel && dim == r'$level' ? '技术等级' : dimensions[dim]!,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in opts.entries)
                  _SpecOptionPill(
                    key: ValueKey('spec-$dim-${entry.key}'),
                    label: exactLevel && dim == r'$level'
                        ? entry.value.replaceFirst(RegExp(r'及以上$'), '')
                        : entry.value,
                    selected: entry.key == current,
                    onTap: () => pick(pool, dim, entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
      if (current == null) break;
      matches = pool.where((s) => value(s, dim) == current).toList();
    }
    if (selected != null && matches.length > 1) {
      rows.add(
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in matches)
              _SpecOptionPill(
                label: '商品规格 ${matches.indexOf(s) + 1} · ${s.price}',
                selected: selected!.id == s.id,
                onTap: () => onChanged(s),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _SpecOptionPill extends StatelessWidget {
  const _SpecOptionPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? OriginColors.signal.withValues(alpha: .15)
                  : TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected
                    ? OriginColors.signal
                    : TwitchDiscoveryColors.pillBorder,
                width: selected ? 1.3 : 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: OriginColors.signal,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : OriginColors.secondary,
                    fontSize: 13,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
