import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_read_result.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';

class MemberCardsScreen extends StatelessWidget {
  const MemberCardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return DetailScaffold(
      title: '我的会员卡',
      scene: BackdropScene.profile,
      body: SignedInGate(
        title: '我的会员卡',
        subtitle: '查看本人已购会员卡',
        safeTop: false,
        transparentBackdrop: true,
        child: _CardsList(
          key: ObjectKey(state.currentUser),
          wallet: state.wallet,
          currency: state.playerCurrencyName,
        ),
      ),
    );
  }
}

class _CardsList extends StatefulWidget {
  const _CardsList({super.key, required this.wallet, required this.currency});
  final WalletRepository? wallet;
  final String currency;
  @override
  State<_CardsList> createState() => _CardsListState();
}

class _CardsListState extends State<_CardsList> {
  int _page = 1;
  late var _result = _read();
  Future<PageResult<MemberCard>> _read() =>
      widget.wallet?.memberCardPage(_page) ??
      Future.value(const PageResult<MemberCard>(list: [], total: 0));
  void _load(int page) => setState(() {
    _page = page;
    _result = _read();
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: pagePadding,
    children: [
      ProfileReadResult(
        future: _result,
        onRetry: () => _load(_page),
        builder: (result) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (result.total > 0)
              TwitchSectionHeader(
                title: '已购会员卡',
                accent: OriginColors.accent,
                badgeText: '${result.total} 张',
                padding: const EdgeInsets.only(top: 4, bottom: 10),
              ),
            if (result.list.isEmpty)
              const TwitchEmptyState(
                icon: Icons.credit_card_outlined,
                title: '暂无已购会员卡',
                subtitle: '购买俱乐部会员卡后，可在此查看余额、状态与有效期。',
              ),
            for (final card in result.list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: card.statusLabel == '使用中' ||
                              card.statusLabel == '正常' ||
                              card.statusLabel == '可用'
                          ? const [OriginColors.limeWash, OriginColors.surface]
                          : const [
                              OriginColors.surface,
                              OriginColors.raised,
                            ],
                    ),
                    border: Border.all(
                      color: card.statusLabel == '已过期'
                          ? TwitchDiscoveryColors.pillBorder
                          : card.statusLabel == '冻结中'
                          ? OriginColors.warningBorder
                          : OriginColors.limeSoftBorder,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: OriginColors.cardShadow,
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: MemberCardSummary(
                    card: card,
                    currency: widget.currency,
                  ),
                ),
              ),
            if (_page > 1 ||
                _page * WalletRepository.cardPageSize < result.total)
              TwitchCard(
                backgroundColor: TwitchDiscoveryColors.cardGlass,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _page > 1 ? () => _load(_page - 1) : null,
                      child: const Text('上一页'),
                    ),
                    Text(
                      '第 $_page 页',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    TextButton(
                      onPressed:
                          _page * WalletRepository.cardPageSize < result.total
                          ? () => _load(_page + 1)
                          : null,
                      child: const Text('下一页'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class MemberCardSummary extends StatelessWidget {
  const MemberCardSummary({
    super.key,
    required this.card,
    required this.currency,
  });
  final MemberCard card;
  final String currency;

  Color get _statusColor => switch (card.statusLabel) {
    '冻结中' => OriginColors.warning,
    '已过期' || '已失效' => OriginColors.muted,
    _ => TwitchDiscoveryColors.supportMint,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              card.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OriginColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: _statusColor.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _statusColor.withValues(alpha: .42)),
            ),
            child: Text(
              card.statusLabel,
              style: TextStyle(
                color: _statusColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        '可用 ${card.available ?? '—'} $currency',
        style: const TextStyle(
          color: OriginColors.accent,
          fontSize: 15,
          fontWeight: FontWeight.w900,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      if (card.expiresAt.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          '有效期至 ${card.expiresAt.split(RegExp('[ T]')).first}',
          style: const TextStyle(
            color: OriginColors.muted,
            fontSize: 11.5,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ],
  );
}
