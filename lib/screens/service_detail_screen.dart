import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/api/api_error.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/booking_slot.dart';
import '../features/orders/companion_booking.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'demand_form_screen.dart';
import 'auth_gate.dart';
import 'service_candidate_picker.dart';
import 'published_service_checkout.dart';

class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({
    super.key,
    required this.service,
    this.initialCompanion,
    this.initialSchedule,
    this.initialSkuId,
    this.recommendationMessageId,
  });

  final ClubService service;
  final Companion? initialCompanion;
  final String? initialSchedule, initialSkuId, recommendationMessageId;

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  late ClubService service;
  int skuIndex = 0;
  Companion? selectedCompanion;
  String fulfillment = 'AUTO_MATCH';
  String? schedule;
  bool loading = true;
  String? loadError;
  DateTime openedAt = DateTime.now();
  bool get fromCompanion => widget.initialCompanion != null;
  Companion? bookingCompanion;

  Object? _viewOwner;
  bool _scopeReady = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ClubScope.maybeOf(context)?.noticeSession;
    if (_scopeReady && scope != _viewOwner) {
      loading = true;
      loadError = null;
      service = widget.service;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _hydrate();
      });
    }
    _viewOwner = scope;
    _scopeReady = true;
  }

  @override
  void initState() {
    super.initState();
    service = widget.service;
    selectedCompanion = widget.initialCompanion;
    bookingCompanion = widget.initialCompanion;
    if (selectedCompanion != null) fulfillment = 'DESIGNATED_PLAYMATE';
    WidgetsBinding.instance.addPostFrameCallback((_) => _hydrate());
  }

  List<Companion> get _catalog {
    return ClubScope.maybeOf(context)?.companions ?? MockData.companions;
  }

  Future<void> _hydrate() async {
    final state = ClubScope.maybeOf(context);
    final owner = state?.noticeSession;
    if (state == null || !state.isLive) {
      setState(() => loading = false);
      return;
    }
    if (fromCompanion && !state.authenticated) {
      setState(() {
        loading = false;
        loadError = '请先登录后查看陪玩服务';
      });
      return;
    }
    setState(() {
      loading = true;
      loadError = null;
      openedAt = DateTime.now();
    });
    try {
      final selectedId = service.skus.isNotEmpty
          ? service.skus[skuIndex].id
          : '';
      final detail = await state.hydrateService(widget.service, strict: true);
      if (detail.id != widget.service.id) {
        throw const ApiError('服务信息不匹配，请重新进入', kind: ApiErrorKind.protocol);
      }
      final initial = widget.initialCompanion;
      final profile = initial == null
          ? null
          : await state.playmates!.bookingProfile(initial.id, detail);
      if (!mounted || owner != state.noticeSession) return;
      setState(() {
        service = detail;
        bookingCompanion = profile;
        selectedCompanion = profile;
        final index = detail.skus.indexWhere(
          (item) =>
              item.id == selectedId &&
              item.available &&
              (profile == null || profile.quoteFor(detail.id, item.id) != null),
        );
        final first = detail.skus.indexWhere(
          (item) =>
              item.available &&
              (profile == null || profile.quoteFor(detail.id, item.id) != null),
        );
        skuIndex = index >= 0
            ? index
            : first >= 0
            ? first
            : 0;
        final schedules = _scheduleOptions(detail);
        if (!schedules.contains(schedule)) {
          schedule = schedules.contains(widget.initialSchedule)
              ? widget.initialSchedule
              : schedules.firstOrNull;
        }
        if (profile != null &&
            !(profile.serviceIds?.contains(detail.id) ?? false)) {
          loadError = 'TA已下架此服务，请返回选择其他服务';
        } else if (profile != null && first < 0) {
          loadError = 'TA暂无此服务的有效规格报价，请返回重新选择';
        }
      });
    } catch (error) {
      if (mounted && owner == state.noticeSession) {
        setState(
          () => loadError = error is ApiError ? error.message : '服务详情加载失败，请重试',
        );
      }
    } finally {
      if (mounted && owner == state.noticeSession) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!loading &&
        loadError == null &&
        service.productDefinitionVersion != null) {
      return PublishedServiceCheckout(
        service: service,
        fixedCompanion: bookingCompanion,
        initialSkuId: widget.initialSkuId,
        initialSchedule: widget.initialSchedule,
        recommendationMessageId: widget.recommendationMessageId,
      );
    }
    final scheduleOptions = _scheduleOptions(service);
    schedule ??= scheduleOptions.contains(widget.initialSchedule)
        ? widget.initialSchedule
        : scheduleOptions.firstOrNull;
    if (!scheduleOptions.contains(schedule)) {
      schedule = scheduleOptions.firstOrNull;
    }
    final compatibleCompanions = _catalog
        .where(
          (item) =>
              item.games.contains(service.game) ||
              item.games.contains('不限游戏') ||
              service.game == '不限游戏',
        )
        .toList();
    final sku = service.skus.isEmpty ? null : service.skus[skuIndex];
    final companion = selectedCompanion;
    final live = ClubScope.maybeOf(context)?.isLive ?? false;
    final currency = ClubScope.maybeOf(context)?.playerCurrencyName ?? '钻石';
    final audition = fulfillment == 'AUDITION';
    final price = companion == null
        ? sku?.price
        : companion.quoteFor(service.id, sku?.id);
    final ready =
        !loading &&
        loadError == null &&
        sku != null &&
        sku.available &&
        schedule != null &&
        !(companion != null &&
            (ClubScope.maybeOf(context)?.isOwnCompanion(companion) ?? false)) &&
        (!live || service.detailsLoaded) &&
        (fulfillment != 'DESIGNATED_PLAYMATE' ||
            (companion != null && (!live || price != null)));
    return DetailScaffold(
      title: '服务详情',
      scene: BackdropScene.find,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          _ServiceHero(service: service),
          if (loading)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (loadError != null) ...[
            const SizedBox(height: 12),
            TwitchCard(
              backgroundColor: OriginColors.warning.withValues(alpha: .08),
              borderColor: OriginColors.warning.withValues(alpha: .45),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: OriginColors.warning,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      loadError!,
                      style: const TextStyle(
                        color: OriginColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      if (fromCompanion && !await ensureSignedIn(context)) {
                        return;
                      }
                      if (mounted) await _hydrate();
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('重新加载'),
                  ),
                ],
              ),
            ),
          ],
          const TwitchSectionHeader(
            title: '选择服务规格',
            accent: TwitchDiscoveryColors.serviceLime,
          ),
          if (!loading && service.skus.isEmpty)
            const TwitchCard(
              child: Text(
                '当前服务暂无可购买规格',
                style: TextStyle(color: OriginColors.secondary),
              ),
            ),
          ...List.generate(service.skus.length, (index) {
            final item = service.skus[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SelectionTile(
                selected: skuIndex == index,
                enabled:
                    item.available &&
                    !loading &&
                    (!live ||
                        !fromCompanion ||
                        companion?.quoteFor(service.id, item.id) != null),
                title: item.name,
                subtitle: item.description,
                trailing: audition
                    ? ''
                    : fromCompanion && live
                    ? companion?.quoteFor(service.id, item.id) == null
                          ? '暂无报价'
                          : '${companion!.quoteFor(service.id, item.id)} $currency'
                    : '${item.price} $currency',
                onTap: () => setState(() {
                  skuIndex = index;
                  if (!fromCompanion) selectedCompanion = null;
                }),
              ),
            );
          }),
          const TwitchSectionHeader(title: '下单方式', accent: OriginColors.accent),
          if (fromCompanion)
            TwitchCard(
              backgroundColor: OriginColors.limeWash,
              borderColor: OriginColors.limeSoftBorder,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: OriginMedia.forCompanion(
                        companion ?? widget.initialCompanion!,
                        alignment: const Alignment(0, -0.25),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '指定陪玩 · ${companion?.name ?? widget.initialCompanion!.name}',
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          companion != null &&
                                  (ClubScope.maybeOf(
                                        context,
                                      )?.isOwnCompanion(companion) ??
                                      false)
                              ? '不能预约自己的陪玩身份'
                              : '提交不扣款，接单后确认报价并支付',
                          style: TextStyle(
                            color:
                                companion != null &&
                                    (ClubScope.maybeOf(
                                          context,
                                        )?.isOwnCompanion(companion) ??
                                        false)
                                ? OriginColors.warning
                                : OriginColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: TwitchDiscoveryColors.supportMint,
                  ),
                ],
              ),
            )
          else ...[
            _SelectionTile(
              selected: fulfillment == 'AUTO_MATCH',
              enabled: !loading,
              title: '系统匹配',
              subtitle: '匹配成功后确认陪玩报价，再支付',
              trailing: '系统匹配',
              onTap: () => setState(() {
                fulfillment = 'AUTO_MATCH';
                selectedCompanion = null;
              }),
            ),
            const SizedBox(height: 10),
            _SelectionTile(
              selected: audition,
              enabled: service.instantAvailable && !loading,
              title: '试音下单',
              subtitle: service.instantAvailable
                  ? '立即试音，选定陪玩后确认实时报价'
                  : '当前服务不支持立即试音',
              trailing: '不预扣款',
              onTap: () => setState(() {
                fulfillment = 'AUDITION';
                selectedCompanion = null;
                schedule = '立即开始';
              }),
            ),
            const SizedBox(height: 10),
            _CompanionSelector(
              companion: companion,
              game: service.game,
              resultCount: live ? null : compatibleCompanions.length,
              onTap: () => _showCompanionPicker(compatibleCompanions),
            ),
            if (fulfillment == 'DESIGNATED_PLAYMATE' && companion == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  '请选择当前规格和时间下可接单的陪玩',
                  style: TextStyle(
                    color: OriginColors.warning,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
          const TwitchSectionHeader(
            title: '开始时间',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (scheduleOptions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      '未来两周暂无可接单时段',
                      style: TextStyle(
                        color: OriginColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                DropdownButtonFormField<String>(
                  key: ValueKey('schedule-$schedule'),
                  initialValue: schedule,
                  isExpanded: true,
                  menuMaxHeight: 360,
                  dropdownColor: TwitchDiscoveryColors.cardBg,
                  items: scheduleOptions
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: audition || loading || scheduleOptions.isEmpty
                      ? null
                      : (value) => setState(() {
                          schedule = value;
                          if (!fromCompanion) selectedCompanion = null;
                        }),
                  decoration: InputDecoration(
                    labelText: '立即开始 / 预约时间',
                    filled: true,
                    fillColor: OriginColors.raised,
                    prefixIcon: const Icon(
                      Icons.schedule_rounded,
                      color: TwitchDiscoveryColors.supportMint,
                      size: 19,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: TwitchDiscoveryColors.supportMint,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardBg,
            borderColor: TwitchDiscoveryColors.pillBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: TwitchDiscoveryColors.supportMint.withValues(
                          alpha: .12,
                        ),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: TwitchDiscoveryColors.supportMint,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '服务边界',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: OriginColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  '玩家本人全程参与并操作自己的账号。陪玩不会索取账号、密码、验证码或远程登录，不代打，不承诺段位或胜率。',
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12.5,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: TwitchBottomActionBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    audition
                        ? '提交不扣款'
                        : companion == null
                        ? '预计指导价'
                        : '陪玩规格参考价',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    audition
                        ? '先试音'
                        : price == null
                        ? '待确认报价'
                        : '$price $currency',
                    style: const TextStyle(
                      color: OriginColors.accent,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 160,
              child: PrimaryButton(
                label: '填写需求',
                icon: Icons.edit_note_rounded,
                onPressed: !ready
                    ? null
                    : () => _continueCheckout(
                        sku,
                        companion,
                        price ?? sku.price,
                        audition,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _scheduleOptions(ClubService service) {
    final live = ClubScope.maybeOf(context)?.isLive ?? false;
    if (live && fromCompanion) {
      return companionBookingSlots(
        bookingCompanion ?? widget.initialCompanion!,
        instantAvailable: service.instantAvailable,
        now: openedAt,
      );
    }
    final slots = live
        ? availableBookingSlots(
            instantAvailable: service.instantAvailable,
            now: openedAt,
          )
        : resolveBookingSlots(service.schedule)
              .where((item) => service.instantAvailable || !item.contains('立即'))
              .toList();
    final initialSchedule = widget.initialSchedule;
    if (slots.isEmpty) {
      return availableBookingSlots(
        instantAvailable: service.instantAvailable,
        now: openedAt,
      );
    }
    if (initialSchedule == null || slots.contains(initialSchedule)) {
      return slots;
    }
    if (live) {
      try {
        final initial = parseBookingSlot(initialSchedule, now: openedAt);
        if (isFutureBooking(initial, now: openedAt) &&
            (!initial.isImmediate || service.instantAvailable)) {
          return [initialSchedule, ...slots];
        }
      } on FormatException {
        /* Invalid legacy schedule labels must be reselected. */
      }
      return slots;
    }
    return [initialSchedule, ...slots];
  }

  Future<void> _continueCheckout(
    ServiceSku sku,
    Companion? companion,
    int price,
    bool audition,
  ) async {
    if (!await ensureSignedIn(context) || !mounted) return;
    final state = ClubScope.of(context);
    if (companion != null && state.isOwnCompanion(companion)) {
      showOriginMessage(context, '不能预约自己的陪玩身份');
      return;
    }
    if (state.isLive) {
      final slot = parseBookingSlot(schedule!);
      if (!isFutureBooking(slot) ||
          (fromCompanion && !isCompanionAvailableAt(companion!, slot))) {
        showOriginMessage(context, '所选档期已失效，请重新选择');
        await _hydrate();
        return;
      }
    }
    if (!mounted) return;
    await pushScreen(
      context,
      DemandFormScreen(
        service: service,
        sku: sku,
        schedule: schedule!,
        companion: companion,
        estimatedPrice: price,
        homepagePlaymateId: fromCompanion ? companion?.id : null,
        purchaseMode: audition ? 'AUDITION' : 'DIRECT',
      ),
    );
  }

  Future<void> _showCompanionPicker(List<Companion> companions) async {
    if (loading || loadError != null || service.skus.isEmpty) return;
    final state = ClubScope.maybeOf(context);
    if (state?.isLive ?? false) {
      if (!await ensureSignedIn(context) || !mounted) return;
      final selected = await showTwitchModalSheet<Companion>(
        context,
        builder: (_) => FractionallySizedBox(
          heightFactor: .9,
          child: ServiceCandidatePicker(
            state: state!,
            service: service,
            sku: service.skus[skuIndex],
            schedule: schedule!,
            selectedId: selectedCompanion?.id,
          ),
        ),
      );
      if (!mounted || selected == null) return;
      setState(() {
        selectedCompanion = selected;
        fulfillment = 'DESIGNATED_PLAYMATE';
      });
      return;
    }
    final selected = await showTwitchModalSheet<Companion>(
      context,
      builder: (context) => FractionallySizedBox(
        heightFactor: .9,
        child: _CompanionPickerSheet(
          companions: companions,
          selectedCompanionId: selectedCompanion?.id,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      selectedCompanion = selected;
      fulfillment = 'DESIGNATED_PLAYMATE';
    });
  }
}

class _ServiceHero extends StatelessWidget {
  const _ServiceHero({required this.service});

  final ClubService service;

  @override
  Widget build(BuildContext context) {
    return Surface(
      key: const Key('service-hero'),
      color: TwitchDiscoveryColors.cardBg,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            child: SizedBox(
              height: 196,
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
                        colors: [
                          Color(0x140F172A),
                          Color(0x380F172A),
                          Color(0xAD0F172A),
                        ],
                        stops: [0, .5, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: service.featured
                        ? const TwitchLiveBadge(
                            label: '热门首选',
                            background: TwitchDiscoveryColors.liveHot,
                          )
                        : TwitchFrostedStatPill(
                            icon: Icons.sports_esports_rounded,
                            iconColor: TwitchDiscoveryColors.serviceLime,
                            label: service.game,
                          ),
                  ),
                  if (service.soldCount != null)
                    Positioned(
                      right: 12,
                      top: 12,
                      child: TwitchFrostedStatPill(
                        icon: Icons.local_fire_department_rounded,
                        iconColor: TwitchDiscoveryColors.liveHot,
                        label: '已售 ${service.soldCount}',
                      ),
                    ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: OriginColors.limeWash.withValues(
                                alpha: .95,
                              ),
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
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (service.primaryCategory.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          TwitchFrostedStatPill(label: service.primaryCategory),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 20,
                    height: 1.25,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  service.description,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                if (service.tags.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: service.tags
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: TwitchDiscoveryColors.pillBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: OriginColors.border),
                            ),
                            child: Text(
                              tag,
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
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

class _CompanionSelector extends StatelessWidget {
  const _CompanionSelector({
    required this.companion,
    required this.game,
    required this.resultCount,
    required this.onTap,
  });

  final Companion? companion;
  final String game;
  final int? resultCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = companion != null;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: selected ? OriginColors.limeWash : OriginColors.surface,
          border: Border.all(
            color: selected
                ? OriginColors.accent
                : TwitchDiscoveryColors.pillBorder,
            width: selected ? 1.3 : 1.0,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: InkWell(
          key: const Key('open-companion-picker'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (companion != null)
                  Container(
                    width: 52,
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: OriginColors.limeSoftBorder),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: OriginMedia.forCompanion(
                        companion!,
                        alignment: const Alignment(0, -0.25),
                        semanticLabel: '已选陪玩 ${companion!.name}',
                      ),
                    ),
                  )
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: OriginColors.limeSoft,
                      border: Border.all(color: OriginColors.limeSoftBorder),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.groups_2_rounded,
                      size: 22,
                      color: OriginColors.accentDeep,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        companion?.name ?? '选择指定陪玩',
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        companion == null
                            ? resultCount == null
                                  ? '当前规格与档期下的可接单陪玩'
                                  : '$resultCount 位陪玩支持$game'
                            : '${companion!.statusLabel} · 评分 ${companion!.rating}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? OriginColors.accentDeep
                              : OriginColors.secondary,
                          fontSize: 12,
                          height: 1.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (companion != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          companion!.specialties.take(2).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OriginColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selected ? '更换' : '选择',
                      style: const TextStyle(
                        color: OriginColors.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: OriginColors.accent,
                      size: 18,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _CompanionFilter { all, available, topRated }

class _CompanionPickerSheet extends StatefulWidget {
  const _CompanionPickerSheet({
    required this.companions,
    required this.selectedCompanionId,
  });

  final List<Companion> companions;
  final String? selectedCompanionId;

  @override
  State<_CompanionPickerSheet> createState() => _CompanionPickerSheetState();
}

class _CompanionPickerSheetState extends State<_CompanionPickerSheet> {
  final searchController = TextEditingController();
  String query = '';
  _CompanionFilter filter = _CompanionFilter.all;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredCompanions();
    return SafeArea(
      key: const Key('companion-picker-sheet'),
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
            child: Row(
              children: [
                Container(
                  width: 3.5,
                  height: 16,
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '选择陪玩',
                        style: TextStyle(
                          color: OriginColors.text,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.companions.length} 位陪玩适配当前服务',
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TwitchSearchToolbar(
              controller: searchController,
              fieldKey: const Key('companion-search-field'),
              hintText: '搜索昵称、擅长方向或游戏',
              accentColor: OriginColors.accent,
              onChanged: (value) => setState(() => query = value.trim()),
              onClear: () {
                searchController.clear();
                setState(() => query = '');
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: OriginColors.muted,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '筛选',
                      style: TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      TwitchCategoryPill(
                        key: const Key('companion-filter-all'),
                        label: '全部',
                        selected: filter == _CompanionFilter.all,
                        selectedColor: OriginColors.accent,
                        selectedTextColor: OriginColors.accentDeep,
                        outlinedSelected: true,
                        onTap: () =>
                            setState(() => filter = _CompanionFilter.all),
                      ),
                      TwitchCategoryPill(
                        key: const Key('companion-filter-available'),
                        label: '可约',
                        selected: filter == _CompanionFilter.available,
                        selectedColor: OriginColors.signal,
                        selectedTextColor: OriginColors.ink,
                        onTap: () =>
                            setState(() => filter = _CompanionFilter.available),
                      ),
                      TwitchCategoryPill(
                        key: const Key('companion-filter-top-rated'),
                        label: '4.9 分+',
                        selected: filter == _CompanionFilter.topRated,
                        selectedColor: OriginColors.accent,
                        selectedTextColor: OriginColors.accentDeep,
                        outlinedSelected: true,
                        onTap: () =>
                            setState(() => filter = _CompanionFilter.topRated),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text(
                  '${results.length} 位结果',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                const Text(
                  '优先展示可约陪玩',
                  style: TextStyle(color: OriginColors.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: OriginColors.divider),
          Expanded(
            child: results.isEmpty
                ? _CompanionEmptyState(onClear: _clearFilters)
                : ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = results[index];
                      return _CompanionResultTile(
                        companion: item,
                        selected: widget.selectedCompanionId == item.id,
                        onTap:
                            item.availability == CompanionAvailability.offline
                            ? null
                            : () => Navigator.pop(context, item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  List<Companion> _filteredCompanions() {
    final normalizedQuery = query.toLowerCase();
    final results = widget.companions.where((item) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          [
            item.name,
            item.intro,
            ...item.games,
            ...item.specialties,
          ].join(' ').toLowerCase().contains(normalizedQuery);
      final matchesFilter = switch (filter) {
        _CompanionFilter.all => true,
        _CompanionFilter.available =>
          item.availability == CompanionAvailability.online,
        _CompanionFilter.topRated => item.rating >= 4.9,
      };
      return matchesQuery && matchesFilter;
    }).toList();
    results.sort((a, b) {
      final availability = _availabilityOrder(
        a.availability,
      ).compareTo(_availabilityOrder(b.availability));
      if (availability != 0) return availability;
      return b.rating.compareTo(a.rating);
    });
    return results;
  }

  int _availabilityOrder(CompanionAvailability availability) =>
      switch (availability) {
        CompanionAvailability.online => 0,
        CompanionAvailability.busy => 1,
        CompanionAvailability.offline => 2,
      };

  void _clearFilters() {
    searchController.clear();
    setState(() {
      query = '';
      filter = _CompanionFilter.all;
    });
  }
}

class _CompanionResultTile extends StatelessWidget {
  const _CompanionResultTile({
    required this.companion,
    required this.selected,
    required this.onTap,
  });

  final Companion companion;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (companion.availability) {
      CompanionAvailability.online => OriginColors.success,
      CompanionAvailability.busy => OriginColors.warning,
      CompanionAvailability.offline => OriginColors.muted,
    };
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onTap == null ? .48 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: selected
                ? OriginColors.limeSoft.withValues(alpha: .55)
                : OriginColors.surface,
            border: Border.all(
              color: selected
                  ? OriginColors.accent
                  : TwitchDiscoveryColors.pillBorder,
              width: selected ? 1.5 : 1.0,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkWell(
            key: Key('companion-option-${companion.id}'),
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
                                companion,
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                companion.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
                                companion.statusLabel,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          companion.specialties.take(2).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: OriginColors.warning,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${companion.rating}',
                              style: const TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${companion.orders} 单',
                              style: const TextStyle(
                                color: OriginColors.muted,
                                fontSize: 11,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const Spacer(),
                            Text(
                              companion.hourlyPrice == null
                                  ? '待报价'
                                  : '${companion.hourlyPrice}/时',
                              style: const TextStyle(
                                color: OriginColors.accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 10),
                    AnimatedContainer(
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

class _CompanionEmptyState extends StatelessWidget {
  const _CompanionEmptyState({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off_rounded,
              color: OriginColors.muted,
              size: 38,
            ),
            const SizedBox(height: 12),
            Text('没有找到匹配的陪玩', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 5),
            const Text(
              '试试更换关键词或筛选条件',
              style: TextStyle(color: OriginColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              key: const Key('clear-companion-filters'),
              onPressed: onClear,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('清空筛选'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.enabled = true,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: enabled ? 1 : .42,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: selected ? OriginColors.limeWash : OriginColors.surface,
              border: Border.all(
                color: selected
                    ? OriginColors.accent
                    : TwitchDiscoveryColors.pillBorder,
                width: selected ? 1.3 : 1.0,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 19,
                  height: 19,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? OriginColors.accent
                          : OriginColors.borderInput,
                      width: 1.8,
                    ),
                  ),
                  child: selected
                      ? Center(
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: OriginColors.accent,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    trailing,
                    style: TextStyle(
                      color: selected ? OriginColors.accent : OriginColors.text,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
