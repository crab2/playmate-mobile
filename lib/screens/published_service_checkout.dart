import 'player_library_screen.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/purchase_quantity.dart';
import '../core/theme.dart';
import '../features/orders/booking_slot.dart';
import '../features/orders/companion_booking.dart';
import '../features/orders/order_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/service_consult_button.dart';
import '../widgets/service_introduction.dart';
import '../widgets/service_requirement_input.dart';
import '../widgets/service_specification_picker.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'identity_screen.dart';
import 'order_detail_screen.dart';
import 'service_candidate_picker.dart';

class PublishedServiceCheckout extends StatefulWidget {
  const PublishedServiceCheckout({
    super.key,
    required this.service,
    this.initialSkuId,
    this.initialSchedule,
    this.fixedCompanion,
    this.recommendationMessageId,
  });
  final ClubService service;
  final String? initialSkuId, initialSchedule, recommendationMessageId;
  final Companion? fixedCompanion;
  @override
  State<PublishedServiceCheckout> createState() =>
      _PublishedServiceCheckoutState();
}

enum _Selection { match, audition, designated }

class _PublishedServiceCheckoutState extends State<PublishedServiceCheckout> {
  late ClubService service = widget.service;
  late Companion? fixed = widget.fixedCompanion;
  List<ServiceSku> get skus => [
    for (final sku in service.skus)
      if (sku.available &&
          (fixed == null ||
              sku.members == 1 && fixed!.quoteFor(service.id, sku.id) != null))
        sku,
  ];
  late ServiceSku? sku = (widget.initialSkuId ?? '').isEmpty
      ? skus.firstOrNull
      : skus.where((s) => s.id == widget.initialSkuId).firstOrNull;
  late _Selection method = fixed == null
      ? _Selection.match
      : _Selection.designated;
  late List<Companion> members = [?fixed];
  late BigInt quantity = service.quantityPolicy!.min;
  late String? schedule = _initialTime();
  late final fields = {
    for (final f in service.requirementFields) f.key: TextEditingController(),
  };
  final description = TextEditingController(), amount = TextEditingController();
  final form = GlobalKey<FormState>();
  final specAnchor = GlobalKey();
  String? error, lastFingerprint, requestNo;
  bool custom = false, busy = false, loadingPolicy = false;
  CustomPolicy? policy;
  Object? policyOwner;
  String? policyError;
  int extra = 0;
  bool get audition => method == _Selection.audition;
  bool get designated => method == _Selection.designated;
  bool get fullTeam => custom && policy?.autoMatch != true;
  String get intro => sku?.introduction.trim().isNotEmpty == true
      ? sku!.introduction
      : service.description;
  int? get unitPrice {
    if (sku == null) return null;
    if (fixed != null) return fixed!.quoteFor(service.id, sku!.id);
    if (designated && sku!.adjustable && members.length == 1) {
      return members.first.quoteFor(service.id, sku!.id);
    }
    return sku!.price;
  }

  int? get total => custom
      ? _money(amount.text)
      : unitPrice == null
      ? null
      : service.quantityPolicy!.total(unitPrice!, quantity, extra);
  static int? _money(String value) {
    if (!RegExp(r'^\d+$').hasMatch(value.trim())) return null;
    final n = BigInt.tryParse(value.trim());
    return n != null && n <= PurchaseQuantity.safeAmount ? n.toInt() : null;
  }

  String? _initialTime() {
    final initial = widget.initialSchedule;
    if (initial != null) {
      try {
        final slot = parseBookingSlot(initial);
        if (validPublishedBooking(slot) &&
            (!slot.isImmediate || service.instantAvailable) &&
            (fixed == null || isCompanionAvailableAt(fixed!, slot))) {
          return initial;
        }
      } on FormatException {
        /* Require another choice. */
      }
    }
    return service.instantAvailable &&
            (fixed == null ||
                fixed!.availability == CompanionAvailability.online)
        ? '立即开始'
        : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = ClubScope.of(context);
    final owner = state.currentUser;
    if (owner == policyOwner) return;
    final changedAccount = policyOwner != null;
    policyOwner = owner;
    policy = null;
    policyError = null;
    loadingPolicy = owner != null;
    if (changedAccount) {
      custom = false;
      members = [?fixed];
      for (final c in fields.values) {
        c.clear();
      }
      description.clear();
      amount.clear();
      lastFingerprint = null;
    }
    if (owner != null) _readPolicy(state);
  }

