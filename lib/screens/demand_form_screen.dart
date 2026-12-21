import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/order_repository.dart';
import '../widgets/service_requirement_input.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'identity_screen.dart';
import 'order_detail_screen.dart';

const _defaultFocusOptions = ['意识报点', '沟通配合', '对线细节', '团战决策', '节奏意识'];
const _defaultServerOptions = ['微信区', 'QQ区', 'WeGame 国服', 'Steam', '其他'];
const _defaultRankOptions = ['刚开始体验', '熟悉基础玩法', '稳定进阶', '高强度竞技'];

class DemandFormScreen extends StatefulWidget {
  const DemandFormScreen({
    super.key,
    required this.service,
    required this.sku,
    required this.schedule,
    required this.estimatedPrice,
    this.companion,
    this.purchaseMode = 'DIRECT',
    this.homepagePlaymateId,
  });

  final ClubService service;
  final ServiceSku sku;
  final String schedule;
  final int estimatedPrice;
  final Companion? companion;
  final String purchaseMode;
  final String? homepagePlaymateId;

  @override
  State<DemandFormScreen> createState() => _DemandFormScreenState();
}

class _DemandFormScreenState extends State<DemandFormScreen> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController(text: '星际旅人');
  final phoneController = TextEditingController(text: '13900002608');
  final goalController = TextEditingController();
  final noteController = TextEditingController();
  final gameNameController = TextEditingController();
  final fieldControllers = <String, TextEditingController>{};
  late ClubService service;
  String experience = '';
  String server = '';
  final selectedFocus = <String>{};
  bool agreed = false;
  bool submitting = false;
  bool loading = false;
  String? loadError;
  String? requestFingerprint;
  String? requestNo;
  bool get live => ClubScope.maybeOf(context)?.isLive ?? false;

  List<ServiceRequirementField> get _remoteFields => service.requirementFields;

  bool get _useRemoteFields => live || _remoteFields.isNotEmpty;

  List<String> get _focusOptions {
    if (service.tags.isNotEmpty) return service.tags;
    return _defaultFocusOptions;
  }

  String get _submitLabel {
    if (submitting) return '正在提交...';
    if (loading) return '正在加载服务...';
    if (ClubScope.maybeOf(context)?.hasPendingCreate == true) return '重试原请求';
    if (widget.purchaseMode == 'AUDITION') return '开始试音';
    return widget.companion == null ? '开始匹配陪玩师' : '提交订单，等待陪玩师确认';
  }

  @override
  void initState() {
    super.initState();
    service = widget.service;
    _bindRemoteFields(_remoteFields);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prefillContact();
      if (!service.detailsLoaded) _hydrate();
    });
  }

  void _bindRemoteFields(List<ServiceRequirementField> fields) {
    for (final field in fields) {
      fieldControllers.putIfAbsent(field.key, TextEditingController.new);
    }
  }

  void _prefillContact() {
    final state = ClubScope.maybeOf(context);
    if (state == null || !state.isLive) return;
    final user = state.currentUser;
    if (user == null) return;
    if (user.nickname.trim().isNotEmpty) {
      nameController.text = user.nickname.trim();
    }
    if (user.mobile.isNotEmpty) {
      phoneController.text = user.mobile;
    }
  }

  Future<void> _hydrate() async {
    final state = ClubScope.maybeOf(context);
    if (state == null || !state.isLive) return;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final detail = await state.hydrateService(widget.service, strict: true);
      if (!mounted) return;
      setState(() {
        service = detail;
        _bindRemoteFields(detail.requirementFields);
        if (!detail.skus.any(
          (item) => item.id == widget.sku.id && item.available,
        )) {
          loadError = '所选规格已下架，请返回重新选择';
        }
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => loadError = error is ApiError ? error.message : '服务资料加载失败',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    goalController.dispose();
    noteController.dispose();
    gameNameController.dispose();
    for (final controller in fieldControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '填写需求',
      scene: BackdropScene.find,
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            if (loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(),
              ),
            if (loadError != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TwitchCard(
                  backgroundColor: OriginColors.warning.withValues(alpha: .08),
                  borderColor: OriginColors.warning.withValues(alpha: .45),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          loadError!,
                          style: const TextStyle(
                            color: OriginColors.warning,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _hydrate,
                        child: const Text('刷新服务资料'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            TwitchCard(
              borderColor: TwitchDiscoveryColors.pillBorder,
              child: Row(
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: OriginMedia(
                        url: service.coverUrl,
                        asset: service.coverAsset,
                        fit: BoxFit.cover,
                        semanticLabel: '${service.game} 服务封面',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.sku.name,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              widget.schedule,
                              style: const TextStyle(
                                color: TwitchDiscoveryColors.supportMint,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (widget.companion != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.limeSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: OriginColors.limeSoftBorder,
                                  ),
                                ),
                                child: Text(
                                  '指定 · ${widget.companion!.name}',
                                  style: const TextStyle(
                                    color: OriginColors.accentDeep,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.raised,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  widget.purchaseMode == 'AUDITION'
                                      ? '试音选人'
                                      : '系统匹配',
                                  style: const TextStyle(
                                    color: OriginColors.secondary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.purchaseMode == 'AUDITION'
                        ? '试音\n不扣款'
                        : '${widget.estimatedPrice}\n${ClubScope.maybeOf(context)?.playerCurrencyName ?? '钻石'}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: OriginColors.accent,
                      fontSize: 14.5,
                      height: 1.25,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (!live) ...[
              const TwitchSectionHeader(
                title: '联系信息',
                accent: TwitchDiscoveryColors.supportMint,
              ),
              TwitchCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: _inputDecoration('玩家昵称'),
                      validator: (value) =>
                          value == null || value.trim().length < 2
                          ? '请输入至少 2 个字的昵称'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: _inputDecoration('手机号'),
                      validator: (value) =>
                          value == null || !RegExp(r'^1\d{10}$').hasMatch(value)
                          ? '请输入正确的 11 位手机号'
                          : null,
                    ),
                  ],
                ),
              ),
            ],
            const TwitchSectionHeader(
              title: '服务资料',
              accent: OriginColors.accent,
            ),
            TwitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_useRemoteFields)
                    ..._remoteFields.map(_buildRemoteField)
                  else ...[
                    _buildSelectField(
                      keyName: 'fallback-server',
                      label: '游戏区服',
                      value: server,
                      options: _defaultServerOptions,
                      onChanged: (value) => setState(() => server = value),
                    ),
                    const SizedBox(height: 14),
                    _buildSelectField(
                      keyName: 'fallback-rank',
                      label: '当前水平',
                      value: experience,
                      options: _defaultRankOptions,
                      onChanged: (value) => setState(() => experience = value),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: gameNameController,
                      decoration: _inputDecoration(
                        '游戏昵称（选填）',
                        hintText: '用于开局前核对，请勿填写账号密码',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '希望重点关注',
                      style: TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _focusOptions
                          .map(
                            (focus) => TwitchCategoryPill(
                              key: Key('demand-focus-chip-$focus'),
                              label: focus,
                              selected: selectedFocus.contains(focus),
                              selectedColor: OriginColors.accent,
                              selectedTextColor: OriginColors.accentDeep,
                              outlinedSelected: true,
                              onTap: () => setState(
                                () => selectedFocus.contains(focus)
                                    ? selectedFocus.remove(focus)
                                    : selectedFocus.add(focus),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: goalController,
                      maxLines: 4,
                      maxLength: 300,
                      decoration: _inputDecoration(
                        '本次训练目标（选填）',
                        hintText: '例如：减少无信息转点，明确小队开战口令',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextFormField(
                    controller: noteController,
                    maxLines: 3,
                    maxLength: 300,
                    decoration: _inputDecoration(
                      '补充说明（选填）',
                      hintText: '例如：沟通偏好、可接受的时间浮动或其他需要客服关注的事项',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: TwitchNoticeBanner(
                message: widget.purchaseMode == 'AUDITION'
                    ? '开始试音不扣款。候选进入后默认闭麦，你可授权开麦；选定陪玩后按实时报价确认支付。'
                    : widget.companion == null
                    ? '提交不扣款。匹配成功后确认陪玩报价并支付，也可重新匹配或取消。'
                    : '提交不扣款。陪玩确认接单后，再由你核对最终报价并支付。',
                tone: TwitchDiscoveryColors.supportMint,
                icon: Icons.verified_user_outlined,
              ),
            ),
            const TwitchSectionHeader(
              title: '服务规则',
              accent: TwitchDiscoveryColors.serviceLime,
              padding: EdgeInsets.only(top: 6, bottom: 10),
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardBg,
              borderColor: TwitchDiscoveryColors.pillBorder,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: TwitchDiscoveryColors.supportMint.withValues(
                            alpha: .12,
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: TwitchDiscoveryColors.supportMint,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '玩家本人参与承诺',
                        style: TextStyle(
                          color: OriginColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '本人将在服务过程中在线并亲自操作，不向陪玩提供账号密码，不要求代打或结果承诺。',
                    style: TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    key: const Key('demand-agree'),
                    value: agreed,
                    activeColor: OriginColors.accent,
                    checkColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      '我已阅读并同意服务规则',
                      style: TextStyle(
                        color: OriginColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onChanged: (value) =>
                        setState(() => agreed = value ?? false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottom: TwitchBottomActionBar(
        padding: const EdgeInsets.all(14),
        child: PrimaryButton(
          key: const Key('demand-submit'),
          label: _submitLabel,
          icon: Icons.send_rounded,
          onPressed:
              submitting ||
                  loading ||
                  loadError != null ||
                  (live && !service.detailsLoaded)
              ? null
              : _submit,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hintText}) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      filled: true,
      fillColor: OriginColors.raised,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: OriginColors.accent, width: 1.2),
      ),
    );
  }

  Widget _buildSelectField({
    required String keyName,
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      key: Key(keyName),
      initialValue: value.isEmpty ? null : value,
      dropdownColor: TwitchDiscoveryColors.cardBg,
      decoration: _inputDecoration(label),
      hint: Text('请选择$label'),
      items: options
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: (next) => onChanged(next ?? ''),
    );
  }

  Widget _buildRemoteField(ServiceRequirementField field) =>
      ServiceRequirementInput(
        key: ValueKey(field.key),
        field: field,
        controller: fieldControllers[field.key]!,
      );

  Map<String, String> _requirementValues() {
    if (!_useRemoteFields) return const {};
    final values = <String, String>{};
    for (final field in _remoteFields) {
      final value = fieldControllers[field.key]?.text.trim() ?? '';
      if (value.isNotEmpty) values[field.key] = value;
    }
    return values;
  }

  String _composedNote() {
    final note = noteController.text.trim();
    if (_useRemoteFields) return note;
    final extras = <String>[
      if (server.isNotEmpty) '游戏区服：$server',
      if (experience.isNotEmpty) '当前水平：$experience',
      if (gameNameController.text.trim().isNotEmpty)
        '游戏昵称：${gameNameController.text.trim()}',
      if (selectedFocus.isNotEmpty) '希望重点关注：${selectedFocus.join('、')}',
      if (goalController.text.trim().isNotEmpty)
        '本次训练目标：${goalController.text.trim()}',
    ];
    if (extras.isEmpty) return note;
    if (note.isEmpty) return extras.join('\n');
    return '${extras.join('\n')}\n$note';
  }

  Future<void> _submit() async {
    if (submitting || loading || loadError != null) return;
    final state = ClubScope.of(context);
    if (state.isLive && !state.authenticated) {
      if (!await ensureSignedIn(context) || !mounted) return;
    }
    if (!state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    final pending = state.hasPendingCreate;
    if (!pending && !(formKey.currentState?.validate() ?? false)) return;
    if (!pending && !agreed) {
      showOriginMessage(context, '请先阅读并同意服务规则');
      return;
    }
    if (!mounted) return;
    if (state.isLive) {
      final values = _requirementValues();
      final note = _composedNote();
      final fingerprint = jsonEncode({
        'service': service.id,
        'sku': widget.sku.id,
        'mode': widget.purchaseMode,
        'companion': widget.companion?.id,
        'schedule': widget.schedule,
        'version': service.requirementSchemaVersion,
        'values': values,
        'note': note,
      });
      if (fingerprint != requestFingerprint) {
        requestFingerprint = fingerprint;
        requestNo = const Uuid().v4();
      }
      setState(() => submitting = true);
      try {
        final order = pending
            ? await state.retryPendingCreate()
            : await state.createOrder(
                CreateOrderCommand(
                  service: service,
                  sku: widget.sku,
                  scheduleLabel: widget.schedule,
                  companion: widget.companion,
                  homepagePlaymateId: widget.homepagePlaymateId,
                  requirementValues: values,
                  note: note,
                  requirementSchemaVersion: service.requirementSchemaVersion,
                  purchaseMode: widget.purchaseMode,
                  requestNo: requestNo,
                ),
              );
        if (!mounted) return;
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) =>
                OrderDetailScreen(order: order, openAudition: order.isAudition),
          ),
        );
      } on ApiError catch (error) {
        if (mounted) showOriginMessage(context, error.message);
      } catch (_) {
        if (mounted) showOriginMessage(context, '网络异常，请检查您的网络');
      } finally {
        if (mounted) setState(() => submitting = false);
      }
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.check_circle_rounded,
          color: OriginColors.success,
          size: 42,
        ),
        title: const Text('需求已提交'),
        content: const Text('提交不会扣除钻石。陪玩或客服确认最终报价后，再由你确认并支付。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('查看订单'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            OrderDetailScreen(order: MockData.orderById('ord-reviewing')),
      ),
    );
  }
}
