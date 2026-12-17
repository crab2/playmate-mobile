import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import 'identity_screen.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/recharge_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class LiveRechargePanel extends StatefulWidget {
  const LiveRechargePanel({
    super.key,
    required this.club,
    required this.account,
    required this.openCashier,
  });

  final ClubState club;
  final CurrentAccount account;
  final Future<bool> Function(Uri) openCashier;

  @override
  State<LiveRechargePanel> createState() => _LiveRechargePanelState();
}

class _LiveRechargePanelState extends State<LiveRechargePanel>
    with WidgetsBindingObserver {
  final _amount = TextEditingController(text: '100');
  late final _repository = widget.club.recharges!;
  late final int? _sessionGeneration;
  RechargeWallet _wallet = RechargeWallet.wechat;
  RechargeRequest? _draft;
  RechargeOrder? _order;
  bool _loaded = false;
  bool _busy = false;
  bool _balanceFailed = false;
  bool _cancelUnconfirmed = false;
  String? _error;
  Timer? _poll;
  DateTime? _pollUntil;
  int _pollSeconds = 2;

  bool get _ownsScreen =>
      mounted && identical(widget.club.currentUser, widget.account);
  bool get _sameSession =>
      _ownsScreen && _sessionGeneration == widget.club.sessionGeneration;
  bool get _inForeground {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        ModalRoute.isCurrentOf(context) != false;
  }

  @override
  void initState() {
    super.initState();
    // Capture the login generation before any asynchronous recovery.
    _sessionGeneration = widget.club.sessionGeneration;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_sameSession) return;
      unawaited(_load());
      unawaited(_refreshBalance());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _amount.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _poll?.cancel();
    if (state == AppLifecycleState.resumed && _sameSession && _inForeground) {
      unawaited(_query());
    }
  }

  void _requireSession() {
    if (!_sameSession) {
      throw const ApiError(
        '登录状态已变化，请重新登录后继续充值',
        kind: ApiErrorKind.unauthorized,
      );
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !_ownsScreen) return;
    _poll?.cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _requireSession();
      await action();
    } on ApiError catch (error) {
      if (_ownsScreen) _error = error.message;
    } on Exception {
      if (_ownsScreen) _error = '暂时无法处理充值，请重试';
    } finally {
      if (_ownsScreen) {
        setState(() => _busy = false);
        _scheduleQuery();
      }
    }
  }

  Future<void> _load() => _run(() async {
    final recovery = await _repository.readRecovery(widget.account.id);
    _requireSession();
    switch (recovery) {
      case RechargeAttempt(:final id):
        await _showOrder(await _repository.get(id));
      case final RechargeRequest request:
        _restoreDraft(request);
      case null:
        final pending = await _repository.latestPending();
        if (pending != null) await _showOrder(pending);
    }
    _requireSession();
    _loaded = true;
  });

  void _restoreDraft(RechargeRequest request) {
    _draft = request;
    _amount.text = formatRechargeFen(request.amountFen);
    _wallet = request.wallet;
  }

  Future<void> _create() => _run(() async {
    final recovery = await _repository.readRecovery(widget.account.id);
    _requireSession();
    if (recovery is RechargeAttempt) {
      await _showOrder(await _repository.get(recovery.id));
      return;
    }
    if (recovery is RechargeRequest &&
        recovery.requestNo != _draft?.requestNo) {
      _restoreDraft(recovery);
      return;
    }
    final fen = parseRechargeFen(_amount.text);
    if (fen == null) {
      _error = '请输入 0.01 至 1,000,000 元，最多两位小数';
      return;
    }
    final request = _draft ?? RechargeRequest(const Uuid().v4(), fen, _wallet);
    await _repository.saveRecovery(widget.account.id, request);
    _requireSession();
    _draft = request;
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
    late final RechargeOrder order;
    try {
      order = await _repository.create(request);
    } on ApiError catch (error) {
      _requireSession();
      if (error.code == previousRechargePending) {
        final pending = await _repository.latestPending();
        if (pending != null) {
          await _showOrder(pending);
          return;
        }
      } else if (error.code == rechargeRealnameRequired) {
        if (mounted) await showIdentityPrompt(context);
        return;
      } else if (!rechargeInputRejected.contains(error.code)) {
        rethrow;
      }
      _requireSession();
      await _repository.saveRecovery(widget.account.id, null);
      _draft = null;
      rethrow;
    }
    await _showOrder(order);
  });

  Future<void> _showOrder(RechargeOrder order) async {
    _requireSession();
    final newPayment =
        order.status == RechargeStatus.paid &&
        _order?.status != RechargeStatus.paid;
    if (_order?.attemptId != order.attemptId) {
      _pollUntil = DateTime.now().add(const Duration(minutes: 5));
      _pollSeconds = 2;
    }
    setState(() {
      _draft = null;
      _order = order;
      _cancelUnconfirmed = false;
    });
    if (newPayment) unawaited(_refreshBalance(afterPayment: true));
    await _repository.saveRecovery(
      widget.account.id,
      order.status.isTerminal ? null : RechargeAttempt(order.attemptId),
    );
  }

  Future<void> _refreshBalance({bool afterPayment = false}) async {
    if (!_sameSession) return;
    try {
      if (afterPayment) {
        await widget.club.refreshWalletAfterRecharge();
      } else {
        await widget.club.readPlayerWallet(refresh: _balanceFailed);
      }
      if (_sameSession && _balanceFailed) {
        setState(() => _balanceFailed = false);
      }
    } on ApiError {
      if (_sameSession) setState(() => _balanceFailed = true);
    }
  }

  Future<void> _query() async {
    final current = _order;
    if (current == null || current.status.isTerminal) return;
    await _run(
      () async => _showOrder(await _repository.get(current.attemptId)),
    );
  }

  void _scheduleQuery() {
    _poll?.cancel();
    final order = _order;
    final until = _pollUntil;
    if (!_sameSession ||
        !_inForeground ||
        order == null ||
        until == null ||
        (order.status != RechargeStatus.pending &&
            order.status != RechargeStatus.unknown)) {
      return;
    }
    final deadline = order.deadline;
    final end = deadline != null && deadline.isBefore(until) ? deadline : until;
    final remaining = end.difference(DateTime.now());
    if (remaining <= Duration.zero) return;
    final interval = Duration(seconds: _pollSeconds);
    _poll = Timer(interval < remaining ? interval : remaining, () {
      if (!_sameSession || !_inForeground) return;
      _pollSeconds = (_pollSeconds * 2).clamp(2, 30);
      unawaited(_query());
    });
  }

  Future<void> _open() => _run(() async {
    final url = _order?.cashierUri(DateTime.now());
    if (url == null || _cancelUnconfirmed) {
      _error = '收银台暂不可打开，请先查询充值结果。';
      return;
    }
    try {
      if (await widget.openCashier(url)) return;
    } on Exception {
      // Keep the original order and let the player retry opening it.
    }
    _error = '无法打开收银台，请重试。';
  });

  Future<void> _cancel() async {
    final order = _order;
    if (order == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('取消这笔充值？'),
        content: const Text('已完成付款的订单会由服务端确认到账。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认取消'),
          ),
        ],
      ),
    );
    if (!_sameSession || !identical(order, _order)) return;
    if (confirmed != true) {
      _scheduleQuery();
      return;
    }
    await _run(() async {
      _cancelUnconfirmed = true;
      try {
        await _showOrder(await _repository.cancel(order.attemptId));
      } on ApiError catch (error) {
        _requireSession();
        await _showOrder(await _repository.get(order.attemptId));
        if (_order?.status.isTerminal != true) _error = error.message;
      }
    });
  }

  OrderTone _statusTone(RechargeStatus status) => switch (status) {
    RechargeStatus.paid => OrderTone.success,
    RechargeStatus.pending ||
    RechargeStatus.unknown ||
    RechargeStatus.manualReview => OrderTone.warning,
    _ => OrderTone.muted,
  };

  @override
  Widget build(BuildContext context) {
    final club = widget.club;
    final order = _order;
    return ListView(
      padding: pagePadding,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xDC1B2219), Color(0xDC111822)],
            ),
            border: Border.all(
              color: OriginColors.signal.withValues(alpha: .52),
            ),
            boxShadow: [
              BoxShadow(
                color: OriginColors.signal.withValues(alpha: .10),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: OriginColors.signal.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: OriginColors.signal.withValues(alpha: .52),
                  ),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: OriginColors.signal,
                  size: 24,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '可用余额',
                      style: TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${club.playerAvailableBalance ?? '—'} ${club.playerCurrencyName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_balanceFailed) ...[
          const SizedBox(height: 10),
          TwitchNoticeBanner(
            message: '余额刷新失败，点击重试',
            tone: OriginColors.warning,
            icon: Icons.refresh_rounded,
            actionLabel: '重试',
            onAction: () => _refreshBalance(
              afterPayment: order?.status == RechargeStatus.paid,
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        if (order != null)
          _buildOrder(order)
        else if (_loaded)
          _buildForm()
        else if (!_busy)
          PrimaryButton(label: '重新查询充值单', onPressed: _load),
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          TwitchNoticeBanner(
            message: error,
            tone: OriginColors.danger,
            icon: Icons.error_outline_rounded,
          ),
        ],
      ],
    );
  }

  Widget _buildForm() {
    final recovering = _draft != null;
    final canEdit = !_busy && !recovering;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TwitchSectionHeader(
          title: '充值金额与方式',
          accent: OriginColors.signal,
          padding: EdgeInsets.only(top: 2, bottom: 10),
        ),
        TwitchCard(
          backgroundColor: TwitchDiscoveryColors.cardGlass,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _amount,
                enabled: canEdit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: '充值金额（元）',
                  prefixText: '¥ ',
                ),
              ),
              if (canEdit) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in const ['60', '100', '200', '500'])
                      TwitchCategoryPill(
                        label: '¥$preset',
                        selected: _amount.text.trim() == preset,
                        selectedColor: OriginColors.signal,
                        selectedTextColor: OriginColors.bgDeep,
                        onTap: () => setState(() => _amount.text = preset),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                '支付方式',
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
                children: [
                  for (final wallet in RechargeWallet.values)
                    TwitchCategoryPill(
                      label: wallet.label,
                      selected: _wallet == wallet,
                      selectedColor: TwitchDiscoveryColors.violet,
                      onTap: canEdit
                          ? () => setState(() => _wallet = wallet)
                          : () {},
                    ),
                ],
              ),
              if (recovering) ...[
                const SizedBox(height: 12),
                const TwitchNoticeBanner(
                  message: '上次充值请求尚待确认，请按原金额和支付方式重试。',
                  tone: OriginColors.warning,
                  icon: Icons.hourglass_top_rounded,
                ),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: recovering ? '重试原充值请求' : '确认充值',
                icon: Icons.account_balance_wallet_rounded,
                onPressed: _busy ? null : _create,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrder(RechargeOrder order) {
    final status = order.status;
    final arrival = order.arrival;
    final pending = status == RechargeStatus.pending;
    final canPay =
        !_cancelUnconfirmed && order.cashierUri(DateTime.now()) != null;
    final canCancel =
        !_cancelUnconfirmed && status != RechargeStatus.manualReview;
    final currency = order.fundName.isEmpty
        ? widget.club.playerCurrencyName
        : order.fundName;
    final tone = _statusTone(status);

    return TwitchCard(
      backgroundColor: TwitchDiscoveryColors.cardGlass,
      borderColor: status == RechargeStatus.paid
          ? OriginColors.success.withValues(alpha: .55)
          : pending
          ? OriginColors.signal.withValues(alpha: .55)
          : TwitchDiscoveryColors.pillBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '充值进度',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              StatusPill(label: status.label, tone: tone),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (order.amountFen case final fen?)
                  Text(
                    '支付金额 ¥${formatRechargeFen(fen)}${order.wallet == null ? '' : ' · ${order.wallet!.label}'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                if (order.orderNo.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    '充值单号 ${order.orderNo}',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (status == RechargeStatus.paid && arrival != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '已到账 $arrival $currency',
                    style: const TextStyle(
                      color: OriginColors.signal,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (order.statusMessage.isNotEmpty &&
              order.statusMessage != status.label) ...[
            const SizedBox(height: 10),
            Text(
              order.statusMessage,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12.5,
              ),
            ),
          ],
          if (pending && canPay) ...[
            const SizedBox(height: 10),
            const TwitchNoticeBanner(
              message: '在收银台完成付款后，请返回 App 查看结果。',
              tone: TwitchDiscoveryColors.supportMint,
              icon: Icons.open_in_new_rounded,
            ),
          ] else if (pending && !_cancelUnconfirmed) ...[
            const SizedBox(height: 10),
            const TwitchNoticeBanner(
              message: '本机暂无法打开该订单的收银台。可以在 PC 客户端继续原单。',
              tone: OriginColors.warning,
              icon: Icons.info_outline_rounded,
            ),
          ],
          if (_cancelUnconfirmed) ...[
            const SizedBox(height: 10),
            const TwitchNoticeBanner(
              message: '取消结果尚未确认，请先查询原单。',
              tone: OriginColors.warning,
              icon: Icons.sync_problem_rounded,
            ),
          ],
          const SizedBox(height: 14),
          if (status.isTerminal)
            PrimaryButton(
              label: '再充一笔',
              icon: Icons.add_card_rounded,
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _order = null;
                      _loaded = true;
                      _error = null;
                    }),
            )
          else ...[
            if (canPay) ...[
              PrimaryButton(
                label: order.wallet == null
                    ? '打开收银台'
                    : '打开${order.wallet!.label}收银台',
                icon: Icons.open_in_new_rounded,
                onPressed: _busy ? null : _open,
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: _busy ? null : _query,
              child: const Text('查询支付结果'),
            ),
            if (canCancel) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _busy ? null : _cancel,
                style: TextButton.styleFrom(
                  foregroundColor: OriginColors.danger,
                ),
                child: const Text('取消充值单'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