  Future<void> _readPolicy(ClubState state) async {
    final owner = state.currentUser;
    try {
      final value = await state.customOrderPolicy();
      if (mounted && owner == state.currentUser) {
        setState(() {
          policy = value;
          policyError = null;
          loadingPolicy = false;
          if (!value.selfCreate) custom = false;
        });
      }
    } catch (e) {
      if (mounted && owner == state.currentUser) {
        setState(() {
          policy = null;
          policyError = '$e';
          custom = false;
          loadingPolicy = false;
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    description.dispose();
    amount.dispose();
    super.dispose();
  }

  Future<void> _refreshDetail() async {
    final state = ClubScope.of(context), owner = state.currentUser;
    setState(() => busy = true);
    try {
      final detail = await state.hydrateService(service, strict: true);
      if (detail.quantityPolicy == null ||
          detail.productDefinitionVersion == null) {
        throw const ApiError('服务发布信息已变更，请重新打开商品', kind: ApiErrorKind.protocol);
      }
      final companion = fixed == null
          ? null
          : await state.playmates!.bookingProfile(fixed!.id, detail);
      if (!mounted || owner != state.currentUser) return;
      setState(() {
        final oldId = sku?.id;
        service = detail;
        fixed = companion;
        members = [?companion];
        sku = skus.where((s) => s.id == oldId).firstOrNull;
        final rule = detail.quantityPolicy!;
        if (!rule.allows(quantity)) quantity = rule.min;
        for (final field in service.requirementFields) {
          fields.putIfAbsent(field.key, TextEditingController.new);
        }
        lastFingerprint = null;
        error = null;
      });
      showOriginMessage(context, '规格已更新，请核对后提交');
    } catch (failure) {
      if (mounted && owner == state.currentUser) {
        setState(() => error = '$failure');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _selectSku(ServiceSku next) => setState(() {
    if (sku?.id != next.id && fixed == null) members = [];
    sku = next;
    error = null;
  });

  void _method(_Selection next) => setState(() {
    if (next != method && fixed == null) members = [];
    method = next;
    if (audition) schedule = '立即开始';
    error = null;
  });

  void _setTime(String value) => setState(() {
    if (schedule != value && fixed == null) members = [];
    schedule = value;
    error = null;
  });

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = DateTime(now.year, now.month, now.day - now.weekday + 14);
    List<DateTime> times(DateTime day) => publishedBookingTimes(day, now: now)
        .where(
          (t) =>
              fixed == null ||
              isCompanionAvailableAt(
                fixed!,
                parseBookingSlot(formatBookingDate(t)),
                now: now,
              ),
        )
        .toList();
    final days = [
      for (var d = today; !d.isAfter(last); d = d.add(const Duration(days: 1)))
        if (times(d).isNotEmpty) d,
    ];
    if (days.isEmpty) {
      showOriginMessage(context, '本周和下周暂无可预约时段');
      return;
    }
    final selected = DateTime.tryParse(schedule ?? '');
    final date = await showDatePicker(
      context: context,
      firstDate: days.first,
      lastDate: days.last,
      initialDate:
          days.where((d) => DateUtils.isSameDay(d, selected)).firstOrNull ??
          days.first,
      selectableDayPredicate: (d) => days.any((s) => DateUtils.isSameDay(d, s)),
    );
    if (!mounted || date == null) return;
    final slots = times(date);
    final next = await showTwitchModalSheet<String>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                Container(
                  width: 3.5,
                  height: 16,
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.supportMint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${formatBookingDate(date).substring(0, 10)} · 选择时间',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    color: OriginColors.text,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: OriginColors.divider),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .48,
            ),
            child: GridView.extent(
              shrinkWrap: true,
              maxCrossAxisExtent: 104,
              childAspectRatio: 2.0,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              padding: const EdgeInsets.all(16),
              children: [
                for (final t in slots)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(ctx, formatBookingDate(t)),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: OriginColors.raised,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: TwitchDiscoveryColors.pillBorder,
                          ),
                        ),
                        child: Text(
                          formatBookingDate(t).substring(11),
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (mounted && next != null) _setTime(next);
  }

  Future<void> _pickTeam() async {
    if (sku == null || fixed != null || busy) return;
    if (schedule == null) {
      showOriginMessage(context, '请先选择履约时间');
      return;
    }
    if (!await ensureSignedIn(context) || !mounted) return;
    final state = ClubScope.of(context), owner = state.currentUser;
    final result = await showTwitchModalSheet<List<Companion>>(
      context,
      builder: (_) => FractionallySizedBox(
        heightFactor: .9,
        child: ServiceCandidatePicker(
          state: state,
          service: service,
          sku: sku!,
          schedule: schedule!,
          team: members,
          requireFullTeam: fullTeam,
        ),
      ),
    );
    if (mounted && result != null && owner == state.currentUser) {
      setState(() {
        members = result;
        error = null;
      });
    }
  }

  Future<void> _editQuantity() async {
    final rule = service.quantityPolicy!;
    final key = GlobalKey<FormState>();
    var value = PurchaseQuantity.format(quantity);
    final next = await showDialog<BigInt>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('购买数量'),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: sku?.unit,
              helperText:
                  '${PurchaseQuantity.format(rule.min)} 至 ${PurchaseQuantity.format(rule.max)}，每次 ${PurchaseQuantity.format(rule.step)}',
            ),
            onChanged: (v) => value = v,
            validator: (v) {
              final n = PurchaseQuantity.parse(v?.trim());
              return n != null && rule.allows(n) ? null : '请按发布范围和步长填写';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(ctx, PurchaseQuantity.parse(value.trim()));
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (mounted && next != null) setState(() => quantity = next);
  }

  Future<void> _editExtra() async {
    final next = await showDialog<int>(
      context: context,
      builder: (_) => _ExtraAmountDialog(
        initial: extra,
        currency: ClubScope.of(context).playerCurrencyName,
      ),
    );
    if (mounted && next != null) setState(() => extra = next);
  }

  void _toggleCustom() => setState(() {
    custom = !custom;
    error = null;
    if (audition || custom && fullTeam && !designated) {
      method = fullTeam ? _Selection.designated : _Selection.match;
      members = [?fixed];
    }
  });

  Map<String, String> get values => {
    for (final f in service.requirementFields)
      if (fields[f.key]!.text.trim().isNotEmpty)
        f.key: fields[f.key]!.text.trim(),
  };
  Map<String, dynamic> get supportIntent => {
    'scene': 3,
    'productId': service.id,
    'skuId': ?sku?.id,
    if (custom && description.text.trim().isNotEmpty)
      'requirementText': description.text.trim()
    else if (values.isNotEmpty)
      'requirementText': service.requirementFields
          .where((f) => values.containsKey(f.key))
          .map((f) => '${f.label}：${values[f.key]}')
          .join('\n'),
    if (custom && amount.text.trim().isNotEmpty) 'budget': amount.text.trim(),
    if (schedule != null && schedule != '立即开始') 'serviceTime': schedule,
    if (members.isNotEmpty) 'playmateProfileId': members.first.id,
  };

  Future<void> _submit({bool recover = false}) async {
    if (busy) return;
    final state = ClubScope.of(context);
    if (!await ensureSignedIn(context) || !mounted || busy) return;
    if (!state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    final owner = state.currentUser;
    if (!recover) {
      if (sku == null) {
        setState(() => error = '请选择有效规格');
        return;
      }
      if (schedule == null ||
          !validPublishedBooking(parseBookingSlot(schedule!))) {
        setState(() => error = '请重新选择有效的履约时间');
        return;
      }
      if (designated &&
          (members.isEmpty || fullTeam && members.length != sku!.members)) {
        await _pickTeam();
        return;
      }
      if (!(form.currentState?.validate() ?? false)) return;
      if (total == null || custom && total! < 1) {
        setState(() => error = '请核对整单金额与购买数量');
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      ClubOrder order;
      if (recover) {
        order = await state.retryPendingCreate();
      } else {
        final mode = custom
            ? 'CUSTOM'
            : audition
            ? 'AUDITION'
            : 'DIRECT';
        final fingerprint = jsonEncode([
          service.id,
          service.productDefinitionVersion,
          sku!.id,
          service.requirementSchemaVersion,
          mode,
          method.name,
          if (designated) members.map((c) => c.id).toList(),
          schedule,
          if (!custom) ...[
            quantity.toString(),
            values,
            extra,
          ] else ...[
            description.text.trim(),
            total,
          ],
          widget.recommendationMessageId,
        ]);
        if (fingerprint != lastFingerprint) {
          lastFingerprint = fingerprint;
          requestNo = const Uuid().v4();
        }
        order = await state.createOrder(
          CreateOrderCommand(
            service: service,
            sku: sku!,
            scheduleLabel: schedule!,
            companion: designated ? members.first : null,
            otherCompanions: designated ? members.skip(1).toList() : [],
            homepagePlaymateId: fixed?.id,
            recommendationMessageId: widget.recommendationMessageId,
            purchaseMode: mode,
            quantity: quantity,
            requirementValues: values,
            extraAmount: extra,
            customPolicy: policy,
            customRequirement: description.text,
            fixedAmount: custom ? total : null,
            requestNo: requestNo,
          ),
        );
      }
      if (!mounted || owner != state.currentUser) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderDetailScreen(
            order: order,
            openAudition: order.isOpenAudition,
          ),
        ),
      );
    } catch (e) {
      if (mounted && owner == state.currentUser) {
        setState(() => error = '$e');
        if (custom && e is ApiError && e.kind == ApiErrorKind.business) {
          await _readPolicy(state);
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final currency = state.playerCurrencyName;
    final q = service.quantityPolicy!;
    final instant =
        service.instantAvailable &&
        (fixed == null || fixed!.availability == CompanionAvailability.online);
    final pending = state.hasPendingCreate;
    final canSubmit =
        !busy &&
        (pending || (sku != null && (!custom || policy?.selfCreate == true)));
    final button = pending
        ? '重试原请求'
        : audition
        ? '开始试音'
        : designated
        ? (members.isEmpty || fullTeam && members.length != sku?.members
              ? '选择陪玩师'
              : '提交指定订单')
        : custom
        ? '提交自定义订单'
        : '开始匹配';
    return PopScope(
      canPop: !busy,
      child: DetailScaffold(
        title: '服务详情与下单',
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: AbsorbPointer(
            absorbing: busy || pending,
            child: Form(
              key: form,
              onChanged: () => setState(() {}),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CheckoutHeroCard(service: service),
                  if (state.isLive &&
                      state.authenticated &&
                      service.favorited != null)
                    RelationButton(
                      key: ValueKey((state.noticeSession, service.id)),
                      follow: false,
                      id: service.id,
                      selected: service.favorited!,
                    ),
                  TwitchSectionHeader(
                    key: specAnchor,
                    title: '服务规格（${skus.length}）',
                    accent: TwitchDiscoveryColors.serviceLime,
                  ),
                  TwitchCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ServiceSpecificationPicker(
                          skus: skus,
                          order: service.specificationOrder,
                          selected: sku,
                          exactLevel: fixed != null,
                          onChanged: _selectSku,
                        ),
                        if (sku == null && skus.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              '推荐规格已失效，请重新选择',
                              style: TextStyle(
                                color: OriginColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (sku != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: OriginColors.limeSoft.withValues(
                                alpha: .55,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: OriginColors.limeSoftBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.signal,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Text(
                                    '已选规格',
                                    style: TextStyle(
                                      color: OriginColors.ink,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    sku!.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${unitPrice ?? '—'} / ${sku!.unit}',
                                  style: const TextStyle(
                                    color: OriginColors.accent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (intro.isNotEmpty) ...[
                          const Divider(
                            height: 24,
                            color: OriginColors.divider,
                          ),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text(
                              '服务说明',
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          ServiceIntroduction(text: intro),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TwitchCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!state.authenticated)
                          _CheckoutAuxPill(
                            label: '登录查看下单方式',
                            icon: Icons.login_rounded,
                            onTap: () => ensureSignedIn(context),
                          ),
                        if (policy?.selfCreate == true)
                          _CheckoutAuxPill(
                            label: custom ? '返回普通下单' : '没我要的，自定义下单',
                            icon: custom
                                ? Icons.tune_rounded
                                : Icons.auto_awesome_rounded,
                            highlighted: custom,
                            onTap: _toggleCustom,
                          ),
                        if (policyError != null)
                          _CheckoutAuxPill(
                            label: '重试下单策略',
                            icon: Icons.refresh_rounded,
                            onTap: () => _readPolicy(state),
                          ),
                        Container(
                          decoration: BoxDecoration(
                            color: OriginColors.raised,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: TwitchDiscoveryColors.pillBorder,
                            ),
                          ),
                          child: ServiceConsultButton(
                            intent: supportIntent,
                            label: policy?.selfCreate == true || loadingPolicy
                                ? '联系客服'
                                : '没我想要的，联系客服',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!custom) ...[
                    const TwitchSectionHeader(
                      title: '数量与加价',
                      accent: OriginColors.accent,
                    ),
                    TwitchCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '购买数量',
                                      style: TextStyle(
                                        color: OriginColors.text,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${PurchaseQuantity.format(q.min)} 起拍 · 步长 ${PurchaseQuantity.format(q.step)}',
                                      style: const TextStyle(
                                        color: OriginColors.muted,
                                        fontSize: 11.5,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: OriginColors.raised,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: TwitchDiscoveryColors.pillBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      key: const Key('quantity-minus'),
                                      tooltip: '减少数量',
                                      onPressed: quantity <= q.min
                                          ? null
                                          : () => setState(
                                              () => quantity -= q.step,
                                            ),
                                      icon: const Icon(
                                        Icons.remove_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _editQuantity,
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(56, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        foregroundColor: OriginColors.text,
                                      ),
                                      child: Text(
                                        '${PurchaseQuantity.format(quantity)} ${sku?.unit ?? ''}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      key: const Key('quantity-plus'),
                                      tooltip: '增加数量',
                                      onPressed: quantity >= q.max
                                          ? null
                                          : () => setState(
                                              () => quantity += q.step,
                                            ),
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(
                            height: 22,
                            color: OriginColors.divider,
                          ),
                          Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '整单加价',
                                      style: TextStyle(
                                        color: OriginColors.text,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      '可用于优先调度或额外加急',
                                      style: TextStyle(
                                        color: OriginColors.muted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                onPressed: _editExtra,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(76, 40),
                                  backgroundColor: extra > 0
                                      ? OriginColors.limeSoft
                                      : OriginColors.raised,
                                  foregroundColor: extra > 0
                                      ? OriginColors.accentDeep
                                      : OriginColors.text,
                                  side: BorderSide(
                                    color: extra > 0
                                        ? OriginColors.accent
                                        : TwitchDiscoveryColors.pillBorder,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  extra > 0 ? '整单加价 +$extra $currency' : '加价',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const TwitchSectionHeader(
                    title: '履约安排',
                    accent: TwitchDiscoveryColors.supportMint,
                  ),
                  TwitchCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: TwitchDiscoveryColors.supportMint,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '履约时间',
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _CheckoutChoiceButton(
                                icon: Icons.bolt_rounded,
                                label: '即时服务',
                                selected: schedule == '立即开始',
                                enabled: instant,
                                accent: OriginColors.signal,
                                onTap: () => _setTime('立即开始'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CheckoutChoiceButton(
                                icon: Icons.calendar_month_rounded,
                                label: schedule == null || schedule == '立即开始'
                                    ? '预约时间'
                                    : schedule!,
                                selected:
                                    schedule != null && schedule != '立即开始',
                                enabled: !audition,
                                accent: TwitchDiscoveryColors.supportMint,
                                onTap: _pickTime,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24, color: OriginColors.divider),
                        const Row(
                          children: [
                            Icon(
                              Icons.groups_rounded,
                              size: 16,
                              color: OriginColors.accent,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '选人模式',
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (fixed == null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!fullTeam)
                                _CheckoutChoiceButton(
                                  icon: Icons.auto_awesome_rounded,
                                  label: '系统匹配',
                                  selected: method == _Selection.match,
                                  enabled: true,
                                  accent: OriginColors.signal,
                                  onTap: () => _method(_Selection.match),
                                ),
                              if (!custom)
                                _CheckoutChoiceButton(
                                  icon: Icons.mic_rounded,
                                  label: '试音下单',
                                  selected: audition,
                                  enabled: instant,
                                  accent: TwitchDiscoveryColors.supportMint,
                                  onTap: () => _method(_Selection.audition),
                                ),
                              _CheckoutChoiceButton(
                                icon: Icons.person_search_rounded,
                                label: '指定陪玩师',
                                selected: designated,
                                enabled: true,
                                accent: OriginColors.accent,
                                onTap: () => _method(_Selection.designated),
                              ),
                            ],
                          )
                        else
                          _FixedCompanionTile(companion: fixed!),
                        if (designated && fixed == null) ...[
                          const SizedBox(height: 12),
                          _TeamSelectionTile(
                            members: members,
                            requiredCount: sku?.members ?? 0,
                            fullTeam: fullTeam,
                            onTap: _pickTeam,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (custom || service.requirementFields.isNotEmpty) ...[
                    TwitchSectionHeader(
                      title: custom ? '自定义需求' : '需求信息',
                      accent: OriginColors.accent,
                    ),
                    TwitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (custom) ...[
                            if (intro.isNotEmpty)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () => description.text =
                                      introductionText(intro),
                                  icon: const Icon(
                                    Icons.content_paste_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('引用服务介绍'),
                                ),
                              ),
                            TextFormField(
                              controller: description,
                              minLines: 3,
                              maxLines: null,
                              maxLength: 2000,
                              decoration: InputDecoration(
                                labelText: '自定义需求（必填）',
                                filled: true,
                                fillColor: OriginColors.raised,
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
                                    color: OriginColors.accent,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              validator: (v) =>
                                  (v ?? '').trim().isEmpty ||
                                      v!.trim().length > 2000
                                  ? '请填写 1–2000 字需求'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: amount,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: '自定义整单价（$currency）',
                                filled: true,
                                fillColor: OriginColors.raised,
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
                                    color: OriginColors.accent,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              validator: (v) => (_money(v ?? '') ?? 0) <= 0
                                  ? '请输入正整数整单价'
                                  : null,
                            ),
                          ] else
                            for (final field in service.requirementFields)
                              ServiceRequirementInput(
                                key: ValueKey(field.key),
                                field: field,
                                controller: fields[field.key]!,
                              ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        bottom: TwitchBottomActionBar(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '「${state.pendingProductName}」创建结果待确认，请重试原请求。',
                    style: const TextStyle(
                      color: OriginColors.warning,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          error!,
                          style: const TextStyle(
                            color: OriginColors.warning,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: busy ? null : _refreshDetail,
                        child: const Text('刷新规格'),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          audition
                              ? '进入试音房不扣款'
                              : custom
                              ? '约定整单价'
                              : '合计（指导价）',
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          audition
                              ? '选齐 ${sku?.members ?? 1} 位后确认报价${extra > 0 ? ' · 加价 $extra' : ''}'
                              : '${total ?? '—'} $currency',
                          style: const TextStyle(
                            color: OriginColors.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            height: 1.15,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!audition && !custom && sku != null)
                          Text(
                            '${unitPrice ?? '—'} / ${sku!.unit} × ${PurchaseQuantity.format(quantity)}${extra == 0 ? '' : ' + $extra'}',
                            style: const TextStyle(
                              color: OriginColors.muted,
                              fontSize: 11,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    key: const Key('published-submit'),
                    onPressed: canSubmit
                        ? () => _submit(recover: pending)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(124, 48),
                      backgroundColor: OriginColors.signal,
                      foregroundColor: OriginColors.ink,
                      side: const BorderSide(color: OriginColors.limeBorder),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    child: Text(busy ? '正在提交…' : button),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckoutHeroCard extends StatelessWidget {
  const _CheckoutHeroCard({required this.service});

  final ClubService service;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      service.game,
      service.gameplay,
    ].where((s) => s.isNotEmpty).join('  /  ');
    final hasArt = service.coverUrl.isNotEmpty || service.coverAsset.isNotEmpty;

    return TwitchCard(
      padding: EdgeInsets.zero,
      borderColor: service.featured
          ? OriginColors.limeSoftBorder
          : TwitchDiscoveryColors.pillBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            child: SizedBox(
              height: 176,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (service.coverUrl.isNotEmpty)
                    ServicePhoto(
                      url: service.coverUrl,
                      label: service.name,
                      height: 176,
                    )
                  else if (hasArt)
                    OriginMedia(
                      asset: service.coverAsset,
                      fit: BoxFit.cover,
                      semanticLabel: '${service.game} 服务封面',
                    )
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFEFF6FF),
                            OriginColors.limeWash,
                            OriginColors.mintWash,
                          ],
                        ),
                      ),
                    ),
                  const IgnorePointer(
                    child: DecoratedBox(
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
                  ),
                  if (service.featured || service.game.isNotEmpty)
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
                  if (subtitle.isNotEmpty || service.primaryCategory.isNotEmpty)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Row(
                        children: [
                          if (subtitle.isNotEmpty)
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
                                  subtitle,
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
                            if (subtitle.isNotEmpty) const SizedBox(width: 6),
                            TwitchFrostedStatPill(
                              label: service.primaryCategory,
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 19.5,
                    height: 1.25,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (service.shortDescription.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    service.shortDescription,
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
                if (service.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in service.tags)
                        Container(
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
                    ],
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

class _CheckoutAuxPill extends StatelessWidget {
  const _CheckoutAuxPill({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: highlighted ? OriginColors.limeWash : OriginColors.raised,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlighted
                  ? OriginColors.accent
                  : TwitchDiscoveryColors.pillBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: highlighted
                    ? OriginColors.accentDeep
                    : OriginColors.secondary,
              ),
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

class _CheckoutChoiceButton extends StatelessWidget {
  const _CheckoutChoiceButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final solidSignal = selected && accent == OriginColors.signal;
    final fg = solidSignal
        ? OriginColors.ink
        : selected
        ? OriginColors.text
        : OriginColors.secondary;
    final iconColor = solidSignal
        ? OriginColors.ink
        : selected
        ? accent
        : OriginColors.secondary;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : .42,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: solidSignal
                    ? OriginColors.signal
                    : selected
                    ? accent.withValues(alpha: .12)
                    : OriginColors.raised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: solidSignal
                      ? OriginColors.limeBorder
                      : selected
                      ? accent.withValues(alpha: .55)
                      : TwitchDiscoveryColors.pillBorder,
                  width: selected ? 1.25 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: iconColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 12.5,
                        fontWeight: selected
                            ? FontWeight.w900
                            : FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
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

class _FixedCompanionTile extends StatelessWidget {
  const _FixedCompanionTile({required this.companion});

  final Companion companion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: OriginColors.limeWash,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OriginColors.limeSoftBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: OriginMedia.forCompanion(
                companion,
                alignment: const Alignment(0, -0.25),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '指定陪玩 · ${companion.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${companion.statusLabel} · 评分 ${companion.rating > 0 ? companion.rating : '—'}',
                  style: const TextStyle(
                    color: OriginColors.info,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.verified_rounded,
            size: 18,
            color: OriginColors.info,
          ),
        ],
      ),
    );
  }
}

class _TeamSelectionTile extends StatelessWidget {
  const _TeamSelectionTile({
    required this.members,
    required this.requiredCount,
    required this.fullTeam,
    required this.onTap,
  });

  final List<Companion> members;
  final int requiredCount;
  final bool fullTeam;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasMembers = members.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: hasMembers ? OriginColors.limeWash : OriginColors.raised,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasMembers
                  ? OriginColors.accent.withValues(alpha: .5)
                  : TwitchDiscoveryColors.pillBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: OriginColors.limeSoft,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: OriginColors.limeSoftBorder),
                ),
                child: const Icon(
                  Icons.person_search_rounded,
                  color: OriginColors.accentDeep,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasMembers
                          ? members.map((m) => m.name).join('、')
                          : '选择陪玩师',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '已指定 ${members.length} / $requiredCount 位${fullTeam ? ' · 须选齐' : ' · 剩余名额由系统匹配'}',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hasMembers ? '更换' : '去选择',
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
    );
  }
}

class _ExtraAmountDialog extends StatefulWidget {
  const _ExtraAmountDialog({required this.initial, required this.currency});
  final int initial;
  final String currency;
  @override
  State<_ExtraAmountDialog> createState() => _ExtraAmountDialogState();
}

class _ExtraAmountDialogState extends State<_ExtraAmountDialog> {
  late final input = TextEditingController(text: '${widget.initial}');
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('设置整单加价'),
    content: TextField(
      controller: input,
      keyboardType: TextInputType.number,
      autofocus: true,
      decoration: InputDecoration(
        labelText: '加价金额（${widget.currency}）',
        errorText: error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          final money = _PublishedServiceCheckoutState._money(input.text);
          if (money == null) {
            setState(() => error = '请输入非负整数');
          } else {
            Navigator.pop(context, money);
          }
        },
        child: const Text('确认加价'),
      ),
    ],
  );
}
