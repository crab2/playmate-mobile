import 'player_library_screen.dart';
import 'dart:async';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/api/api_error.dart';
import '../features/auth/auth_models.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../features/orders/companion_booking.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'service_detail_screen.dart';
import 'auth_gate.dart';
import 'voice_room_screen.dart';
import 'room_text_chat_screen.dart';
import 'companion_gift_sheet.dart';
import '../widgets/companion_filters.dart';
import '../widgets/companion_media.dart';

class CompanionDetailScreen extends StatefulWidget {
  const CompanionDetailScreen({super.key, required this.companion});

  final Companion companion;

  @override
  State<CompanionDetailScreen> createState() => _CompanionDetailScreenState();
}

class _CompanionDetailScreenState extends State<CompanionDetailScreen> {
  CompanionInviteMode _inviteMode = CompanionInviteMode.instant;
  int _slotIndex = 0;
  late Companion companion;
  bool _loading = true;
  String? _loadError;
  bool _servicesLoading = false;
  String? _servicesError;
  final List<ClubService> _services = [];
  final _serviceAnchor = GlobalKey();
  final _search = TextEditingController();
  Timer? _searchTimer;
  String _game = '', _category = '', _sort = 'RECOMMENDED';
  Map<String, String> _games = {}, _categories = {};
  int _servicePage = 0, _serviceTotal = 0, _serviceGeneration = 0;
  int? _referencePrice;
  bool _hasMoreServices = false;
  static const _sorts = {
    'RECOMMENDED': '推荐排序',
    'SALES_DESC': '销量优先',
    'PRICE_ASC': '低价优先',
    'PRICE_DESC': '高价优先',
  };
  bool get _filtered =>
      _search.text.trim().isNotEmpty ||
      _game.isNotEmpty ||
      _category.isNotEmpty ||
      _sort != 'RECOMMENDED';
  int _generation = 0;
  bool _scopeBound = false;
  CurrentAccount? _profileOwner;
  String? _liveSchedule;
  bool get _live => ClubScope.maybeOf(context)?.isLive ?? false;

  static const _slots = [
    '今晚 20:00-21:00',
    '今晚 21:00-22:00',
    '今晚 22:00-23:00',
    '明晚 20:00-21:00',
  ];

