import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class PurchaseRevokeScreen extends StatelessWidget {
  const PurchaseRevokeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '撤销未使用购买',
      scene: BackdropScene.profile,
      body: ListView(
        padding: pagePadding,
        children: [
          const TwitchNoticeBanner(
            title: '适用条件说明',
            message: '只有对应钻石尚未使用且未冻结时，才可提交购买撤销。申请后将进入人工审核。',
            tone: TwitchDiscoveryColors.supportMint,
            icon: Icons.verified_user_outlined,
          ),
          const TwitchSectionHeader(
            title: '可申请购买',
            accent: OriginColors.signal,
          ),
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            borderColor: OriginColors.signal.withValues(alpha: .48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'RC20260726100083',
                        style: TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    StatusPill(label: '可申请', tone: OrderTone.success),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  '充值 ¥100',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '获得 1000 钻石 · 2026-07-26 10:00',
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _confirm(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: OriginColors.signal,
                      side: BorderSide(
                        color: OriginColors.signal.withValues(alpha: .6),
                      ),
                    ),
                    child: const Text('申请撤销'),
                  ),
                ),
              ],
            ),
          ),
          const TwitchSectionHeader(
            title: '申请记录',
            accent: TwitchDiscoveryColors.companionViolet,
          ),
          const _CaseCard(
            number: 'RC20260727100010',
            status: '审核中',
            tone: OrderTone.warning,
            note: '审核期间请勿继续使用对应钻石。',
          ),
          const SizedBox(height: 10),
          const _CaseCard(
            number: 'RC20260724100051',
            status: '未通过',
            tone: OrderTone.danger,
            note: '对应钻石已发生消费，不符合撤销条件。',
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认申请撤销'),
        content: const Text('提交后，相关 1000 钻石在审核期间不可使用。审核通过后将扣回钻石并原路处理购买款。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('暂不申请'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认提交'),
          ),
        ],
      ),
    );
    if (result == true && context.mounted) {
      showOriginMessage(context, '撤销申请已提交');
    }
  }
}

class _CaseCard extends StatelessWidget {
  const _CaseCard({
    required this.number,
    required this.status,
    required this.tone,
    required this.note,
  });

  final String number;
  final String status;
  final OrderTone tone;
  final String note;

  @override
  Widget build(BuildContext context) {
    return TwitchCard(
      backgroundColor: TwitchDiscoveryColors.cardGlass,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  number,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              StatusPill(label: status, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '¥100 · 1000 钻石',
            style: TextStyle(
              color: OriginColors.signal,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            note,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
