import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/companion_gifts.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

Future<void> showCompanionGifts(
  BuildContext context,
  Companion companion,
) async {
  final state = ClubScope.of(context);
  final owner = state.currentUser;
  if (owner == null || state.isOwnCompanion(companion)) return;
  if (!state.realNameVerified) {
    showOriginMessage(context, '请先完成实名认证');
    return;
  }
  final sent = await showTwitchModalSheet<bool>(
    context,
    builder: (_) =>
        _GiftSheet(companion: companion, owner: owner, state: state),
  );
  if (sent == true && context.mounted && state.currentUser == owner) {
    showOriginMessage(context, '礼物已送给${companion.name}');
  }
}

class _GiftSheet extends StatefulWidget {
  const _GiftSheet({
    required this.companion,
    required this.owner,
    required this.state,
  });
  final Companion companion;
  final CurrentAccount owner;
  final ClubState state;
  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  final count = TextEditingController(text: '1');
  List<CompanionGift> gifts = [];
  CompanionGift? selected;
  bool loading = true, sending = false, confirmed = false;
  String? error;
  GiftIntent? get pending =>
      widget.state.gifts!.pending(widget.owner.id, widget.companion.userId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final request = pending;
      if (request != null) {
        selected = request.gift;
        gifts = [request.gift];
        count.text = request.quantity.toString();
        confirmed = true;
      } else {
        gifts = await widget.state.gifts!.catalogue();
        selected = gifts.firstOrNull;
      }
    } catch (failure) {
      error = failure is ApiError ? failure.message : '礼物加载失败，请重试';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _setQty(int value) {
    final next = value.clamp(1, 999999);
    setState(() {
      count.text = '$next';
      confirmed = false;
    });
  }

  Future<void> _send() async {
    if (sending ||
        !confirmed ||
        selected == null ||
        widget.owner != widget.state.currentUser) {
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await widget.state.sendCompanionGift(
        widget.companion,
        selected!,
        int.parse(count.text),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) {
        setState(
          () => error = failure is ApiError ? failure.message : '赠礼结果待确认',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (state.currentUser != widget.owner) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: TwitchEmptyState(
            icon: Icons.switch_account_rounded,
            title: '账号已切换，请重新进入',
          ),
        ),
      );
    }
    final qty = int.tryParse(count.text) ?? 0;
    final totalCost = (selected?.price ?? 0) * qty;
    final locked = sending || pending != null;
    final currency = state.playerCurrencyName;
    final balance = state.playerAvailableBalance ?? state.balance;
    final insufficient = qty > 0 && totalCost > balance;

    return PopScope(
      canPop: !sending,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            18,
            0,
            18,
            18 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: TwitchDiscoveryColors.violet.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TwitchDiscoveryColors.violet.withValues(
                          alpha: .5,
                        ),
                      ),
                    ),
                    child: const Icon(
                      Icons.card_giftcard_rounded,
                      color: TwitchDiscoveryColors.violetText,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '赠送给 ${widget.companion.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '可用余额 $balance $currency',
                          style: TextStyle(
                            color: insufficient
                                ? OriginColors.warning
                                : OriginColors.secondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: sending ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (gifts.isEmpty)
                TwitchEmptyState(
                  icon: Icons.card_giftcard_rounded,
                  title: error ?? '俱乐部暂无可赠送的礼物',
                  actionLabel: '重新加载',
                  onAction: _load,
                )
              else ...[
                if (pending != null) ...[
                  const TwitchNoticeBanner(
                    message: '上次赠礼结果尚未确认，已锁定原礼物与数量以避免重复扣款。',
                    tone: OriginColors.warning,
                    icon: Icons.hourglass_top_rounded,
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in gifts)
                      _GiftOptionTile(
                        gift: g,
                        currency: currency,
                        selected: selected == g,
                        enabled: !locked,
                        onTap: () => setState(() {
                          selected = g;
                          confirmed = false;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TwitchCard(
                  backgroundColor: TwitchDiscoveryColors.pillBg,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '赠送数量',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: '减少数量',
                            onPressed: locked || qty <= 1
                                ? null
                                : () => _setQty(qty - 1),
                            icon: const Icon(Icons.remove_rounded, size: 18),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(36, 36),
                              backgroundColor: TwitchDiscoveryColors.cardBg,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(
                                  color: TwitchDiscoveryColors.pillBorder,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: TextField(
                              controller: count,
                              enabled: !locked,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                              onChanged: (_) =>
                                  setState(() => confirmed = false),
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 9,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '增加数量',
                            onPressed: locked ? null : () => _setQty(qty + 1),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(36, 36),
                              backgroundColor: TwitchDiscoveryColors.cardBg,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(
                                  color: TwitchDiscoveryColors.pillBorder,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!locked) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final preset in const [1, 5, 10, 52])
                              TwitchCategoryPill(
                                label: '× $preset',
                                selected: qty == preset,
                                selectedColor: TwitchDiscoveryColors.violet,
                                onTap: () => _setQty(preset),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.cardGlass,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: insufficient
                          ? OriginColors.warning.withValues(alpha: .6)
                          : OriginColors.signal.withValues(alpha: .42),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '预计消耗',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '$totalCost $currency',
                        style: TextStyle(
                          color: insufficient
                              ? OriginColors.warning
                              : OriginColors.signal,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: confirmed,
                  onChanged: locked || qty < 1
                      ? null
                      : (v) => setState(() => confirmed = v ?? false),
                  title: Text(
                    '确认消费 $totalCost $currency 赠送礼物',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (error != null) ...[
                  TwitchNoticeBanner(
                    message: error!,
                    tone: OriginColors.danger,
                    icon: Icons.error_outline_rounded,
                  ),
                  const SizedBox(height: 10),
                ],
                PrimaryButton(
                  label: sending
                      ? '正在赠送…'
                      : pending != null
                      ? '按原赠礼重试'
                      : '确认赠送',
                  icon: Icons.card_giftcard_rounded,
                  onPressed: !confirmed || sending || qty < 1 ? null : _send,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GiftOptionTile extends StatelessWidget {
  const _GiftOptionTile({
    required this.gift,
    required this.currency,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final CompanionGift gift;
  final String currency;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? TwitchDiscoveryColors.violet.withValues(alpha: .18)
                : TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? TwitchDiscoveryColors.violet
                  : TwitchDiscoveryColors.pillBorder,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                gift.name,
                style: TextStyle(
                  color: selected ? Colors.white : OriginColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${gift.price} $currency',
                style: TextStyle(
                  color: selected ? OriginColors.signal : OriginColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
