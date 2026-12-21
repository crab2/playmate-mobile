import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/discovery/service_catalog_repository.dart';
import '../widgets/black_hole_refresh.dart';
import '../widgets/discovery_deck_stage.dart';
import '../widgets/discovery_interactions.dart';
import '../widgets/origin_ui.dart';
import '../widgets/service_consult_button.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'service_detail_screen.dart';

/// 根据快捷入口分类词（如「技术」「物资」）或精确分类键在当前可用服务类型中匹配最佳分类键；
/// 无匹配项时返回空字符串（对应「全部」）。
String matchServiceCategoryByKeyword(
  Map<String, String> categories,
  String keyword,
) {
  final target = keyword.trim();
  if (target.isEmpty || categories.isEmpty) return '';
  if (categories.containsKey(target)) return target;
  for (final entry in categories.entries) {
    if (entry.value.trim() == target) return entry.key;
  }
  for (final entry in categories.entries) {
    if (entry.value.trim().startsWith(target)) return entry.key;
  }
  for (final entry in categories.entries) {
    if (entry.value.trim().contains(target)) return entry.key;
  }
  return '';
}

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({
    super.key,
    this.initialTags = const [],
    this.initialCategoryKeyword = '',
    this.embedded = false,
  });

  final List<String> initialTags;
  final String initialCategoryKeyword;
  final bool embedded;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  static const _sorts = {
    'RECOMMENDED': '推荐',
    'SALES_DESC': '销量优先',
    'PRICE_ASC': '价格低到高',
    'PRICE_DESC': '价格高到低',
  };

  String selectedGame = '', category = '';
  final search = TextEditingController();
  ServiceFilters filters = (games: {}, categories: {});
  int filterGeneration = 0;
  String? filterError;
  String keyword = '';
  late List<String> featureTags = widget.initialTags;
  late String? _pendingCategoryKeyword =
      widget.initialCategoryKeyword.trim().isEmpty
      ? null
      : widget.initialCategoryKeyword.trim();
  String sort = 'RECOMMENDED';
  final controller = ScrollController();
  List<ClubService> items = [];
  int page = 0;
  int total = 0;
  int generation = 0;
  int _revealEpoch = 0;
  bool _galleryMode = true;
  bool loading = true;
  bool hasMore = false;
  String? error;
  Timer? debounce;

  @override
  void initState() {
    super.initState();
    controller.addListener(() {
      if (controller.position.extentAfter < 300 &&
          !loading &&
          error == null &&
          hasMore) {
        _load();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    search.dispose();
    generation++;
    super.dispose();
  }

  Future<void> _refresh() async {
    debounce?.cancel();
    _revealEpoch++;
    if (_pendingCategoryKeyword != null) {
      await _loadFilters();
      if (!mounted) return;
      await _load(reset: true);
      return;
    }
    await Future.wait([_load(reset: true), _loadFilters()]);
  }

  Future<void> _loadFilters() async {
    final state = ClubScope.of(context);
    final token = ++filterGeneration;
    try {
      final options = state.isLive
          ? await state.serviceFilters()
          : (
              games: {for (final s in state.services) s.game: s.game},
              categories: {
                for (final s in state.services) s.category: s.category,
              },
            );
      if (mounted && token == filterGeneration) {
        setState(() {
          filters = options;
          filterError = null;
          if (_pendingCategoryKeyword != null) {
            category = matchServiceCategoryByKeyword(
              options.categories,
              _pendingCategoryKeyword!,
            );
            _pendingCategoryKeyword = null;
          }
        });
      }
    } catch (e) {
      if (mounted && token == filterGeneration) {
        setState(() => filterError = '$e');
      }
    }
  }

  void _change(VoidCallback update) {
    debounce?.cancel();
    setState(() {
      update();
      _revealEpoch++;
    });
    _load(reset: true);
  }

  Future<void> _pickSort() async {
    HapticFeedback.selectionClick();
    final selection = await showTwitchOptionSheet<String>(
      context,
      title: '排序',
      selected: sort,
      options: _sorts,
    );
    if (mounted && selection != null && selection != sort) {
      _change(() => sort = selection);
    }
  }

  Future<void> _load({bool reset = false}) async {
    final state = ClubScope.of(context);
    if (!state.isLive) {
      setState(() => loading = false);
      return;
    }
    final token = ++generation;
    final nextPage = reset ? 1 : page + 1;
    setState(() {
      loading = true;
      error = null;
      if (reset) {
        items = [];
        hasMore = false;
        page = 0;
        total = 0;
      }
    });
    try {
      final result = await state.servicePage(
        keyword: keyword,
        gameCode: selectedGame,
        category: category,
        featureTags: featureTags,
        sort: sort,
        pageNo: nextPage,
      );
      if (!mounted || token != generation) return;
      setState(() {
        final unique = {for (final item in items) item.id: item};
        for (final item in result.list) {
          unique[item.id] = item;
        }
        items = unique.values.toList();
        total = result.total;
        hasMore = result.list.isNotEmpty && nextPage * 15 < total;
        page = nextPage;
      });
    } catch (failure) {
      if (mounted && token == generation) {
        setState(
          () => error = failure is ApiError ? failure.message : '服务加载失败，请重试',
        );
      }
    } finally {
      if (mounted && token == generation) setState(() => loading = false);
    }
  }

  void _search(String value) {
    debounce?.cancel();
    generation++;
    setState(() {
      keyword = value.trim();
      _revealEpoch++;
      items = [];
      total = 0;
      error = null;
      loading = true;
    });
    debounce = Timer(
      const Duration(milliseconds: 250),
      () => _load(reset: true),
    );
  }

  void _resetAll() {
    HapticFeedback.selectionClick();
    _change(() {
      search.clear();
      keyword = '';
      selectedGame = '';
      featureTags = [];
      _pendingCategoryKeyword = null;
      category = '';
      sort = 'RECOMMENDED';
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final catalog = state.isLive ? items : state.services;
    final services = state.isLive
        ? items
        : catalog
              .where(
                (s) =>
                    (selectedGame.isEmpty || s.game == selectedGame) &&
                    (category.isEmpty || s.category == category) &&
                    (featureTags.isEmpty || featureTags.any(s.tags.contains)) &&
                    [
                      s.name,
                      s.shortDescription,
                      s.description,
                      ...s.tags,
                    ].join(' ').toLowerCase().contains(keyword.toLowerCase()),
              )
              .toList();
    if (!state.isLive && sort != 'RECOMMENDED') {
      services.sort(
        (a, b) => switch (sort) {
          'SALES_DESC' => (b.soldCount ?? 0).compareTo(a.soldCount ?? 0),
          'PRICE_DESC' => b.startingPrice.compareTo(a.startingPrice),
          _ => a.startingPrice.compareTo(b.startingPrice),
        },
      );
    }
    final changed =
        keyword.isNotEmpty ||
        selectedGame.isNotEmpty ||
        featureTags.isNotEmpty ||
        category.isNotEmpty ||
        sort != 'RECOMMENDED';
    final displayCount = state.isLive ? total : services.length;
    final fullScreenDeck = _galleryMode;
    final compactHeader = _galleryMode;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 17,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [OriginColors.signal, OriginColors.accent],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '选择适合你的服务',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: OriginColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 6),
            DiscoveryViewModeToggle(
              toggleKey: const Key('services-view-toggle'),
              galleryMode: _galleryMode,
              accentColor: TwitchDiscoveryColors.serviceLime,
              onToggle: () => setState(() {
                _galleryMode = !_galleryMode;
                _revealEpoch++;
              }),
            ),
            const SizedBox(width: 6),
            _SortPillButton(
              label: _sorts[sort] ?? '推荐',
              active: sort != 'RECOMMENDED',
              onTap: _pickSort,
            ),
          ],
        ),
        SizedBox(height: compactHeader ? 6 : 8),
        Container(
          key: const Key('services-filter-panel'),
          padding: EdgeInsets.fromLTRB(
            compactHeader ? 10 : 12,
            compactHeader ? 8 : 11,
            compactHeader ? 10 : 12,
            compactHeader ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: changed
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
                controller: search,
                fieldKey: const Key('services-search'),
                hintText: '搜索名称、介绍或标签',
                compact: compactHeader,
                onChanged: _search,
                onClear: () {
                  search.clear();
                  _search('');
                },
                onFilterPressed: _pickSort,
                filterTooltip: '排序方式',
                activeFilterCount: sort == 'RECOMMENDED' ? 0 : 1,
                accentColor: TwitchDiscoveryColors.serviceLime,
              ),
              SizedBox(height: compactHeader ? 5 : 8),
              if (featureTags.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: compactHeader ? 5 : 8),
                  child: InputChip(
                    label: Text('特色标签 · ${featureTags.join('、')}'),
                    onDeleted: () => _change(() => featureTags = []),
                  ),
                ),
              _filterStrip(
                label: '游戏',
                options: filters.games,
                selected: selectedGame,
                selectedColor: TwitchDiscoveryColors.serviceLime,
                selectedTextColor: OriginColors.bgDeep,
                compact: compactHeader,
                onSelect: (v) => _change(() => selectedGame = v),
              ),
              SizedBox(height: compactHeader ? 4 : 6),
              _filterStrip(
                label: '服务类型',
                options: filters.categories,
                selected: category,
                selectedColor: OriginColors.accent,
                selectedTextColor: OriginColors.accentDeep,
                outlinedSelected: true,
                compact: compactHeader,
                onSelect: (v) => _change(() {
                  _pendingCategoryKeyword = null;
                  category = v;
                }),
              ),
              if (filterError != null)
                TextButton(
                  onPressed: _loadFilters,
                  child: Text('筛选项加载失败，点此重试 · $filterError'),
                ),
            ],
          ),
        ),
        SizedBox(height: compactHeader ? 5 : 7),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    loading && items.isEmpty && state.isLive
                        ? '正在匹配在售服务…'
                        : '共匹配到 $displayCount 个在售服务',
                    key: ValueKey(
                      loading && items.isEmpty && state.isLive
                          ? 'loading'
                          : 'count-$displayCount',
                    ),
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            if (changed)
              TactilePressScale(
                child: TextButton.icon(
                  onPressed: _resetAll,
                  icon: const Icon(Icons.restart_alt, size: 15),
                  label: const Text('重置筛选'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: TwitchDiscoveryColors.serviceLime,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: OriginColors.raised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: OriginColors.border),
                ),
                child: const Text(
                  '先聊后付 · 随时退改',
                  style: TextStyle(
                    color: OriginColors.muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: compactHeader ? 4 : 8),
      ],
    );

    Widget? statusPlaceholder({required EdgeInsetsGeometry padding}) {
      if (loading && catalog.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }
      if (error != null && catalog.isEmpty) {
        return Padding(
          padding: padding,
          child: Center(
            child: TwitchNoticeBanner(
              message: error!,
              tone: OriginColors.danger,
              icon: Icons.error_outline_rounded,
              actionLabel: '重新加载',
              onAction: () => _load(reset: true),
            ),
          ),
        );
      }
      if (services.isEmpty) {
        return Padding(
          padding: padding,
          child: Center(
            child: TwitchEmptyState(
              icon: Icons.grid_view_rounded,
              title: '暂无匹配服务',
              subtitle: changed
                  ? '调整游戏或类型筛选条件即可发现更多实战服务'
                  : '下拉呼出黑洞刷新试试看',
              accent: TwitchDiscoveryColors.serviceLime,
              actionLabel: changed ? '重置筛选' : null,
              onAction: changed ? _resetAll : null,
            ),
          ),
        );
      }
      return null;
    }

    final deckPlaceholder = statusPlaceholder(
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
    final listPlaceholder = statusPlaceholder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
    );

    final content = DiscoveryDeckViewportShell(
      scrollKey: const PageStorageKey('services-scroll'),
      scrollController: controller,
      onRefresh: _refresh,
      refreshAccentColor: BlackHoleRefreshTones.serviceAccent,
      refreshSecondaryColor: BlackHoleRefreshTones.serviceSecondary,
      fullScreenDeck: fullScreenDeck,
      header: header,
      deck: deckPlaceholder != null
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: deckPlaceholder,
                ),
              ),
            )
          : StaggeredRevealItem(
              index: 0,
              epoch: _revealEpoch,
              child: ServiceSpotlightDeck(
                services: services,
                currencyName: state.playerCurrencyName,
                hasMore: state.isLive && hasMore,
                loadingMore: loading,
                loadMoreError: error,
                onLoadMore: _load,
                onOpenService: (service) => pushScreen(
                  context,
                  ServiceDetailScreen(service: service),
                ),
              ),
            ),
      bodySlivers: [
        if (listPlaceholder != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: listPlaceholder,
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            sliver: SliverList.separated(
              itemCount: services.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final service = services[index];
                void open() => pushScreen(
                  context,
                  ServiceDetailScreen(service: service),
                );
                return StaggeredRevealItem(
                  index: index,
                  epoch: _revealEpoch,
                  child: TwitchServiceOfferCard(
                    key: ValueKey(service.id),
                    service: service,
                    currency: state.playerCurrencyName,
                    onTap: open,
                    footerActions: Row(
                      children: [
                        Expanded(
                          child: TactilePressScale(
                            child: Container(
                              height: 38,
                              decoration: BoxDecoration(
                                color: OriginColors.raised,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: OriginColors.border),
                              ),
                              child: ServiceConsultButton(
                                compact: true,
                                intent: {'scene': 1, 'productId': service.id},
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TactilePressScale(
                            hapticOnPress: true,
                            child: SizedBox(
                              height: 38,
                              child: FilledButton(
                                onPressed: open,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(44, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '立即下单',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    SizedBox(width: 3),
                                    Icon(Icons.arrow_forward_rounded, size: 14),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        if (catalog.isNotEmpty && (loading || error != null || hasMore))
          SliverToBoxAdapter(
            child: Center(
              child: loading
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    )
                  : TactilePressScale(
                      child: TextButton(
                        onPressed: _load,
                        child: Text(error ?? '加载更多'),
                      ),
                    ),
            ),
          ),
      ],
    );
    if (widget.embedded) return content;
    return AppBackdrop(
      scene: BackdropScene.find,
      initialChannel: 1,
      child: content,
    );
  }

  Widget _filterStrip({
    required String label,
    required Map<String, String> options,
    required String selected,
    required Color selectedColor,
    required Color selectedTextColor,
    required ValueChanged<String> onSelect,
    bool outlinedSelected = false,
    bool compact = false,
  }) {
    final entries = {'': '全部', ...options}.entries.toList();
    return Row(
      children: [
        SizedBox(
          width: compact ? 52 : 56,
          child: Text(
            label,
            style: TextStyle(
              color: OriginColors.muted,
              fontSize: compact ? 11.5 : 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: EdgeFadedFilterStrip(
            height: compact ? 30 : 36,
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                TactileFilterPill(
                  pillKey: ValueKey('$label-${entries[i].key}'),
                  label: entries[i].value,
                  selected: selected == entries[i].key,
                  selectedColor: selectedColor,
                  selectedTextColor: selectedTextColor,
                  outlinedSelected: outlinedSelected,
                  compact: compact,
                  onTap: () => onSelect(entries[i].key),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SortPillButton extends StatelessWidget {
  const _SortPillButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePressScale(
      pressedScale: 0.93,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: active ? OriginColors.limeSoft : OriginColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active
                    ? OriginColors.limeSoftBorder
                    : OriginColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.swap_vert_rounded,
                  size: 14,
                  color: active
                      ? OriginColors.accentDeep
                      : OriginColors.secondary,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: active
                        ? OriginColors.accentDeep
                        : OriginColors.secondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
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
