import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'recharge_screen.dart';
import 'wallet_history_screen.dart';

class WalletDetailScreen extends StatelessWidget {
  const WalletDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final currencyName = state.playerCurrencyName;
    if (state.wallet case final wallet?) {
      return DetailScaffold(
        title: '$currencyName详情',
        scene: BackdropScene.profile,
        body: SignedInGate(
          title: '$currencyName详情',
          subtitle: '查看$currencyName余额、充值与收支明细',
          safeTop: false,
          transparentBackdrop: true,
          child: _LiveWalletDetailBody(
            key: ObjectKey(state.currentUser),
            state: state,
            wallet: wallet,
          ),
        ),
      );
    }
    return DetailScaffold(
      title: '$currencyName详情',
      scene: BackdropScene.profile,
      body: _DemoWalletDetailBody(state: state),
    );
  }
}

class _DemoWalletDetailBody extends StatelessWidget {
  const _DemoWalletDetailBody({required this.state});

  final ClubState state;

  @override
  Widget build(BuildContext context) {
    final currencyName = state.playerCurrencyName;
    return ListView(
      padding: pagePadding,
      children: [
        _WalletSummaryCard(
          currencyName: currencyName,
          availableText: '${state.balance}',
          totalText: '${state.balance}',
          frozenText: '0',
          rateText: '1 元 = 10 $currencyName',
          onRecharge: () => pushScreen(context, const RechargeScreen()),
        ),
        TwitchSectionHeader(
          title: '$currencyName明细',
          accent: OriginColors.signal,
          padding: const EdgeInsets.only(top: 18, bottom: 10),
        ),
        _WalletFlowListCard(
          children: [
            for (var i = 0; i < WalletHistoryScreen.entries.length; i++)
              _WalletFlowTile(
                title: WalletHistoryScreen.entries[i].$1,
                detail: WalletHistoryScreen.entries[i].$2.replaceAll(
                  '钻石',
                  currencyName,
                ),
                time: WalletHistoryScreen.entries[i].$4,
                amountText: '${WalletHistoryScreen.entries[i].$3} $currencyName',
                positive: WalletHistoryScreen.entries[i].$5,
                isLast: i == WalletHistoryScreen.entries.length - 1,
              ),
          ],
        ),
      ],
    );
  }
}

class _LiveWalletDetailBody extends StatefulWidget {
  const _LiveWalletDetailBody({
    super.key,
    required this.state,
    required this.wallet,
  });

  final ClubState state;
  final WalletRepository wallet;

  @override
  State<_LiveWalletDetailBody> createState() => _LiveWalletDetailBodyState();
}

class _LiveWalletDetailBodyState extends State<_LiveWalletDetailBody> {
  int _page = 1;
  late Future<WalletSummary> _summaryFuture = widget.state.readPlayerWallet();
  late Future<PageResult<WalletEntry>> _flowsFuture = widget.wallet.flows(
    _page,
  );

  void _reloadSummary() {
    setState(() {
      _summaryFuture = widget.state.readPlayerWallet(refresh: true);
    });
  }

  void _loadFlows(int nextPage) {
    setState(() {
      _page = nextPage;
      _flowsFuture = widget.wallet.flows(_page);
    });
  }

  Future<void> _refresh() async {
    final summary = widget.state.readPlayerWallet(refresh: true);
    final flows = widget.wallet.flows(_page);
    setState(() {
      _summaryFuture = summary;
      _flowsFuture = flows;
    });
    try {
      await Future.wait<Object>([summary, flows]);
    } catch (_) {}
  }

