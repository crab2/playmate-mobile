import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/booking_slot.dart';
import '../widgets/companion_filters.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_detail_screen.dart';

class ServiceCandidatePicker extends StatefulWidget {
  const ServiceCandidatePicker({
    super.key,
    required this.state,
    required this.service,
    required this.sku,
    required this.schedule,
    this.selectedId,
    this.team,
    this.requireFullTeam = false,
  });

  final ClubState state;
  final ClubService service;
  final ServiceSku sku;
  final String schedule;
  final String? selectedId;
  final List<Companion>? team;
  final bool requireFullTeam;

  @override
  State<ServiceCandidatePicker> createState() => _ServiceCandidatePickerState();
}

class _ServiceCandidatePickerState extends State<ServiceCandidatePicker> {
  late final picked = {
    for (final member in widget.team ?? const <Companion>[]) member.id: member,
  };
  List<Companion> items = [];
  int total = 0;
  int page = 1;
  int generation = 0;
  bool loading = true;
  String? error;
  String query = '';
  String status = 'ALL';
  String sort = 'RECOMMENDED';
  Timer? debounce;
  final searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchController.dispose();
    generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.state.serviceCandidates(
        service: widget.service,
        sku: widget.sku,
        schedule: widget.schedule,
        keyword: query,
        status: status,
        sort: sort,
        pageNo: page,
      );
      if (!mounted || request != generation) return;
      setState(() {
        items = result.list;
        total = result.total;
      });
    } catch (failure) {
      if (!mounted || request != generation) return;
      setState(() {
        error = failure is ApiError ? failure.message : '陪玩加载失败，请重试';
        items = [];
      });
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  void _search(String value) {
    debounce?.cancel();
    generation++;
    setState(() {
      query = value;
      page = 1;
      loading = true;
    });
    debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  @override
  Widget build(BuildContext context) {
    final immediate = parseBookingSlot(widget.schedule).isImmediate;
    final statusOptions = {
      'ALL': '全部状态',
      'AVAILABLE_NOW': '当前可接单',
      if (!immediate) 'ONLINE_RESERVABLE': '在线可预约',
      if (!immediate) 'OFFLINE_RESERVABLE': '离线可预约',
    };
    const sortOptions = {
      'RECOMMENDED': '推荐排序',
      'RATING_DESC': '评分最高',
      'ORDER_COUNT_DESC': '接单最多',
    };
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 3.5,
                  height: 16,
                  decoration: BoxDecoration(
                    color: OriginColors.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '指定陪玩',
                        style: TextStyle(
                          color: OriginColors.text,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.sku.name} · ${widget.schedule}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.team != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: OriginColors.limeSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: OriginColors.limeSoftBorder),
                    ),
                    child: Text(
                      '已选 ${picked.length}/${widget.sku.members} 人',
                      style: const TextStyle(
                        color: OriginColors.accentDeep,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TwitchSearchToolbar(
              controller: searchController,
              fieldKey: const Key('candidate-search'),
              hintText: '搜索昵称或标签',
              accentColor: OriginColors.accent,
              onChanged: _search,
              onClear: () {
                searchController.clear();
                _search('');
              },
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: CompanionFilter(
                    label: '状态',
                    value: status,
                    options: statusOptions,
                    onChanged: (v) {
                      setState(() {
                        status = v;
                        page = 1;
                      });
                      _load();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CompanionFilter(
                    label: '排序',
                    value: sort,
                    options: sortOptions,
                    onChanged: (v) {
                      setState(() {
                        sort = v;
                        page = 1;
                      });
                      _load();
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                Text(
                  '$total 位符合当前服务规格与档期',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: OriginColors.divider),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: TwitchEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: '陪玩列表加载失败',
                        subtitle: error!,
                        accent: OriginColors.danger,
                        actionLabel: '重新加载',
                        onAction: _load,
                      ),
                    ),
                  )
                : items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: TwitchEmptyState(
                        icon: Icons.person_search_rounded,
                        title: '暂无符合条件的陪玩',
                        subtitle: '可尝试调整状态筛选或清空搜索关键词。',
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final price = item.skuPrices[widget.sku.id];
                      final eligible =
                          item.id.isNotEmpty &&
                          price != null &&
                          !widget.state.isOwnCompanion(item) &&
                          (immediate
                              ? item.availability ==
                                    CompanionAvailability.online
                              : item.scheduledSlotAvailable == true);
                      final selected =
                          picked.containsKey(item.id) ||
                          item.id == widget.selectedId;
                      return _CandidateCard(
                        key: Key('candidate-${item.id}'),
                        item: item,
                        price: price,
                        currency: widget.state.playerCurrencyName,
                        eligible: eligible,
                        selected: selected,
                        multiPick: widget.team != null,
                        onOpenDetail: () => pushScreen(
                          context,
                          CompanionDetailScreen(companion: item),
                        ),
                        onTap: !eligible
                            ? null
                            : () {
                                if (widget.team == null) {
                                  Navigator.pop(context, item);
                                  return;
                                }
                                setState(() {
                                  if (picked.remove(item.id) != null) return;
                                  if (widget.sku.members == 1) picked.clear();
                                  if (picked.length < widget.sku.members) {
                                    picked[item.id] = item;
                                  } else {
                                    showOriginMessage(context, '已选满当前规格人数');
                                  }
                                });
                              },
                      );
                    },
                  ),
          ),
          if (total > 15 || page > 1 || widget.team != null)
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: OriginColors.divider)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (total > 15 || page > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: '上一页',
                          onPressed: loading || page == 1
                              ? null
                              : () {
                                  page--;
                                  _load();
                                },
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text(
                          '第 $page / ${((total + 14) ~/ 15).clamp(1, 99999)} 页',
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        IconButton(
                          tooltip: '下一页',
                          onPressed: loading || page * 15 >= total
                              ? null
                              : () {
                                  page++;
                                  _load();
                                },
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  if (widget.team != null) ...[
                    if (picked.isNotEmpty) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in picked.values)
                            InputChip(
                              label: Text(
                                p.name,
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              backgroundColor: OriginColors.limeSoft.withValues(
                                alpha: .55,
                              ),
                              side: const BorderSide(
                                color: OriginColors.limeSoftBorder,
                              ),
                              deleteIconColor: OriginColors.secondary,
                              onDeleted: () =>
                                  setState(() => picked.remove(p.id)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed:
                            picked.isEmpty ||
                                (widget.requireFullTeam &&
                                    picked.length != widget.sku.members)
                            ? null
                            : () =>
                                  Navigator.pop(context, picked.values.toList()),
                        style: FilledButton.styleFrom(
                          backgroundColor: OriginColors.signal,
                          foregroundColor: OriginColors.ink,
                          side: const BorderSide(
                            color: OriginColors.limeBorder,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        child: Text(
                          '确认选择（${picked.length}/${widget.sku.members}）',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({
    super.key,
    required this.item,
    required this.price,
    required this.currency,
    required this.eligible,
    required this.selected,
    required this.multiPick,
    required this.onOpenDetail,
    required this.onTap,
  });

  final Companion item;
  final int? price;
  final String currency;
  final bool eligible;
  final bool selected;
  final bool multiPick;
  final VoidCallback onOpenDetail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final online = item.availability == CompanionAvailability.online;
    final busy = item.availability == CompanionAvailability.busy;
    final statusColor = online
        ? OriginColors.success
        : busy
        ? OriginColors.warning
        : OriginColors.muted;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: eligible ? 1 : .48,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: selected
                ? OriginColors.limeSoft.withValues(alpha: .55)
                : OriginColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? OriginColors.accent
                  : TwitchDiscoveryColors.pillBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    height: 62,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: TwitchDiscoveryColors.pillBorder,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: OriginMedia.forCompanion(
                                item,
                                alignment: const Alignment(0, -0.25),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: OriginColors.raised,
                                width: 1.8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.statusLabel,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (item.specialties.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.specialties.take(2).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: OriginColors.warning,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              item.rating > 0
                                  ? item.rating.toStringAsFixed(1)
                                  : '—',
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const Spacer(),
                            if (!multiPick)
                              Text(
                                price == null ? '暂无报价' : '$price $currency',
                                style: TextStyle(
                                  color: price == null
                                      ? OriginColors.muted
                                      : OriginColors.accent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (multiPick || selected)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? OriginColors.signal
                              : Colors.transparent,
                          border: Border.all(
                            color: selected
                                ? OriginColors.accent
                                : OriginColors.borderInput,
                            width: 1.6,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: OriginColors.bgDeep,
                              )
                            : null,
                      ),
                    ),
                  IconButton(
                    tooltip: '查看陪玩主页',
                    onPressed: onOpenDetail,
                    icon: const Icon(
                      Icons.info_outline_rounded,
                      size: 19,
                      color: OriginColors.secondary,
                    ),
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
