import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import 'identity_screen.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'recharge_screen.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.order});

  final ClubOrder order;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool confirmed = false;
  bool paying = false;
  bool loading = false;
  bool unresolved = false;
  String? error;
  String? confirmedQuote;
  String? requestQuote;
  String requestNo = const Uuid().v4();

  String _quoteKey(ClubOrder order) =>
      '${order.id}:${order.version}:${order.playmateId}:${order.quoteToken}:${order.teamVersion}:${order.memberQuoteToken}:${order.team.map((c) => c.id).join(',')}:${order.amount}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ClubScope.of(context).isLive) _refresh();
    });
  }

  Future<void> _refresh() async {
    setState(() {
      loading = true;
      error = null;
      confirmed = false;
      confirmedQuote = null;
    });
    try {
      await ClubScope.of(context).refreshOrder(widget.order.id);
      if (mounted) setState(() => unresolved = false);
    } catch (failure) {
      if (mounted) {
        setState(() {
          error = '$failure';
          unresolved = true;
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final order = state.orderById(widget.order.id) ?? widget.order;
    final currency = order.fundName.isNotEmpty
        ? order.fundName
        : state.playerCurrencyName;
    final alreadyPaid = state.isLive
        ? order.isPaid
        : state.paidOrderIds.contains(order.id);
    final insufficient = !alreadyPaid && state.balance < order.amount;

    return DetailScaffold(
      title: '确认支付',
      scene: BackdropScene.orders,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 124),
        children: [
          if (loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (error != null) ...[
            TwitchNoticeBanner(
              title: unresolved ? '支付状态待核实' : '状态异常',
              message: error!,
              tone: unresolved ? OriginColors.warning : OriginColors.danger,
              icon: unresolved
                  ? Icons.sync_problem_rounded
                  : Icons.error_outline_rounded,
              actionLabel: '刷新订单核实状态',
              onAction: paying || loading ? null : _refresh,
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xDC1C1630), Color(0xDC111822)],
              ),
              border: Border.all(
                color: OriginColors.signal.withValues(alpha: .55),
              ),
              boxShadow: [
                const BoxShadow(
                  color: Color(0x5204090D),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: OriginColors.signal.withValues(alpha: .10),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const TwitchLiveBadge(
                      label: '订单服务',
                      background: Color(0xFF1F2B1A),
                      foreground: OriginColors.signal,
                      showDot: false,
                    ),
                    const Spacer(),
                    Text(
                      order.number,
                      style: const TextStyle(
                        color: OriginColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  order.serviceName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  order.skuName,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.pillBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.memberCount > 1) ...[
                        Text(
                          '履约团队 · ${order.team.length}/${order.memberCount} 位',
                          style: const TextStyle(
                            color: TwitchDiscoveryColors.violetText,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (order.team.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final member in order.team)
                                TagPill(label: member.name, active: true),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          order.appointment,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ] else
                        Text(
                          '${order.playmateName} · ${order.appointment}',
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '最终报价',
                        style: TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${order.amount} $currency',
                      style: const TextStyle(
                        color: OriginColors.signal,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '余额支付',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            borderColor: insufficient
                ? OriginColors.warning.withValues(alpha: .6)
                : TwitchDiscoveryColors.pillBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (insufficient
                                ? OriginColors.warning
                                : OriginColors.signal)
                            .withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (insufficient
                                  ? OriginColors.warning
                                  : OriginColors.signal)
                              .withValues(alpha: .48),
                        ),
                      ),
                      child: Icon(
                        Icons.diamond_rounded,
                        color: insufficient
                            ? OriginColors.warning
                            : OriginColors.signal,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '可用余额',
                            style: TextStyle(
                              color: OriginColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${state.balance} $currency',
                            style: TextStyle(
                              color: insufficient
                                  ? OriginColors.warning
                                  : Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (insufficient)
                      FilledButton.tonal(
                        onPressed: () =>
                            pushScreen(context, const RechargeScreen()),
                        style: FilledButton.styleFrom(
                          backgroundColor: OriginColors.warning.withValues(
                            alpha: .18,
                          ),
                          foregroundColor: OriginColors.warning,
                          minimumSize: const Size(76, 40),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: const Text('去充值'),
                      ),
                  ],
                ),
                if (insufficient) ...[
                  const SizedBox(height: 10),
                  Text(
                    '还差 ${order.amount - state.balance} $currency，充值后即可完成支付。',
                    style: const TextStyle(
                      color: OriginColors.warning,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: CheckboxListTile(
              value:
                  (confirmed &&
                      (!state.isLive || confirmedQuote == _quoteKey(order))) ||
                  alreadyPaid,
              enabled: !alreadyPaid && !paying && !loading && !unresolved,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                '我已核对服务、预约时间和最终报价',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                '支付后将正式锁定服务安排',
                style: TextStyle(fontSize: 11.5, color: OriginColors.muted),
              ),
              onChanged: (value) => setState(() {
                confirmed = value ?? false;
                confirmedQuote = confirmed ? _quoteKey(order) : null;
              }),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                color: OriginColors.muted,
                size: 15,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  state.isLive
                      ? '将从账户余额扣除，支付后正式锁定服务安排'
                      : '本地 Mock 支付，不会发起真实扣款',
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      bottom: TwitchBottomActionBar(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: PrimaryButton(
          label: alreadyPaid
              ? '支付已完成'
              : paying
              ? '正在确认支付…'
              : '支付 ${order.amount} $currency',
          icon: alreadyPaid ? Icons.check_circle_rounded : Icons.lock_rounded,
          onPressed:
              alreadyPaid ||
                  paying ||
                  loading ||
                  unresolved ||
                  !confirmed ||
                  (state.isLive &&
                      (!order.canPay ||
                          order.quoteToken.isEmpty ||
                          !order.completeTeamQuote ||
                          !order.hasFinalPrice ||
                          confirmedQuote != _quoteKey(order)))
              ? null
              : () => _pay(order),
        ),
      ),
    );
  }

  Future<void> _pay(ClubOrder order) async {
    if (paying || unresolved || loading) return;
    final state = ClubScope.of(context);
    if (state.isLive && !state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    setState(() => paying = true);
    try {
      if (state.isLive) {
        final key = _quoteKey(order);
        if (key != requestQuote) {
          requestQuote = key;
          requestNo = const Uuid().v4();
        }
        await state.confirmAndPay(order, requestNo: requestNo);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 550));
        if (!mounted) return;
        if (!state.pay(order.id, order.amount)) {
          setState(() => paying = false);
          await _offerRecharge(context);
          return;
        }
      }
    } on ApiError catch (error) {
      if (!mounted) return;
      if (state.isLive && await _recoverPayment(order, error.message)) return;
      if (!mounted) return;
      setState(() => paying = false);
      if (error.message.contains('余额') || error.message.contains('不足')) {
        await _offerRecharge(context);
        return;
      }
      showOriginMessage(context, error.message);
      return;
    } catch (_) {
      if (!mounted) return;
      if (state.isLive && await _recoverPayment(order, '网络异常，支付结果需核实')) return;
      if (!mounted) return;
      setState(() => paying = false);
      showOriginMessage(context, '网络异常，请检查您的网络');
      return;
    }
    if (!mounted) return;
    final currency = order.fundName.isNotEmpty
        ? order.fundName
        : ClubScope.of(context).playerCurrencyName;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.check_circle_rounded,
          color: OriginColors.success,
          size: 48,
        ),
        title: const Text('支付成功'),
        content: Text('${order.amount} $currency 已支付，可进入订单房与陪玩沟通。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('完成'),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  Future<bool> _recoverPayment(ClubOrder order, String message) async {
    final state = ClubScope.of(context);
    try {
      final latest = await state.refreshOrder(order.id);
      if (!mounted) return true;
      if (latest.isPaid) {
        showOriginMessage(context, '已核实支付成功');
        Navigator.pop(context, true);
        return true;
      }
      setState(() {
        confirmed = false;
        confirmedQuote = null;
        error = message;
      });
      return false;
    } catch (_) {
      if (mounted) {
        setState(() {
          paying = false;
          unresolved = true;
          confirmed = false;
          error = '支付结果尚未确认，请刷新订单核实，暂不可重复支付';
        });
      }
      return true;
    }
  }

  Future<void> _offerRecharge(BuildContext context) async {
    final recharge = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('余额不足'),
        content: const Text('当前可用余额不足，请先充值。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('去充值'),
          ),
        ],
      ),
    );
    if (recharge == true && context.mounted) {
      await pushScreen(context, const RechargeScreen());
    }
  }
}
