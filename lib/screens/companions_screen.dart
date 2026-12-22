import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/find_channel_refresh.dart';
import '../widgets/companion_list_card.dart';
import '../widgets/discovery_interactions.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_detail_screen.dart';

class CompanionsScreen extends StatefulWidget {
  const CompanionsScreen({
    super.key,
    this.embedded = false,
    this.scrollToTopSignal,
  });

  final bool embedded;
  final Listenable? scrollToTopSignal;

  @override
  State<CompanionsScreen> createState() => _CompanionsScreenState();
}

class _CompanionsScreenState extends State<CompanionsScreen> {
  final searchController = TextEditingController();
  String filter = '', game = '';
  Map<String, String> games = {};
  String? gameError;
  int gamesGeneration = 0;
  static const statuses = {
    '': '全部状态',
    'AVAILABLE': '可立即预约',
    'ONLINE': '在线',
    'BUSY': '服务中',
    'OFFLINE': '离线',
  };
  static const sorts = {
    'RECOMMENDED': '推荐排序',
    'RATING_DESC': '评分优先',
    'ORDERS_DESC': '接单量优先',
    'PRICE_ASC': '低价优先',
  };
  String sort = 'RECOMMENDED';
  final scrollController = ScrollController();
  Timer? debounce;
  List<Companion> items = [];
  int total = 0;
  int page = 0;
  int generation = 0;
  int _revealEpoch = 0;
  bool loading = true;
  String? error;

  void _handleScrollToTop() {
    if (!mounted) return;
    animateScrollControllerToTop(context, scrollController);
  }