  @override
  void initState() {
    super.initState();
    companion = widget.companion;
    if (companion.availability == CompanionAvailability.offline) {
      _inviteMode = CompanionInviteMode.scheduled;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = ClubScope.maybeOf(context)?.currentUser;
    if (_scopeBound && identical(owner, _profileOwner)) return;
    _scopeBound = true;
    _profileOwner = owner;
    final generation = ++_generation;
    _serviceGeneration++;
    _searchTimer?.cancel();
    companion = widget.companion;
    _liveSchedule = null;
    _services.clear();
    _referencePrice = null;
    _game = '';
    _category = '';
    _sort = 'RECOMMENDED';
    _search.clear();
    _games = {};
    _categories = {};
    _serviceTotal = 0;
    _servicePage = 0;
    _loading = true;
    _servicesLoading = false;
    _loadError = null;
    _servicesError = null;
    _hasMoreServices = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _generation) _hydrate();
    });
  }

  Future<void> _hydrate() async {
    if (!mounted) return;
    final token = ++_generation;
    final state = ClubScope.maybeOf(context);
    if (state == null || !state.isLive) {
      setState(() => _loading = false);
      return;
    }
    if (!state.authenticated) {
      setState(() => _loading = false);
      return;
    }
    final owner = state.currentUser;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final offers = _loadServices(reset: true);
    try {
      final detail = await state.hydrateCompanion(
        widget.companion,
        strict: true,
      );
      if (!mounted || token != _generation || owner != state.currentUser) {
        return;
      }
      setState(() {
        companion = detail;
        final slots = companionBookingSlots(detail);
        if (!slots.contains(_liveSchedule)) _liveSchedule = slots.firstOrNull;
      });
    } catch (error) {
      if (mounted && token == _generation && owner == state.currentUser) {
        setState(
          () => _loadError = error is ApiError ? error.message : '陪玩资料加载失败，请重试',
        );
      }
    } finally {
      if (mounted && token == _generation && owner == state.currentUser) {
        setState(() => _loading = false);
      }
    }
    await offers;
  }

  Future<void> _loadServices({bool reset = false}) async {
    _searchTimer?.cancel();
    final state = ClubScope.of(context);
    if (!state.isLive || !state.authenticated || (!reset && _servicesLoading)) {
      return;
    }
    final owner = state.currentUser;
    final generation = ++_serviceGeneration;
    final next = reset ? 1 : _servicePage + 1;
    setState(() {
      _servicesLoading = true;
      _servicesError = null;
      if (reset) {
        _services.clear();
        _hasMoreServices = false;
        _servicePage = 0;
        _serviceTotal = 0;
      }
    });
    try {
      final page = await state.playmates!.services(
        companion.id,
        keyword: _search.text,
        gameCode: _game,
        category: _category,
        sort: _sort,
        pageNo: next,
      );
      if (!mounted ||
          generation != _serviceGeneration ||
          owner != state.currentUser) {
        return;
      }
      setState(() {
        final known = {
          for (final item in _services) item.id: item,
          for (final item in page.list) item.id: item,
        };
        _services
          ..clear()
          ..addAll(known.values);
        _servicePage = next;
        _serviceTotal = page.total;
        _hasMoreServices = page.list.isNotEmpty && next * 10 < page.total;
        _games = page.games;
        _categories = page.categories;
        _referencePrice = page.referencePrice;
      });
    } catch (failure) {
      if (mounted &&
          generation == _serviceGeneration &&
          owner == state.currentUser) {
        setState(
          () => _servicesError = failure is ApiError
              ? failure.message
              : '服务加载失败，请重试',
        );
      }
    } finally {
      if (mounted &&
          generation == _serviceGeneration &&
          owner == state.currentUser) {
        setState(() => _servicesLoading = false);
      }
    }
  }

  void _filter(void Function() apply, {bool debounce = false}) {
    _searchTimer?.cancel();
    setState(() {
      apply();
      if (_live) {
        _serviceGeneration++;
        _servicesLoading = true;
        _services.clear();
        _hasMoreServices = false;
        _servicesError = null;
        _serviceTotal = 0;
      }
    });
    if (!_live) return;
    if (debounce) {
      _searchTimer = Timer(
        const Duration(milliseconds: 250),
        () => _loadServices(reset: true),
      );
    } else {
      _loadServices(reset: true);
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  List<ClubService> get _catalogServices {
    if (_live) return _services;
    return ClubScope.maybeOf(context)?.services ?? MockData.services;
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final state = ClubScope.maybeOf(context);
    final own = state?.isOwnCompanion(companion) ?? false;
    final signedIn = !_live || state!.authenticated;
    final items = _live ? _services : _demoServices;
    final ready =
        !_live ||
        (signedIn &&
            !_loading &&
            _loadError == null &&
            _liveSchedule != null &&
            !own);
    final currency = state?.playerCurrencyName ?? '钻石';
    final hasActions =
        signedIn &&
        (_live ? !_loading && _loadError == null : state != null) &&
        (!_live ||
            companion.audioUrl.isNotEmpty ||
            companion.videoUrl.isNotEmpty ||
            companion.gallery.isNotEmpty ||
            (!own && companion.userId.isNotEmpty));
    final hasAboutCard =
        companion.intro.isNotEmpty ||
        companion.technicalRatings.isNotEmpty ||
        companion.specialties.isNotEmpty ||
        hasActions;

    return AppFrame(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AppBackdrop(
          safeTop: false,
          child: CustomScrollView(
            key: const Key('companion-profile-scroll'),
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _ProfileHeaderDelegate(
                  companion: companion,
                  currency: currency,
                  referencePrice: _live
                      ? _referencePrice ?? companion.hourlyPrice
                      : companion.hourlyPrice,
                  topPadding: topPadding,
                  onBack: () => Navigator.maybePop(context),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_live && _loading)
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: LinearProgressIndicator(),
                        ),
                      if (_live && _loadError != null) ...[
                        const SizedBox(height: 12),
                        TwitchCard(
                          backgroundColor: OriginColors.warning.withValues(
                            alpha: .08,
                          ),
                          borderColor: OriginColors.warning.withValues(
                            alpha: .45,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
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
                                  _loadError!,
                                  style: const TextStyle(
                                    color: OriginColors.warning,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _hydrate,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('重新加载陪玩资料'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_live && signedIn && !_loading && _loadError == null)
                        Wrap(
                          children: [
                            if (!own && companion.followed != null)
                              RelationButton(
                                key: ValueKey((
                                  state!.noticeSession,
                                  companion.id,
                                )),
                                follow: true,
                                id: companion.id,
                                selected: companion.followed!,
                              ),
                            TextButton(
                              onPressed: () => openPlayerLibrary(
                                context,
                                LibraryTab.reviews,
                                profile: companion.id,
                              ),
                              child: const Text('玩家评价'),
                            ),
                          ],
                        ),
                      if (hasAboutCard) ...[
                        TwitchSectionHeader(
                          title: companion.intro.isNotEmpty ? '关于我' : '个人标签',
                          accent: OriginColors.accent,
                          subtitle: companion.games.isNotEmpty
                              ? companion.games.join(' · ')
                              : null,
                        ),
                        TwitchCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (companion.intro.isNotEmpty) ...[
                                Text(
                                  companion.intro,
                                  style: const TextStyle(
                                    color: OriginColors.secondary,
                                    fontSize: 13.5,
                                    height: 1.55,
                                  ),
                                ),
                                if (companion.technicalRatings.isNotEmpty ||
                                    companion.specialties.isNotEmpty ||
                                    hasActions)
                                  const SizedBox(height: 12),
                              ],
                              if (companion.technicalRatings.isNotEmpty ||
                                  companion.specialties.isNotEmpty)
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    for (final tag
                                        in companion.technicalRatings)
                                      _CompanionTagPill(
                                        label: tag,
                                        highlighted: true,
                                      ),
                                    for (final tag in companion.specialties)
                                      _CompanionTagPill(label: tag),
                                  ],
                                ),
                              if (hasActions) ...[
                                if (companion.technicalRatings.isNotEmpty ||
                                    companion.specialties.isNotEmpty)
                                  const SizedBox(height: 12),
                                _profileActions(own),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (_live)
                        _liveBooking()
                      else ...[
                        const TwitchSectionHeader(
                          title: '邀约方式',
                          accent: TwitchDiscoveryColors.supportMint,
                        ),
                        TwitchCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _InviteModeSelector(
                                mode: _inviteMode,
                                instantEnabled:
                                    companion.availability ==
                                    CompanionAvailability.online,
                                onChanged: (mode) =>
                                    setState(() => _inviteMode = mode),
                              ),
                              const SizedBox(height: 12),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child:
                                    _inviteMode == CompanionInviteMode.instant
                                    ? const _InviteHint(
                                        key: ValueKey('instant-hint'),
                                        icon: Icons.bolt_rounded,
                                        title: '实时邀约',
                                        description: '对方在线且接受时可立即开始，提交后仍需陪玩确认。',
                                      )
                                    : Column(
                                        key: const ValueKey('scheduled-slots'),
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            '可约时段',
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
                                            children: List.generate(
                                              _slots.length,
                                              (index) => OriginChoiceChip(
                                                key: Key('booking-slot-$index'),
                                                label: _slots[index],
                                                selected: _slotIndex == index,
                                                onSelected: (_) => setState(
                                                  () => _slotIndex = index,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            '预约提交后锁定意向时段，陪玩确认后再进入下单。',
                                            style: TextStyle(
                                              color: OriginColors.muted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      KeyedSubtree(
                        key: _serviceAnchor,
                        child: TwitchSectionHeader(
                          title: 'TA的服务',
                          accent: TwitchDiscoveryColors.serviceLime,
                          badgeText: signedIn
                              ? '${_live ? _serviceTotal : items.length} 项'
                              : null,
                          subtitle: _filtered ? null : '点击服务立即预约',
                          trailing: _filtered
                              ? TextButton.icon(
                                  icon: const Icon(Icons.restart_alt, size: 15),
                                  label: const Text('重置服务筛选'),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(44, 34),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    foregroundColor: OriginColors.accent,
                                  ),
                                  onPressed: () => _filter(() {
                                    _game = '';
                                    _category = '';
                                    _sort = 'RECOMMENDED';
                                    _search.clear();
                                  }),
                                )
                              : null,
                        ),
                      ),
                      if (signedIn) _serviceFilters(),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    thickness: 0.9,
                    color: Color(0xFFE3E8EF),
                  ),
                  itemBuilder: (context, index) {
                    final service = items[index];
                    return TwitchServiceOfferCard(
                      key: Key('companion-service-${service.id}'),
                      service: service,
                      coverHeight: 132,
                      currency: currency,
                      onTap: () => _bookService(service),
                      footerActions: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton(
                          onPressed: ready ? () => _bookService(service) : null,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 44),
                            backgroundColor: OriginColors.signal,
                            foregroundColor: OriginColors.bgDeep,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          child: const Text('立即下单'),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 34),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_servicesLoading) const LinearProgressIndicator(),
                      if (_servicesError != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TwitchCard(
                            backgroundColor: OriginColors.warning.withValues(
                              alpha: .08,
                            ),
                            borderColor: OriginColors.warning.withValues(
                              alpha: .45,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _servicesError!,
                                    style: const TextStyle(
                                      color: OriginColors.warning,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _loadServices(reset: _servicePage == 0),
                                  child: const Text('重试加载服务'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (!_servicesLoading &&
                          signedIn &&
                          items.isEmpty &&
                          _servicesError == null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TwitchCard(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: Text(
                                  _filtered
                                      ? '没有匹配的服务，换个条件试试'
                                      : '当前暂无已上架且有有效报价的服务',
                                  style: const TextStyle(
                                    color: OriginColors.secondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!_servicesLoading &&
                          _hasMoreServices &&
                          _servicesError == null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextButton(
                            onPressed: () =>
                                _loadServices(reset: _servicePage == 0),
                            child: const Text('加载更多服务'),
                          ),
                        ),
                      TwitchCard(
                        backgroundColor: TwitchDiscoveryColors.cardBg,
                        borderColor: TwitchDiscoveryColors.pillBorder,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: TwitchDiscoveryColors.supportMint
                                    .withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                Icons.verified_user_rounded,
                                color: TwitchDiscoveryColors.supportMint,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                '服务由俱乐部统一确认、计价与保障。请勿私下交易或提供账号密码。',
                                style: TextStyle(
                                  color: OriginColors.secondary,
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: TwitchBottomActionBar(
          child: Row(
            children: [
              if (_live) ...[
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      key: const Key('profile-chat'),
                      onPressed: own
                          ? null
                          : () => openCompanionChat(context, companion),
                      icon: const Icon(Icons.chat_bubble_outline, size: 17),
                      label: const Text('聊一聊'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: OriginColors.raised,
                        foregroundColor: OriginColors.text,
                        side: const BorderSide(
                          color: OriginColors.borderStrong,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (!_live) ...[
                SizedBox(
                  width: 128,
                  height: 50,
                  child: OutlinedButton.icon(
                    key: const Key('presale-voice-button'),
                    onPressed:
                        companion.availability == CompanionAvailability.offline
                        ? null
                        : _startPreSaleVoice,
                    icon: const Icon(Icons.headset_mic_rounded, size: 18),
                    label: const Text('售前语音'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: OriginColors.raised,
                      foregroundColor: OriginColors.text,
                      side: const BorderSide(color: OriginColors.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: PrimaryButton(
                  key: const Key('companion-book'),
                  label: _live && !ClubScope.of(context).authenticated
                      ? '登录后选择服务'
                      : _live
                      ? ClubScope.of(context).isOwnCompanion(companion)
                            ? '不能预约自己'
                            : '选择服务'
                      : _inviteMode == CompanionInviteMode.instant
                      ? '实时邀约'
                      : '预约此时段',
                  icon: _inviteMode == CompanionInviteMode.instant
                      ? Icons.bolt_rounded
                      : Icons.calendar_month_rounded,
                  onPressed: _live && !ClubScope.of(context).authenticated
                      ? _signIn
                      : _live &&
                            (_loading ||
                                _loadError != null ||
                                _liveSchedule == null ||
                                ClubScope.of(
                                  context,
                                ).isOwnCompanion(companion) ||
                                _services.isEmpty)
                      ? null
                      : _openBooking,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _appointmentLabel => _live
      ? _liveSchedule ?? ''
      : _inviteMode == CompanionInviteMode.instant
      ? '立即开始'
      : _slots[_slotIndex];

  Widget _liveBooking() {
    if (!ClubScope.of(context).authenticated) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TwitchSectionHeader(
            title: '可接单档期',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: TwitchDiscoveryColors.supportMint,
                  size: 18,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    '登录后查看服务报价和预约档期',
                    style: TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                TextButton(onPressed: _signIn, child: const Text('去登录')),
              ],
            ),
          ),
        ],
      );
    }
    final slots = companionBookingSlots(companion);
    final selected = slots.contains(_liveSchedule) ? _liveSchedule : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TwitchSectionHeader(
          title: '可接单档期',
          accent: TwitchDiscoveryColors.supportMint,
        ),
        TwitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_loading && _loadError == null)
                _ScheduleOverview(companion: companion),
              if (!_loading && _loadError == null && slots.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    '未来两周暂无可接单时段',
                    style: TextStyle(color: OriginColors.muted, fontSize: 12.5),
                  ),
                )
              else if (slots.isNotEmpty) ...[
                if (!_loading && _loadError == null) const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('companion-schedule-$selected'),
                  initialValue: selected,
                  isExpanded: true,
                  menuMaxHeight: 320,
                  dropdownColor: TwitchDiscoveryColors.cardBg,
                  decoration: InputDecoration(
                    labelText: '开始时间',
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
                  items: slots
                      .map(
                        (slot) =>
                            DropdownMenuItem(value: slot, child: Text(slot)),
                      )
                      .toList(),
                  onChanged: _loading || _loadError != null
                      ? null
                      : (value) => setState(() => _liveSchedule = value),
                ),
              ],
              if (ClubScope.of(context).isOwnCompanion(companion)) ...[
                const SizedBox(height: 8),
                const Text(
                  '不能预约自己的陪玩身份',
                  style: TextStyle(
                    color: OriginColors.warning,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _signIn() async {
    if (!await ensureSignedIn(context) || !mounted) return;
    if (!identical(_profileOwner, ClubScope.of(context).currentUser)) {
      setState(() => _profileOwner = ClubScope.of(context).currentUser);
      await _hydrate();
    }
  }

  Future<void> _bookService(ClubService service) async {
    if (_live) {
      if (_loading || _loadError != null) return;
      if (!await ensureSignedIn(context) || !mounted) return;
    }
    if (!mounted) return;
    await pushScreen(
      context,
      ServiceDetailScreen(
        service: service,
        initialCompanion: companion,
        initialSchedule: _appointmentLabel,
      ),
    );
    if (mounted && _live) await _hydrate();
  }

  void _startPreSaleVoice() {
    final state = ClubScope.of(context);
    state.requestPreSaleVoice(
      companion: companion,
      inviteMode: _inviteMode,
      appointmentLabel: _appointmentLabel,
    );
    pushScreen(context, const VoiceRoomScreen());
  }

  Future<void> _openBooking() async {
    if (_live) {
      final anchor = _serviceAnchor.currentContext;
      if (anchor != null) {
        await Scrollable.ensureVisible(
          anchor,
          alignment: .18,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    final services = _catalogServices.where(_supportsService).toList();
    if (services.isEmpty) {
      showOriginMessage(context, '当前暂无匹配的可售服务');
      return;
    }
    pushScreen(
      context,
      ServiceDetailScreen(
        service: services.first,
        initialCompanion: companion,
        initialSchedule: _appointmentLabel,
      ),
    );
  }

  List<ClubService> get _demoServices {
    final term = _search.text.trim().toLowerCase();
    final result = _catalogServices
        .where(
          (s) =>
              _supportsService(s) &&
              (_game.isEmpty || s.game == _game) &&
              (_category.isEmpty || s.category == _category) &&
              ('${s.name} ${s.shortDescription} ${s.tags.join(' ')}'
                  .toLowerCase()
                  .contains(term)),
        )
        .toList();
    if (_sort == 'PRICE_ASC' || _sort == 'PRICE_DESC') {
      result.sort(
        (a, b) =>
            a.startingPrice.compareTo(b.startingPrice) *
            (_sort == 'PRICE_ASC' ? 1 : -1),
      );
    }
    return result;
  }

  Widget _serviceFilters() {
    final local = _live
        ? const <ClubService>[]
        : _catalogServices.where(_supportsService);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          TwitchSearchToolbar(
            controller: _search,
            fieldKey: const Key('companion-services-search'),
            hintText: '搜索 TA 的服务',
            maxLength: 100,
            accentColor: OriginColors.accent,
            onChanged: (_) => _filter(() {}, debounce: true),
            onClear: () => _filter(_search.clear),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CompanionFilter(
                  label: '游戏',
                  value: _game,
                  options: {
                    '': '全部游戏',
                    ..._games,
                    for (final item in local) item.game: item.game,
                  },
                  onChanged: (v) => _filter(() => _game = v),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: CompanionFilter(
                  label: '服务类型',
                  value: _category,
                  options: {
                    '': '全部类型',
                    ..._categories,
                    for (final item in local) item.category: item.category,
                  },
                  onChanged: (v) => _filter(() => _category = v),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: CompanionFilter(
                  label: '服务排序',
                  value: _sort,
                  options: _sorts,
                  onChanged: (v) => _filter(() => _sort = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profileActions(bool own) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      if (!_live)
        _ActionPillButton(
          icon: Icons.chat_outlined,
          label: '聊一聊',
          accent: OriginColors.info,
          onTap: () => openCompanionChat(context, companion),
        ),
      if (companion.audioUrl.isNotEmpty)
        _ActionPillButton(
          icon: Icons.volume_up_rounded,
          label: '听听 TA 的声音',
          accent: OriginColors.info,
          onTap: () => playCompanionIntro(context, companion.audioUrl),
        ),
      if (companion.videoUrl.isNotEmpty)
        _ActionPillButton(
          icon: Icons.ondemand_video_rounded,
          label: '视频介绍',
          accent: OriginColors.info,
          onTap: () =>
              playCompanionIntro(context, companion.videoUrl, video: true),
        ),
      if (companion.gallery.isNotEmpty)
        _ActionPillButton(
          icon: Icons.photo_library_rounded,
          label: '相册 · ${companion.gallery.length}',
          accent: OriginColors.accent,
          onTap: () => viewCompanionGallery(context, companion.gallery, 0),
        ),
      if (_live && !own && companion.userId.isNotEmpty)
        _ActionPillButton(
          icon: Icons.card_giftcard_rounded,
          label: '赠送礼物',
          accent: OriginColors.hot,
          onTap: () => showCompanionGifts(context, companion),
        ),
    ],
  );
  bool _supportsService(ClubService service) => companion.games.any(
    (game) => service.game.contains(game.split(' ').first),
  );
}

class _CompanionTagPill extends StatelessWidget {
  const _CompanionTagPill({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted ? OriginColors.limeSoft : OriginColors.raised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlighted
              ? OriginColors.limeSoftBorder
              : TwitchDiscoveryColors.pillBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: highlighted ? OriginColors.accentDeep : OriginColors.secondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: TwitchDiscoveryColors.pillBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: OriginColors.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _ProfileHeaderDelegate({
    required this.companion,
    required this.currency,
    required this.topPadding,
    required this.referencePrice,
    required this.onBack,
  });

  final Companion companion;
  final String currency;
  final double topPadding;
  final int? referencePrice;
  final VoidCallback onBack;

  static const double _toolbarHeight = 72;
  static const double _expandedContentHeight = 384;

  @override
  double get minExtent => topPadding + _toolbarHeight;

  @override
  double get maxExtent => topPadding + _expandedContentHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final collapse = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final expandedOpacity = Curves.easeOut.transform(
      ((1 - collapse) * 1.55).clamp(0.0, 1.0),
    );
    final compactOpacity = Curves.easeIn.transform(
      ((collapse - .58) / .42).clamp(0.0, 1.0),
    );

    return Material(
      key: const Key('profile-collapsible-header'),
      color: TwitchDiscoveryColors.deckBg,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.hardEdge,
        children: [
          Transform.translate(
            offset: Offset(0, -shrinkOffset * .18),
            child: OriginMedia.forCompanion(
              companion,
              alignment: Alignment.topCenter,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x180F172A),
                  Color(0x00F5F7FA),
                  Color(0xD8F5F7FA),
                  OriginColors.bg,
                ],
                stops: [0, .30, .64, 1],
              ),
            ),
          ),
          ColoredBox(
            color: TwitchDiscoveryColors.deckBg.withValues(alpha: collapse),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: IgnorePointer(
              ignoring: collapse > .65,
              child: Opacity(
                key: const Key('profile-expanded-content'),
                opacity: expandedOpacity,
                child: Transform.translate(
                  offset: Offset(0, -14 * collapse),
                  child: _ExpandedProfileSummary(
                    companion: companion,
                    currency: currency,
                    referencePrice: referencePrice,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: topPadding,
            left: 12,
            right: 16,
            height: _toolbarHeight,
            child: Row(
              children: [
                IconButton(
                  tooltip: '返回',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  style: IconButton.styleFrom(
                    foregroundColor: OriginColors.text,
                    backgroundColor: Color.lerp(
                      const Color(0xEBFFFFFF),
                      OriginColors.surface,
                      collapse,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: Color.lerp(
                          const Color(0x99FFFFFF),
                          TwitchDiscoveryColors.pillBorder,
                          collapse,
                        )!,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IgnorePointer(
                    ignoring: compactOpacity == 0,
                    child: Opacity(
                      key: const Key('profile-collapsed-bar'),
                      opacity: compactOpacity,
                      child: _CompactProfileSummary(companion: companion),
                    ),
                  ),
                ),
                if (collapse < 0.56)
                  IgnorePointer(
                    ignoring: collapse > .4,
                    child: Opacity(
                      opacity: ((0.56 - collapse) / 0.56).clamp(0.0, 1.0),
                      child: _CompanionStatusBadge(companion: companion),
                    ),
                  ),
              ],
            ),
          ),
          if (overlapsContent || collapse >= 1)
            const Align(
              alignment: Alignment.bottomCenter,
              child: Divider(
                height: 1,
                color: TwitchDiscoveryColors.pillBorder,
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _ProfileHeaderDelegate oldDelegate) =>
      companion != oldDelegate.companion ||
      currency != oldDelegate.currency ||
      referencePrice != oldDelegate.referencePrice ||
      topPadding != oldDelegate.topPadding;
}

class _CompanionStatusBadge extends StatelessWidget {
  const _CompanionStatusBadge({required this.companion});

  final Companion companion;

  @override
  Widget build(BuildContext context) {
    final online = companion.availability == CompanionAvailability.online;
    final busy = companion.availability == CompanionAvailability.busy;
    final fg = online
        ? OriginColors.infoDeep
        : busy
        ? OriginColors.warning
        : OriginColors.muted;
    final bg = online
        ? const Color(0xF2E6F7F5)
        : busy
        ? const Color(0xF2FFFBEB)
        : const Color(0xF2F1F5F9);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: online || busy
              ? fg.withValues(alpha: .42)
              : TwitchDiscoveryColors.pillBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (online || busy) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            online ? '实时可约' : companion.statusLabel,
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

class _ExpandedProfileSummary extends StatelessWidget {
  const _ExpandedProfileSummary({
    required this.companion,
    required this.currency,
    required this.referencePrice,
  });

  final Companion companion;
  final String currency;
  final int? referencePrice;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                companion.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OriginColors.text,
                  fontSize: 27,
                  height: 1.1,
                  letterSpacing: -0.3,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 7),
            const Icon(
              Icons.verified_rounded,
              size: 19,
              color: OriginColors.info,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(
              Icons.sports_esports_rounded,
              size: 15,
              color: OriginColors.accent,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                companion.games.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xF7FFFFFF),
            borderRadius: BorderRadius.circular(14),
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
              Row(
                children: [
                  _Stat(
                    value: companion.rating > 0 ? '${companion.rating}' : '—',
                    label: '综合评分',
                    valueColor: OriginColors.warning,
                  ),
                  Container(width: 1, height: 24, color: OriginColors.divider),
                  _Stat(value: '${companion.orders}', label: '完成订单'),
                  Container(width: 1, height: 24, color: OriginColors.divider),
                  _Stat(
                    value: referencePrice == null
                        ? '待报价'
                        : '$referencePrice $currency',
                    label: '服务参考价',
                    valueColor: referencePrice == null
                        ? OriginColors.secondary
                        : OriginColors.accent,
                  ),
                ],
              ),
              if (companion.detailsLoaded) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.only(top: 9),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: OriginColors.divider),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _InlineMetric(
                        label: '准时率',
                        value: _rate(companion.punctualityRate),
                        valueColor: OriginColors.info,
                      ),
                      Container(
                        width: 1,
                        height: 12,
                        color: OriginColors.divider,
                      ),
                      _InlineMetric(
                        label: '复购率',
                        value: _rate(companion.repurchaseRate),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.label,
    required this.value,
    this.valueColor = OriginColors.text,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: OriginColors.muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CompactProfileSummary extends StatelessWidget {
  const _CompactProfileSummary({required this.companion});

  final Companion companion;

  @override
  Widget build(BuildContext context) {
    final online = companion.availability == CompanionAvailability.online;
    final busy = companion.availability == CompanionAvailability.busy;
    final dotColor = online
        ? OriginColors.info
        : busy
        ? OriginColors.warning
        : OriginColors.muted;

    return Row(
      children: [
        SizedBox(
          width: 38,
          height: 38,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: OriginMedia.forCompanion(
                      companion,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -1.5,
                bottom: -1.5,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: TwitchDiscoveryColors.deckBg,
                      width: 1.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      companion.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 15,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.verified_rounded,
                    size: 14,
                    color: OriginColors.info,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${companion.rating > 0 ? companion.rating : '—'} 分 · ${companion.orders} 单 · ${companion.statusLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _CompanionStatusBadge(companion: companion),
      ],
    );
  }
}

class _InviteModeSelector extends StatelessWidget {
  const _InviteModeSelector({
    required this.mode,
    required this.instantEnabled,
    required this.onChanged,
  });

  final CompanionInviteMode mode;
  final bool instantEnabled;
  final ValueChanged<CompanionInviteMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return TwitchSegmentedControl<CompanionInviteMode>(
      height: 48,
      options: [
        for (final item in CompanionInviteMode.values)
          TwitchSegmentOption<CompanionInviteMode>(
            value: item,
            label: item.label,
            buttonKey: Key('booking-${item.name}'),
            icon: item == CompanionInviteMode.instant
                ? Icons.bolt_rounded
                : Icons.calendar_month_rounded,
            enabled: item != CompanionInviteMode.instant || instantEnabled,
          ),
      ],
      selected: mode,
      onChanged: onChanged,
    );
  }
}

class _InviteHint extends StatelessWidget {
  const _InviteHint({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: OriginColors.raised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: .28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: accent, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.valueColor = OriginColors.text,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: valueColor,
                fontSize: 17.5,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: OriginColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

String _rate(double? value) =>
    value == null || value < 0 || value > 100 ? '—' : '${value.round()}%';

class _ScheduleOverview extends StatefulWidget {
  const _ScheduleOverview({required this.companion});
  final Companion companion;
  @override
  State<_ScheduleOverview> createState() => _ScheduleOverviewState();
}

class _ScheduleOverviewState extends State<_ScheduleOverview> {
  bool next = false;
  @override
  Widget build(BuildContext context) {
    final schedule = next
        ? widget.companion.nextWeekSchedule
        : widget.companion.schedule;
    final entries = [
      for (final day in const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'])
        if (schedule[day]?.isNotEmpty == true)
          (
            day,
            [
              for (final p in const ['凌晨', '上午', '下午', '夜晚'])
                if (schedule[day]!.contains(p)) p,
            ].join('、'),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TwitchSegmentedControl<bool>(
          height: 42,
          accentColor: TwitchDiscoveryColors.supportMint,
          options: const [
            TwitchSegmentOption(value: false, label: '本周'),
            TwitchSegmentOption(value: true, label: '下周'),
          ],
          selected: next,
          onChanged: (value) => setState(() => next = value),
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: OriginColors.raised,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: Text(
              next ? '下周暂未公开档期' : '本周暂未公开档期',
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12.5,
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in entries)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: OriginColors.raised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: OriginColors.info,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${e.$1}  ${e.$2}',
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
