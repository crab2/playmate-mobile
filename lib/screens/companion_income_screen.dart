import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_data.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../widgets/companion_ui.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class CompanionIncomeScreen extends StatelessWidget {
  const CompanionIncomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return AppBackdrop(
      scene: BackdropScene.profile,
      child: SingleChildScrollView(
        key: const PageStorageKey('companion-income-scroll'),
        padding: companionPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CompanionPageHeader(
              title: '收入',
              subtitle: '查看结算、提现与服务单价',
            ),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [OriginColors.surface, CompanionColors.soft],
                ),
                border: Border.all(color: CompanionColors.softBorder),
                boxShadow: [
                  const BoxShadow(
                    color: OriginColors.cardShadow,
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                  BoxShadow(
                    color: CompanionColors.accent.withValues(alpha: .08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '可提现余额',
                    style: TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${state.companionBalance}',
                        style: const TextStyle(
                          color: CompanionColors.accentDeep,
                          fontSize: 38,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 8, bottom: 3),
                        child: Text(
                          '猫粮',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          key: const Key('income-withdraw'),
                          onPressed: () => _withdraw(context, state),
                          child: const Text('提现'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('income-convert'),
                          onPressed: () => _convert(context, state),
                          child: const Text('转钻石'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _changeRate(context, state),
                          icon: const Icon(Icons.tune_rounded, size: 17),
                          label: Text(
                            '调价 ${state.companionHourlyRate}/时',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('bind-withdrawal-account'),
                          onPressed: state.withdrawalAccountBound
                              ? () => showOriginMessage(context, '收款账户已绑定')
                              : () {
                                  state.bindWithdrawalAccount();
                                  showOriginMessage(context, '收款账户绑定成功');
                                },
                          icon: Icon(
                            state.withdrawalAccountBound
                                ? Icons.verified_rounded
                                : Icons.account_balance_rounded,
                            size: 17,
                          ),
                          label: Text(
                            state.withdrawalAccountBound ? '账户已绑定' : '绑定收款账户',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const TwitchNoticeBanner(
              title: '汇率锁定',
              message: '1 元 = 10 猫粮。确权后可提现，也可按 1:1 转为玩家钻石。',
              tone: CompanionColors.accent,
              icon: Icons.lock_outline_rounded,
            ),
            CompanionSectionTitle(
              title: '账本明细',
              count: CompanionWorkspaceData.incomeEntries.length,
            ),
            ...CompanionWorkspaceData.incomeEntries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _IncomeCard(entry: entry),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _withdraw(BuildContext context, ClubState state) async {
    if (!state.withdrawalAccountBound) {
      showOriginMessage(context, '请先绑定收款账户');
      return;
    }
    final amount = await _askAmount(
      context,
      title: '提现猫粮',
      hint: '最多可提现 ${state.companionBalance}',
    );
    if (amount == null || !context.mounted) return;
    final success = state.withdrawCompanionIncome(amount);
    showOriginMessage(context, success ? '提现申请已提交' : '金额无效或余额不足');
  }

  Future<void> _convert(BuildContext context, ClubState state) async {
    final amount = await _askAmount(
      context,
      title: '转为玩家钻石',
      hint: '当前可转 ${state.companionBalance} 猫粮',
    );
    if (amount == null || !context.mounted) return;
    final success = state.convertCompanionIncomeToDiamonds(amount);
    showOriginMessage(context, success ? '已转入玩家钻石账户' : '金额无效或余额不足');
  }

  Future<void> _changeRate(BuildContext context, ClubState state) async {
    final amount = await _askAmount(
      context,
      title: '调整服务单价',
      hint: '当前 ${state.companionHourlyRate} 猫粮/小时',
    );
    if (amount == null || !context.mounted) return;
    state.updateCompanionHourlyRate(amount);
    showOriginMessage(context, '服务单价已更新');
  }

  Future<int?> _askAmount(
    BuildContext context, {
    required String title,
    required String hint,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: '数量', hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text.trim())),
            child: const Text('确认'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }
}

class _IncomeCard extends StatelessWidget {
  const _IncomeCard({required this.entry});

  final CompanionIncomeEntry entry;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (entry.status) {
      CompanionIncomeStatus.pending => ('待确权', OriginColors.warning),
      CompanionIncomeStatus.confirmed => ('已确权', OriginColors.success),
      CompanionIncomeStatus.processing => ('处理中', OriginColors.secondary),
    };
    return TwitchCard(
      backgroundColor: TwitchDiscoveryColors.cardGlass,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .10),
                    border: Border.all(color: color.withValues(alpha: .35)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  entry.reference,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 11.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${entry.amount >= 0 ? '+' : ''}${entry.amount}',
            style: TextStyle(
              color: entry.amount >= 0
                  ? OriginColors.success
                  : OriginColors.danger,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
