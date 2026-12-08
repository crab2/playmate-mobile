import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// Keeps long game and service names out of the horizontal filter row.
class CompanionFilter extends StatelessWidget {
  const CompanionFilter({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label, value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final active = value.isNotEmpty && value != 'RECOMMENDED' && value != 'ALL';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          final selection = await showTwitchOptionSheet<String>(
            context,
            title: label,
            selected: value,
            options: options,
          );
          if (context.mounted && selection != null && selection != value) {
            onChanged(selection);
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? TwitchDiscoveryColors.violet.withValues(alpha: .16)
                : TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? TwitchDiscoveryColors.violet
                  : TwitchDiscoveryColors.pillBorder,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: active
                            ? TwitchDiscoveryColors.violetText
                            : OriginColors.muted,
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      options[value] ?? value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: active ? Colors.white : OriginColors.text,
                        fontSize: 12,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.expand_more_rounded,
                size: 16,
                color: active
                    ? TwitchDiscoveryColors.violetText
                    : OriginColors.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
