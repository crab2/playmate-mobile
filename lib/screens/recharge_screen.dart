import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'apple_recharge_screen.dart';
import 'auth_gate.dart';
import 'live_recharge_screen.dart';

class RechargeScreen extends StatelessWidget {
  const RechargeScreen({super.key, this.openCashier = _launchCashier});

  final Future<bool> Function(Uri) openCashier;

  static Future<bool> _launchCashier(Uri url) => launchUrl(
    url,
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (!state.isLive) return const _DemoRechargeScreen();
    final account = state.currentUser;
    final appleRecharge = state.appleRecharge;
    return DetailScaffold(
      title: '${state.playerCurrencyName}充值',
      scene: BackdropScene.profile,
      body: SignedInGate(
        title: '账户充值',
        subtitle: '使用本人消费账户充值',
        safeTop: false,
        transparentBackdrop: true,
        child: account == null
            ? const SizedBox.shrink()
            : appleRecharge != null
            ? AppleRechargePanel(
                key: ObjectKey(account),
                club: state,
                recharge: appleRecharge,
              )
            : LiveRechargePanel(
                key: ObjectKey(account),
                club: state,
                account: account,
                openCashier: openCashier,
              ),
      ),
    );
  }
}

class _DemoRechargeScreen extends StatefulWidget {
  const _DemoRechargeScreen();

  @override
  State<_DemoRechargeScreen> createState() => _DemoRechargeScreenState();
}

class _DemoRechargeScreenState extends State<_DemoRechargeScreen> {
  int amount = 100;
  bool submitting = false;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return DetailScaffold(
      title: '${state.playerCurrencyName}充值',
      scene: BackdropScene.profile,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 124),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [OriginColors.surface, Color(0xFFF6FDE4)],
              ),
              border: Border.all(color: OriginColors.limeSoftBorder),
              boxShadow: const [
                BoxShadow(
                  color: OriginColors.cardShadow,
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: OriginColors.limeSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: OriginColors.limeSoftBorder),
                  ),
                  child: const Icon(
                    Icons.diamond_rounded,
                    color: OriginColors.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '当前余额',
                        style: TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${state.playerAvailableBalance ?? '—'} ${state.playerCurrencyName}',
                        style: const TextStyle(
                          color: OriginColors.text,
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
          const TwitchSectionHeader(
            title: '选择充值金额',
            accent: OriginColors.accent,
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 11,
            crossAxisSpacing: 11,
            childAspectRatio: 1.78,
            children: [60, 100, 200, 500].map((value) {
              final selected = amount == value;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => setState(() => amount = value),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: selected
                          ? OriginColors.limeSoft
                          : OriginColors.surface,
                      border: Border.all(
                        color: selected
                            ? OriginColors.accent
                            : TwitchDiscoveryColors.pillBorder,
                        width: selected ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: OriginColors.cardShadow,
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$value 元',
                          style: TextStyle(
                            color: selected
                                ? OriginColors.accentDeep
                                : OriginColors.text,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '获得 ${value * 10} 钻石',
                          style: TextStyle(
                            color: selected
                                ? OriginColors.accent
                                : OriginColors.secondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const TwitchSectionHeader(
            title: '充值说明',
            accent: TwitchDiscoveryColors.supportMint,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: const Column(
              children: [
                _RuleRow(
                  icon: Icons.diamond_outlined,
                  text: '1 元可获得 10 钻石',
                  showDivider: true,
                ),
                _RuleRow(
                  icon: Icons.shield_outlined,
                  text: '钻石仅用于俱乐部内服务，不可提现或转赠',
                  showDivider: true,
                ),
                _RuleRow(icon: Icons.undo_rounded, text: '未使用购买可按规则申请撤销'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '本地演示充值',
            textAlign: TextAlign.center,
            style: TextStyle(color: OriginColors.muted, fontSize: 11.5),
          ),
        ],
      ),
      bottom: TwitchBottomActionBar(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: PrimaryButton(
          label: submitting ? '正在确认…' : '确认充值 ¥$amount',
          icon: Icons.account_balance_wallet_rounded,
          onPressed: submitting ? null : _recharge,
        ),
      ),
    );
  }

  Future<void> _recharge() async {
    final state = ClubScope.of(context);
    setState(() => submitting = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    state.recharge(amount * 10);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            RechargeResultScreen(amount: amount, diamonds: amount * 10),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.icon,
    required this.text,
    this.showDivider = false,
  });

  final IconData icon;
  final String text;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: OriginColors.divider)),
            )
          : null,
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: OriginColors.limeSoft,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, color: OriginColors.accent, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RechargeResultScreen extends StatelessWidget {
  const RechargeResultScreen({
    super.key,
    required this.amount,
    required this.diamonds,
  });

  final int amount;
  final int diamonds;

  @override
  Widget build(BuildContext context) {
    final balance = ClubScope.of(context).balance;
    return DetailScaffold(
      title: '充值结果',
      scene: BackdropScene.profile,
      body: Center(
        child: SingleChildScrollView(
          padding: pagePadding,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [OriginColors.surface, OriginColors.successSoft],
              ),
              border: Border.all(color: OriginColors.successBorder),
              boxShadow: const [
                BoxShadow(
                  color: OriginColors.cardShadow,
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: OriginColors.successSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: OriginColors.successBorder),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: OriginColors.success,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '充值成功',
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$diamonds 钻石已到账',
                  style: const TextStyle(
                    color: OriginColors.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.pillBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: Column(
                    children: [
                      TwitchInfoRow(
                        label: '支付金额',
                        value: '¥$amount.00',
                        showDivider: true,
                      ),
                      TwitchInfoRow(
                        label: '到账钻石',
                        value: '$diamonds',
                        valueColor: OriginColors.accent,
                        showDivider: true,
                      ),
                      TwitchInfoRow(label: '当前余额', value: '$balance 钻石'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: '完成',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
