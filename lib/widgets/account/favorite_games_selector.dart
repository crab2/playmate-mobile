import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/account/account_models.dart';
import '../../features/account/profile_text.dart';
import '../twitch_discovery_ui.dart';

/// 常玩游戏多选器，与 PC `FavoriteGamesSelect` 的加载、错误重试、搜索、标签移除和 10 个上限完全对齐。
class FavoriteGamesSelector extends StatefulWidget {
  const FavoriteGamesSelector({
    super.key,
    required this.options,
    required this.selectedCodes,
    required this.loading,
    required this.hasError,
    required this.disabled,
    required this.onRetry,
    required this.onToggle,
  });

  final List<FavoriteGameOption> options;
  final Set<String> selectedCodes;
  final bool loading;
  final bool hasError;
  final bool disabled;
  final VoidCallback onRetry;
  final ValueChanged<String> onToggle;

  @override
  State<FavoriteGamesSelector> createState() => _FavoriteGamesSelectorState();
}

class _FavoriteGamesSelectorState extends State<FavoriteGamesSelector> {
  final TextEditingController _searchController = TextEditingController();
  bool _open = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hasError) {
      return OutlinedButton.icon(
        key: const Key('favorite-games-retry'),
        onPressed: widget.loading || widget.disabled ? null : widget.onRetry,
        icon: const Icon(Icons.refresh_rounded, size: 17),
        label: Text(widget.loading ? '正在加载常玩游戏…' : '常玩游戏加载失败，点击重试'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 44),
          foregroundColor: OriginColors.text,
          side: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
        ),
      );
    }

    if (widget.loading) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: TwitchDiscoveryColors.pillBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: TwitchDiscoveryColors.pillBorder),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text(
              '正在加载常玩游戏…',
              style: TextStyle(color: OriginColors.secondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (widget.options.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: TwitchDiscoveryColors.pillBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: TwitchDiscoveryColors.pillBorder),
        ),
        child: const Text(
          '暂无可选游戏，请确认平台游戏档案已配置',
          style: TextStyle(color: OriginColors.muted, fontSize: 13),
        ),
      );
    }

    final selectedGames = [
      for (final option in widget.options)
        if (widget.selectedCodes.contains(option.code)) option,
    ];
    final keyword = _searchController.text.trim().toLowerCase();
    final filtered = keyword.isEmpty
        ? widget.options
        : [
            for (final option in widget.options)
              if (option.name.toLowerCase().contains(keyword) ||
                  option.code.toLowerCase().contains(keyword))
                option,
          ];
    final panelVisible = _open && !widget.disabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
          decoration: BoxDecoration(
            color: TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: panelVisible
                  ? Theme.of(context).colorScheme.primary
                  : TwitchDiscoveryColors.pillBorder,
              width: panelVisible ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: selectedGames.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 2),
                        child: Text(
                          '请选择常玩游戏（最多 $profileMaxFavoriteGames 个）',
                          style: TextStyle(
                            color: OriginColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final game in selectedGames)
                            _SelectedGameChip(
                              option: game,
                              disabled: widget.disabled,
                              onRemove: () => widget.onToggle(game.code),
                            ),
                        ],
                      ),
              ),
              const SizedBox(width: 6),
              TextButton(
                key: const Key('favorite-games-toggle'),
                onPressed: widget.disabled
                    ? null
                    : () => setState(() => _open = !_open),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: panelVisible
                      ? OriginColors.signal
                      : OriginColors.secondary,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(panelVisible ? '收起' : '选择'),
              ),
            ],
          ),
        ),
        if (panelVisible) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: OriginColors.surfaceRaised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('favorite-games-search'),
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    hintText: '搜索游戏…',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: OriginColors.secondary,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清除搜索',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded, size: 16),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '没有匹配的游戏',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: OriginColors.muted, fontSize: 12.5),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 204),
                    child: GridView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            mainAxisExtent: 38,
                          ),
                      itemBuilder: (context, index) {
                        final option = filtered[index];
                        final active = widget.selectedCodes.contains(
                          option.code,
                        );
                        return _GameOptionButton(
                          option: option,
                          active: active,
                          onTap: () => widget.onToggle(option.code),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectedGameChip extends StatelessWidget {
  const _SelectedGameChip({
    required this.option,
    required this.disabled,
    required this.onRemove,
  });

  final FavoriteGameOption option;
  final bool disabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      decoration: BoxDecoration(
        color: OriginColors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              option.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OriginColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: '移除${option.name}',
            child: InkWell(
              onTap: disabled ? null : onRemove,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: disabled ? OriginColors.muted : OriginColors.secondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GameOptionButton extends StatelessWidget {
  const _GameOptionButton({
    required this.option,
    required this.active,
    required this.onTap,
  });

  final FavoriteGameOption option;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      selected: active,
      label: option.name,
      child: Material(
        color: active ? accent.withValues(alpha: .16) : OriginColors.bgDeep,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: active ? accent : TwitchDiscoveryColors.pillBorder,
              ),
            ),
            child: Row(
              children: [
                if (active) ...[
                  Icon(Icons.check_rounded, size: 14, color: accent),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: Text(
                    option.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? accent : OriginColors.secondary,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    ),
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