  Future<void> _openRecharge() async {
    await pushScreen(context, const RechargeScreen());
    if (!mounted) return;
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final currencyName = state.playerCurrencyName;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding,
        children: [
          FutureBuilder<WalletSummary>(
            future: _summaryFuture,
            builder: (context, snapshot) {
              final summary = snapshot.data;
              final available =
                  summary?.availableBalance ?? state.playerAvailableBalance;
              final errorText = snapshot.hasError
                  ? _friendlyError(snapshot.error, '余额读取失败，请点击重试')
                  : null;
              final resolvedCurrency =
                  summary != null && summary.fundName.isNotEmpty
                  ? summary.fundName
                  : currencyName;
              return _WalletSummaryCard(
                currencyName: resolvedCurrency,
                availableText: available?.toString() ?? '—',
                totalText: summary != null
                    ? '${summary.balance}'
                    : (available?.toString() ?? '—'),
                frozenText: summary != null ? '${summary.frozenBalance}' : '—',
                rateText: summary?.displayText ?? '',
                loading: snapshot.connectionState != ConnectionState.done,
                errorText: errorText,
                onRetry: _reloadSummary,
                onRecharge: _openRecharge,
              );
            },
          ),
          TwitchSectionHeader(
          title: '$currencyName明细',
          accent: OriginColors.signal,
          padding: const EdgeInsets.only(top: 18, bottom: 10),
        ),
          FutureBuilder<PageResult<WalletEntry>>(
            future: _flowsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return TwitchEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: _friendlyError(snapshot.error, '明细加载失败，请稍后重试'),
                  subtitle: '请检查网络后重试刷新流水',
                  actionLabel: '重试',
                  onAction: () => _loadFlows(_page),
                  accent: OriginColors.danger,
                );
              }
              final result = snapshot.requireData;
              if (result.list.isEmpty) {
                return TwitchEmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: '暂无$currencyName明细',
                  subtitle: '充值、下单与消费记录会显示在这里',
                  accent: OriginColors.signal,
                );
              }
              return Column(
                children: [
                  _WalletFlowListCard(
                    children: [
                      for (var i = 0; i < result.list.length; i++)
                        _WalletFlowTile(
                          title: result.list[i].title,
                          detail: result.list[i].detail,
                          time: result.list[i].time,
                          amountText: _formatChange(
                            result.list[i],
                            currencyName,
                          ),
                          positive: (result.list[i].change ?? 0) > 0,
                          isLast: i == result.list.length - 1,
                        ),
                    ],
                  ),
                  if (_page > 1 || _page * 20 < result.total)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _page > 1
                                ? () => _loadFlows(_page - 1)
                                : null,
                            child: const Text('上一页'),
                          ),
                          Text('第 $_page 页'),
                          TextButton(
                            onPressed: _page * 20 < result.total
                                ? () => _loadFlows(_page + 1)
                                : null,
                            child: const Text('下一页'),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatChange(WalletEntry entry, String fallbackCurrency) {
    final unit = entry.currency.isEmpty ? fallbackCurrency : entry.currency;
    final change = entry.change;
    if (change == null) return '— $unit';
    final prefix = change > 0 ? '+' : '';
    return '$prefix$change $unit';
  }

  String _friendlyError(Object? error, String fallback) {
    if (error is ApiError && error.message.trim().isNotEmpty) {
      return error.message;
    }
    return fallback;
  }
}

class _WalletSummaryCard extends StatelessWidget {
  const _WalletSummaryCard({
    required this.currencyName,
    required this.availableText,
    required this.totalText,
    required this.frozenText,
    required this.rateText,
    required this.onRecharge,
    this.loading = false,
    this.errorText,
    this.onRetry,
  });

  final String currencyName;
  final String availableText;
  final String totalText;
  final String frozenText;
  final String rateText;
  final VoidCallback onRecharge;
  final bool loading;
  final String? errorText;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xE016212C), Color(0xE010161F)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OriginColors.signal.withValues(alpha: .42)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1FD9FF55),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: OriginColors.signal.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: OriginColors.signal.withValues(alpha: .4),
                  ),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: OriginColors.signal,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '可用$currencyName',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (rateText.isNotEmpty)
                      Text(
                        rateText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              text: availableText,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                height: 1.1,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              children: [
                TextSpan(
                  text: '  $currencyName',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _BalanceMetric(label: '账户总额', value: totalText),
                ),
                Container(
                  width: 1,
                  height: 26,
                  color: TwitchDiscoveryColors.pillBorder,
                ),
                Expanded(
                  child: _BalanceMetric(label: '冻结中', value: frozenText),
                ),
              ],
            ),
          ),
          if (errorText != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    errorText!,
                    style: const TextStyle(
                      color: OriginColors.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('重试')),
              ],
            ),
          ],
          const SizedBox(height: 14),
          PrimaryButton(
            key: const Key('wallet-detail-recharge'),
            label: '立即充值',
            icon: Icons.add_card_rounded,
            onPressed: onRecharge,
          ),
          const SizedBox(height: 8),
          Text(
            '$currencyName仅用于俱乐部内服务消费与打赏，不可提现或转赠。',
            style: const TextStyle(color: OriginColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _BalanceMetric extends StatelessWidget {
  const _BalanceMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: OriginColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletFlowListCard extends StatelessWidget {
  const _WalletFlowListCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardGlass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _WalletFlowTile extends StatelessWidget {
  const _WalletFlowTile({
    required this.title,
    required this.detail,
    required this.time,
    required this.amountText,
    required this.positive,
    required this.isLast,
  });

  final String title;
  final String detail;
  final String time;
  final String amountText;
  final bool positive;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: Color(0x14EEF7F3))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                    ),
                  ),
                ],
                if (time.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    time,
                    style: const TextStyle(
                      color: OriginColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            amountText,
            style: TextStyle(
              color: positive ? OriginColors.success : OriginColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