  @override
  void initState() {
    super.initState();
    widget.scrollToTopSignal?.addListener(_handleScrollToTop);
    scrollController.addListener(() {
      if (scrollController.position.extentAfter < 300 &&
          !loading &&
          error == null &&
          items.length < total) {
        _load();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void didUpdateWidget(CompanionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopSignal != widget.scrollToTopSignal) {
      oldWidget.scrollToTopSignal?.removeListener(_handleScrollToTop);
      widget.scrollToTopSignal?.addListener(_handleScrollToTop);
    }
  }

  Future<void> _refresh() {
    _revealEpoch++;
    return Future.wait([_loadGames(), _load(reset: true)]);
  }

  Future<void> _loadGames() async {
    final state = ClubScope.of(context);
    final request = ++gamesGeneration;
    try {
      final options = state.isLive
          ? await state.playmates!.games()
          : {
              for (final item in state.companions)
                for (final name in item.games) name: name,
            };
      if (mounted && request == gamesGeneration) {
        setState(() {
          games = options;
          gameError = null;
        });
      }
    } catch (failure) {
      if (mounted && request == gamesGeneration) {
        setState(
          () => gameError = failure is ApiError ? failure.message : '游戏筛选暂不可用',
        );
      }
    }
  }

  void _changeFilters(void Function() change) {
    setState(() {
      change();
      _revealEpoch++;
    });
    _load(reset: true);
  }

  Future<void> _pickGameSheet() async {
    HapticFeedback.selectionClick();
    final options = {'': '全部游戏', ...games};
    final selection = await showTwitchOptionSheet<String>(
      context,
      title: '擅长游戏',
      selected: game,
      options: options,
    );
    if (mounted && selection != null && selection != game) {
      _changeFilters(() => game = selection);
    }
  }

  Future<void> _pickFilterAndSortSheet() async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TwitchDiscoveryColors.cardBg,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: OriginColors.border),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '筛选与排序',
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _changeFilters(() {
                        filter = '';
                        sort = 'RECOMMENDED';
                      });
                      setSheetState(() {});
                    },
                    child: const Text('重置'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                '当前状态',
                style: TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in statuses.entries)
                    TactileFilterPill(
                      label: entry.value,
                      selected: filter == entry.key,
                      onTap: () {
                        _changeFilters(() => filter = entry.key);
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '排序方式',
                style: TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in sorts.entries)
                    TactileFilterPill(
                      label: entry.value,
                      selected: sort == entry.key,
                      selectedColor: TwitchDiscoveryColors.serviceLime,
                      selectedTextColor: OriginColors.bgDeep,
                      onTap: () {
                        _changeFilters(() => sort = entry.key);
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _load({bool reset = false}) async {
    debounce?.cancel();
    final state = ClubScope.of(context);
    if (!state.isLive) {
      setState(() => loading = false);
      return;
    }
    final token = ++generation;
    final next = reset ? 1 : page + 1;
    setState(() {
      loading = true;
      error = null;
      if (reset) {
        items = [];
        page = 0;
        total = 0;
      }
    });
    try {
      final result = await state.companionPage(
        keyword: searchController.text.trim(),
        availability: filter,
        gameCode: game,
        sort: sort,
        pageNo: next,
      );
      if (!mounted || token != generation) return;
      setState(() {
        final unique = {for (final item in items) item.id: item};
        for (final item in result.list) {
          unique[item.id] = item;
        }
        items = unique.values.toList();
        total = result.list.isEmpty ? items.length : result.total;
        page = next;
      });
    } catch (failure) {
      if (mounted && token == generation) {
        setState(
          () => error = failure is ApiError ? failure.message : '陪玩加载失败，请重试',
        );
      }
    } finally {
      if (mounted && token == generation) setState(() => loading = false);
    }
  }

  void _search(String _) {
    debounce?.cancel();
    generation++;
    setState(() {
      loading = true;
      _revealEpoch++;
    });
    debounce = Timer(
      const Duration(milliseconds: 250),
      () => _load(reset: true),
    );
  }

  void _resetAll() {
    HapticFeedback.selectionClick();
    _changeFilters(() {
      searchController.clear();
      filter = '';
      game = '';
      sort = 'RECOMMENDED';
    });
  }

  @override
  void dispose() {
    widget.scrollToTopSignal?.removeListener(_handleScrollToTop);
    searchController.dispose();
    scrollController.dispose();
    debounce?.cancel();
    generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final keyword = searchController.text.trim().toLowerCase();
    final companions = state.isLive
        ? items
        : state.companions.where((companion) {
            final availabilityMatch = switch (filter) {
              'AVAILABLE' =>
                companion.availability == CompanionAvailability.online,
              'ONLINE' =>
                companion.availability != CompanionAvailability.offline,
              'BUSY' => companion.availability == CompanionAvailability.busy,
              'OFFLINE' =>
                companion.availability == CompanionAvailability.offline,
              _ => true,
            };
            final searchText =
                '${companion.name}${companion.games.join()}${companion.specialties.join()}'
                    .toLowerCase();
            return availabilityMatch &&
                (game.isEmpty || companion.games.contains(game)) &&
                (keyword.isEmpty || searchText.contains(keyword));
          }).toList();
    if (!state.isLive && sort != 'RECOMMENDED') {
      companions.sort(
        (a, b) => switch (sort) {
          'PRICE_ASC' => (a.hourlyPrice ?? 0).compareTo(b.hourlyPrice ?? 0),
          'ORDERS_DESC' => b.orders.compareTo(a.orders),
          _ => b.rating.compareTo(a.rating),
        },
      );
    }
    final filtered =
        searchController.text.isNotEmpty ||
        game.isNotEmpty ||
        filter.isNotEmpty ||
        sort != 'RECOMMENDED';
    final activeFilterCount =
        (game.isNotEmpty ? 1 : 0) +
        (filter.isNotEmpty ? 1 : 0) +
        (sort != 'RECOMMENDED' ? 1 : 0);
    final displayCount = state.isLive ? total : companions.length;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3.5,
              height: 16,
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.companionViolet,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                '陪玩大厅',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: OriginColors.text,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Container(
                key: ValueKey('companion-count-$displayCount'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.5,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: OriginColors.violetSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: OriginColors.violetBorder,
                  ),
                ),
                child: Text(
                  '$displayCount 位',
                  style: const TextStyle(
                    color: TwitchDiscoveryColors.violetText,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (filtered)
              TactilePressScale(
                child: TextButton.icon(
                  icon: const Icon(Icons.restart_alt, size: 15),
                  label: const Text('重置筛选'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: OriginColors.accent,
                  ),
                  onPressed: _resetAll,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          key: const Key('companions-filter-panel'),
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
          decoration: BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: filtered
                  ? OriginColors.limeSoftBorder
                  : OriginColors.border,
            ),
            boxShadow: const [
              BoxShadow(
                color: OriginColors.cardShadow,
                blurRadius: 12,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TwitchSearchToolbar(
                controller: searchController,
                fieldKey: const Key('companions-search'),
                hintText: '搜索昵称、游戏或擅长方向',
                maxLength: 64,
                onChanged: _search,
                onClear: () {
                  searchController.clear();
                  _search('');
                },
                onFilterPressed: _pickFilterAndSortSheet,
                filterTooltip: '筛选与排序',
                activeFilterCount: activeFilterCount,
                accentColor: OriginColors.accent,
              ),
              const SizedBox(height: 8),
              EdgeFadedFilterStrip(
                height: 36,
                children: [
                  TactileFilterPill(
                    pillKey: const Key('companion-games'),
                    label: game.isEmpty ? '全部游戏' : (games[game] ?? game),
                    selected: game.isNotEmpty,
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    leadingIcon: Icons.sports_esports_rounded,
                    trailingIcon: Icons.expand_more_rounded,
                    onTap: _pickGameSheet,
                  ),
                  const SizedBox(width: 6),
                  TactileFilterPill(
                    label: '在线可约',
                    selected: filter == 'AVAILABLE',
                    selectedColor: OriginColors.signal,
                    selectedTextColor: OriginColors.ink,
                    onTap: () => _changeFilters(
                      () => filter = filter == 'AVAILABLE' ? '' : 'AVAILABLE',
                    ),
                  ),
                  const SizedBox(width: 6),
                  TactileFilterPill(
                    label: '高评分',
                    selected: sort == 'RATING_DESC',
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    onTap: () => _changeFilters(
                      () => sort = sort == 'RATING_DESC'
                          ? 'RECOMMENDED'
                          : 'RATING_DESC',
                    ),
                  ),
                  const SizedBox(width: 6),
                  TactileFilterPill(
                    label: '接单多',
                    selected: sort == 'ORDERS_DESC',
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    onTap: () => _changeFilters(
                      () => sort = sort == 'ORDERS_DESC'
                          ? 'RECOMMENDED'
                          : 'ORDERS_DESC',
                    ),
                  ),
                  const SizedBox(width: 6),
                  TactileFilterPill(
                    label: '低价起',
                    selected: sort == 'PRICE_ASC',
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    onTap: () => _changeFilters(
                      () => sort = sort == 'PRICE_ASC'
                          ? 'RECOMMENDED'
                          : 'PRICE_ASC',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (gameError != null)
          Row(
            children: [
              Expanded(child: Text(gameError!)),
              TextButton(
                onPressed: _loadGames,
                child: const Text('重试筛选'),
              ),
            ],
          ),
        const SizedBox(height: 10),
      ],
    );

    final content = FindChannelPullToRefresh(
      channel: FindRefreshChannel.companions,
      onRefresh: _refresh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: header,
          ),
          Expanded(
            child: CustomScrollView(
              key: const PageStorageKey('companions-scroll'),
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              slivers: [
                if (loading && companions.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (error != null && companions.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: TwitchNoticeBanner(
                          message: error!,
                          tone: OriginColors.danger,
                          icon: Icons.error_outline_rounded,
                          actionLabel: '重新加载',
                          onAction: () => _load(reset: true),
                        ),
                      ),
                    ),
                  )
                else if (companions.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: TwitchEmptyState(
                          icon: Icons.sports_esports_rounded,
                          title: '没有匹配的陪玩，换个条件试试',
                          subtitle: filtered ? '可以放宽状态或游戏限制查看全部在线陪玩' : null,
                          accent: TwitchDiscoveryColors.companionViolet,
                          actionLabel: filtered ? '重置筛选' : null,
                          onAction: filtered ? _resetAll : null,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    sliver: SliverList.separated(
                      itemCount: companions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) => StaggeredRevealItem(
                        index: index,
                        epoch: _revealEpoch,
                        child: CompanionListItemCard(
                          key: Key('companion-${companions[index].id}'),
                          companion: companions[index],
                          onTap: () => pushScreen(
                            context,
                            CompanionDetailScreen(companion: companions[index]),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (state.isLive && companions.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          if (error != null)
                            Text(
                              error!,
                              style: const TextStyle(color: OriginColors.warning),
                            ),
                          if (loading)
                            const LinearProgressIndicator()
                          else if (error != null || items.length < total)
                            TactilePressScale(
                              child: TextButton(
                                onPressed: _load,
                                child: Text(error == null ? '加载更多陪玩' : '重试加载'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return AppBackdrop(
      scene: BackdropScene.find,
      initialChannel: 2,
      child: content,
    );
  }
}
