import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/apple_recharge.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class AppleRechargePanel extends StatefulWidget {
  const AppleRechargePanel({
    super.key,
    required this.club,
    required this.recharge,
  });

  final ClubState club;
  final AppleRecharge recharge;

  @override
  State<AppleRechargePanel> createState() => _AppleRechargePanelState();
}

class _AppleRechargePanelState extends State<AppleRechargePanel> {
  AppleRechargeProduct? _product;
  AppleRechargeCredit? _existingCredit;
  bool _busy = true;
  bool _awaitingApproval = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _existingCredit = widget.recharge.lastCredit;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_readBalance());
      unawaited(_load());
    });
  }

  Future<void> _readBalance() async {
    try {
      await widget.club.readPlayerWallet();
    } on ApiError {
      // The balance stays blank until the next successful wallet refresh.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiError catch (error) {
      _error = error.message;
      if (error.code == AppleRecharge.quoteChanged ||
          error.code == 'priceChanged') {
        _product = null;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
    await widget.recharge.recover();
    if (mounted) _product = await widget.recharge.loadProduct();
  });

  Future<void> _buy(AppleRechargeProduct product) => _run(() async {
    _existingCredit = widget.recharge.lastCredit;
    final result = await widget.recharge.purchase(product);
    _awaitingApproval = result == ApplePurchaseStatus.pending;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.recharge,
    builder: (context, _) {
      final club = widget.club;
      final product = _product;
      final lastCredit = widget.recharge.lastCredit;
      final credit = lastCredit != _existingCredit ? lastCredit : null;
      final pending = _awaitingApproval && credit == null;
      return ListView(
        padding: pagePadding,
        children: [
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: TwitchInfoRow(
              label: '可用余额',
              value:
                  '${club.playerAvailableBalance ?? '—'} ${club.playerCurrencyName}',
              valueColor: OriginColors.signal,
            ),
          ),
          const SizedBox(height: 14),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (product != null)
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TwitchInfoRow(
                    label: '充值金额',
                    value: product.displayPrice,
                    showDivider: true,
                  ),
                  TwitchInfoRow(
                    label: '预计到账（扣除 Apple 佣金后）',
                    value: '${product.diamondAmount} ${product.fundName}',
                    valueColor: OriginColors.signal,
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: '通过 App Store 充值',
                    icon: Icons.shopping_bag_outlined,
                    onPressed: _busy || pending ? null : () => _buy(product),
                  ),
                ],
              ),
            )
          else if (!_busy)
            PrimaryButton(label: '重新查询充值档', onPressed: _load),
          if (credit != null) ...[
            const SizedBox(height: 12),
            TwitchNoticeBanner(
              message:
                  '已到账 ${credit.diamondAmount} ${credit.fundName}\n充值单号 ${credit.rechargeOrderNo}',
              tone: OriginColors.success,
              icon: Icons.check_circle_outline_rounded,
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 12),
            TwitchNoticeBanner(
              message: 'App Store 正在处理付款，批准后将自动到账',
              tone: OriginColors.warning,
              icon: Icons.hourglass_top_rounded,
              actionLabel: '查询结果',
              onAction: _busy ? null : () => _run(widget.recharge.recover),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _awaitingApproval = false),
              child: const Text('请求已被拒绝，返回充值'),
            ),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            TwitchNoticeBanner(
              message: error,
              tone: OriginColors.danger,
              icon: Icons.error_outline_rounded,
              actionLabel: '查询结果',
              onAction: _busy || pending || product == null
                  ? null
                  : () => _run(widget.recharge.recover),
            ),
          ],
        ],
      );
    },
  );
}
