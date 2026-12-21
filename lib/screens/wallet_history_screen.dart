import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'recharge_screen.dart';

class WalletHistoryScreen extends StatelessWidget {
  const WalletHistoryScreen({super.key});

  static const entries = <(String, String, String, String, bool)>[
    ('充值入账', '充值 ¥100，获得 1000 钻石', '+1000', '07-27 10:00', true),
    ('充值入账', '充值 ¥100，获得 1000 钻石', '+1000', '07-26 10:00', true),
    ('充值入账', '充值 ¥100，获得 1000 钻石', '+1000', '07-24 10:00', true),
    ('消费 · 三角洲行动复盘', '60 分钟行动复盘', '-720', '07-22 20:08', false),
    ('充值入账', '充值 ¥120，获得 1200 钻石', '+1200', '07-20 11:18', true),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (state.wallet case final wallet?) {
      return DetailScaffold(
        title: '账户记录',
        scene: BackdropScene.profile,
        body: SignedInGate(
          title: '账户记录',
          subtitle: '查看本人账户流水',
          safeTop: false,
          transparentBackdrop: true,
          child: _LiveFlows(key: ObjectKey(state.currentUser), wallet: wallet),
        ),
      );
    }
    return DetailScaffold(
      title: '账户记录',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [OriginColors.surface, Color(0xFFF6FDE4)],
              ),
              border: Border.all(color: OriginColors.limeSoftBorder),
              boxShadow: const [
                BoxShadow(
                  color: OriginColors.cardShadow,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: OriginColors.limeSoft,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: OriginColors.limeSoftBorder),
                  ),
                  child: const Icon(
                    Icons.diamond_rounded,
                    color: OriginColors.accent,
                    size: 23,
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
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${state.balance} 钻石',
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => pushScreen(context, const RechargeScreen()),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(68, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: const Text('充值'),
                ),
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '最近记录',
            accent: OriginColors.accent,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++)
                  _FlowRow(
                    title: entries[i].$1,
                    subtitle: entries[i].$2,
                    time: entries[i].$4,
                    amountText: '${entries[i].$3} 钻石',
                    positive: entries[i].$5,
                    showDivider: i < entries.length - 1,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlowRow extends StatelessWidget {
  const _FlowRow({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.amountText,
    required this.positive,
    this.showDivider = false,
  });

  final String title;
  final String subtitle;
  final String time;
  final String amountText;
  final bool positive;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final tone = positive ? OriginColors.success : OriginColors.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: OriginColors.divider)),
            )
          : null,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tone.withValues(alpha: .38)),
            ),
            child: Icon(
              positive
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,
              color: tone,
              size: 18,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amountText,
            style: TextStyle(
              color: positive ? OriginColors.success : OriginColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveFlows extends StatefulWidget {
  const _LiveFlows({super.key, required this.wallet});
  final WalletRepository wallet;
  @override
  State<_LiveFlows> createState() => _LiveFlowsState();
}

class _LiveFlowsState extends State<_LiveFlows> {
  int page = 1;
  late var future = widget.wallet.flows(page);
  void load(int next) => setState(() {
    page = next;
    future = widget.wallet.flows(page);
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<PageResult<WalletEntry>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Padding(
            padding: pagePadding,
            child: TwitchEmptyState(
              icon: Icons.receipt_long_outlined,
              title: '账户记录加载失败',
              subtitle: '${snapshot.error}',
              accent: OriginColors.danger,
              actionLabel: '重试',
              onAction: () => load(page),
            ),
          ),
        );
      }
      final result = snapshot.requireData;
      return ListView(
        padding: pagePadding,
        children: [
          if (result.total > 0)
            TwitchSectionHeader(
              title: '资金流水',
              accent: OriginColors.accent,
              badgeText: '${result.total} 笔',
              padding: const EdgeInsets.only(top: 4, bottom: 10),
            ),
          if (result.list.isEmpty)
            const TwitchEmptyState(
              icon: Icons.receipt_long_outlined,
              title: '暂无账户流水',
              subtitle: '充值、订单消费与退款记录会实时记录在这里。',
            )
          else
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < result.list.length; i++)
                    _FlowRow(
                      title: result.list[i].title,
                      subtitle: result.list[i].detail,
                      time: result.list[i].time,
                      amountText:
                          '${result.list[i].change == null
                              ? '—'
                              : result.list[i].change! > 0
                              ? '+${result.list[i].change}'
                              : result.list[i].change} ${result.list[i].currency}',
                      positive: (result.list[i].change ?? 0) > 0,
                      showDivider: i < result.list.length - 1,
                    ),
                ],
              ),
            ),
          if (page > 1 || page * 20 < result.total) ...[
            const SizedBox(height: 12),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: page > 1 ? () => load(page - 1) : null,
                    child: const Text('上一页'),
                  ),
                  Text(
                    '第 $page 页',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  TextButton(
                    onPressed: page * 20 < result.total
                        ? () => load(page + 1)
                        : null,
                    child: const Text('下一页'),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}
