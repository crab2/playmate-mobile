import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_error.dart';
import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../features/auth/auth_models.dart';
import '../../features/chat/chat_gift_policy.dart';
import '../../features/orders/room_models.dart';
import '../../features/wallet/companion_gifts.dart';
import '../../screens/recharge_screen.dart';
import '../gift_sku_grid.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';
import 'gift_success_overlay.dart';

class RoomGiftSendOutcome {
  const RoomGiftSendOutcome({
    required this.receipt,
    this.message,
    this.unavailable = false,
  });

  final GiftSuccessReceipt? receipt;
  final RoomChatMessage? message;
  final bool unavailable;
}

/// 打开房间赠礼弹层（调用前须已通过 `/client/gift/room-recipients` 获取有效收礼人，与 PC 一致）。
Future<RoomGiftSendOutcome?> showRoomGiftSheet(
  BuildContext context, {
  required ClubState state,
  required CurrentAccount owner,
  required String chatRoomId,
  required String roomName,
  required List<RoomGiftRecipient> initialRecipients,
}) {
  return showTwitchModalSheet<RoomGiftSendOutcome>(
    context,
    builder: (_) => _RoomGiftSheet(
      state: state,
      owner: owner,
      chatRoomId: chatRoomId,
      roomName: roomName,
      initialRecipients: initialRecipients,
    ),
  );
}

class _RoomGiftSheet extends StatefulWidget {
  const _RoomGiftSheet({
    required this.state,
    required this.owner,
    required this.chatRoomId,
    required this.roomName,
    required this.initialRecipients,
  });

  final ClubState state;
  final CurrentAccount owner;
  final String chatRoomId;
  final String roomName;
  final List<RoomGiftRecipient> initialRecipients;

  @override
  State<_RoomGiftSheet> createState() => _RoomGiftSheetState();
}

class _RoomGiftSheetState extends State<_RoomGiftSheet> {
  final TextEditingController _qtyController = TextEditingController(text: '1');
  late List<RoomGiftRecipient> _recipients;
  late List<String> _selectedUserIds;
  List<CompanionGift> _skus = const [];
  String _selectedSkuId = '';
  bool _loadingSkus = true;
  bool _checkingRecovery = true;
  bool _submitting = false;
  bool _retryPending = false;
  bool _serverInsufficient = false;
  String _loadError = '';
  String _recoveryError = '';
  String _formError = '';
  PendingRoomGiftCommand? _pendingCommand;

  int get _sessionGeneration => widget.state.sessionGeneration ?? 0;

  bool get _sameOwner =>
      mounted && identical(widget.state.currentUser, widget.owner);

  CompanionGift? get _selectedSku {
    if (_skus.isEmpty) return null;
    for (final sku in _skus) {
      if (sku.id == _selectedSkuId) return sku;
    }
    return _skus.first;
  }

  RoomGiftRecipient? get _singleRecipient =>
      _recipients.length == 1 ? _recipients.first : null;

  @override
  void initState() {
    super.initState();
    _recipients = List.of(widget.initialRecipients);
    _selectedUserIds = _recipients.length == 1
        ? [_recipients.first.userId]
        : _recipients.map((item) => item.userId).toList();
    unawaited(widget.state.refreshWalletBalanceQuietly());
    _bootstrap();
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await Future.wait([_checkRecovery(), _loadSkus()]);
  }

  Future<void> _checkRecovery() async {
    final gifts = widget.state.gifts;
    if (gifts == null) {
      if (mounted) setState(() => _checkingRecovery = false);
      return;
    }
    setState(() {
      _checkingRecovery = true;
      _recoveryError = '';
    });
    try {
      final saved = gifts.pendingRoomGift(
        widget.owner.id,
        _sessionGeneration,
        widget.chatRoomId,
      );
      if (saved == null) {
        if (mounted) {
          setState(() {
            _pendingCommand = null;
            _retryPending = false;
            _checkingRecovery = false;
          });
        }
        return;
      }
      _pendingCommand = saved;
      _retryPending = true;
      _selectedSkuId = saved.skuId;
      _qtyController.text = '${saved.quantity}';
      _selectedUserIds = List.of(saved.receiverUserIds);
      final committed = await gifts.isRoomGiftCommitted(
        saved.chatRoomId,
        saved.idempotencyKey,
      );
      if (!_sameOwner) return;
      if (committed) {
        gifts.clearPendingRoomGift(
          widget.owner.id,
          _sessionGeneration,
          widget.chatRoomId,
        );
        unawaited(widget.state.refreshWalletBalanceQuietly());
        if (mounted) {
          Navigator.pop(
            context,
            RoomGiftSendOutcome(
              receipt: GiftSuccessReceipt(
                giftName: '已确认的礼物',
                quantity: saved.quantity,
                recipientCount: saved.receiverUserIds.length,
                receiverName: _singleRecipient?.name ?? '原收礼成员',
              ),
            ),
          );
        }
        return;
      }
      setState(() {
        _formError = '上次赠礼仍待确认，可按原礼物、人数和金额重试';
        _checkingRecovery = false;
      });
    } catch (_) {
      if (_sameOwner) {
        setState(() {
          _recoveryError = '暂时无法核对上次赠礼，请重试';
          _checkingRecovery = false;
        });
      }
    }
  }

  Future<void> _loadSkus() async {
    final gifts = widget.state.gifts;
    if (gifts == null) {
      if (mounted) {
        setState(() {
          _loadingSkus = false;
          _loadError = '赠礼需连接俱乐部服务';
        });
      }
      return;
    }
    setState(() {
      _loadingSkus = true;
      _loadError = '';
    });
    try {
      final list = await gifts.catalogue();
      if (!_sameOwner) return;
      setState(() {
        _skus = list;
        if (_pendingCommand == null && list.isNotEmpty) {
          _selectedSkuId = list.first.id;
          _qtyController.text = '1';
        }
        _loadingSkus = false;
      });
    } catch (failure) {
      if (_sameOwner) {
        setState(() {
          _loadError = failure is ApiError ? failure.message : '礼物加载失败，请重试';
          _loadingSkus = false;
        });
      }
    }
  }

  Future<void> _refreshRecipientsAfterFailure() async {
    final gifts = widget.state.gifts;
    if (gifts == null) return;
    try {
      final latest = await gifts.roomRecipients(widget.chatRoomId);
      if (!mounted || !_sameOwner) return;
      if (latest.isEmpty) {
        Navigator.pop(
          context,
          const RoomGiftSendOutcome(receipt: null, unavailable: true),
        );
        return;
      }
      final validIds = latest.map((item) => item.userId).toSet();
      final nextSelected = _selectedUserIds
          .where((id) => validIds.contains(id))
          .toList();
      setState(() {
        _recipients = latest;
        _selectedUserIds = nextSelected;
        if (_singleRecipient != null && nextSelected.isEmpty) {
          _formError = '收礼人员已变化，请重新打开赠礼窗口';
        }
      });
    } catch (_) {
      // 刷新失败保留原错误文案。
    }
  }

  void _updateQty(String value) {
    setState(() {
      if (_qtyController.text != value) {
        _qtyController.text = value;
      }
      _serverInsufficient = false;
      _formError = '';
    });
  }

  void _incrementQty() {
    final sku = _selectedSku;
    if (sku == null || _editingLocked) return;
    final parsed = parseGiftQuantity(_qtyController.text, sku.price);
    final nextVal = parsed.valid ? parsed.quantity + 1 : 1;
    final nextCheck = parseGiftQuantity('$nextVal', sku.price);
    if (!nextCheck.valid) {
      setState(() => _formError = '数量已达支持上限');
      return;
    }
    _updateQty('$nextVal');
  }

  bool get _editingLocked => _submitting || _retryPending || _checkingRecovery;

  Future<void> _openRecharge() async {
    await pushScreen(context, const RechargeScreen());
    if (_sameOwner) {
      await widget.state.refreshWalletBalanceQuietly();
      if (mounted) setState(() => _serverInsufficient = false);
    }
  }

  Future<void> _submit() async {
    if (_checkingRecovery || _submitting || !_sameOwner) return;
    if (_recoveryError.isNotEmpty) {
      await _bootstrap();
      return;
    }
    final gifts = widget.state.gifts;
    if (gifts == null) return;

    final sku = _selectedSku;
    final parsed = parseGiftQuantity(_qtyController.text, sku?.price ?? 0);
    final recipientCount = _selectedUserIds.length;
    final totalFace = computeRoomGiftTotal(parsed.total, recipientCount);
    final balance = widget.state.playerAvailableBalance ?? widget.state.balance;
    final insufficient =
        _serverInsufficient || (totalFace != null && totalFace > balance);

    if (!_retryPending) {
      if (sku == null || !parsed.valid || recipientCount == 0 || totalFace == null) {
        return;
      }
      if (insufficient) {
        if (widget.state.rechargeEnabled) await _openRecharge();
        return;
      }
    }

    setState(() {
      _submitting = true;
      _formError = '';
    });

    final command =
        _pendingCommand ??
        PendingRoomGiftCommand(
          chatRoomId: widget.chatRoomId,
          receiverUserIds: List.of(_selectedUserIds),
          skuId: sku!.id,
          quantity: parsed.quantity,
          idempotencyKey:
              'gift-${DateTime.now().millisecondsSinceEpoch}-${const Uuid().v4().substring(0, 8)}',
          expectedTotalFace: totalFace!,
          ackConfirmed: true,
        );

    try {
      gifts.savePendingRoomGift(widget.owner.id, _sessionGeneration, command);
    } on ApiError catch (error) {
      if (mounted) {
        setState(() {
          _recoveryError = error.message;
          _submitting = false;
        });
      }
      return;
    }
    _pendingCommand = command;

    var writeAttempted = false;
    try {
      if (_retryPending &&
          await gifts.isRoomGiftCommitted(
            command.chatRoomId,
            command.idempotencyKey,
          )) {
        gifts.clearPendingRoomGift(
          widget.owner.id,
          _sessionGeneration,
          widget.chatRoomId,
        );
        unawaited(widget.state.refreshWalletBalanceQuietly());
        if (mounted && _sameOwner) {
          Navigator.pop(
            context,
            RoomGiftSendOutcome(
              receipt: GiftSuccessReceipt(
                giftName: sku?.name ?? '已确认的礼物',
                giftIcon: sku?.icon ?? '',
                quantity: command.quantity,
                recipientCount: command.receiverUserIds.length,
                receiverName: _singleRecipient?.name ?? '原收礼成员',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted || !_sameOwner) return;
      writeAttempted = true;
      final message = await gifts.sendRoomGift(command);
      gifts.clearPendingRoomGift(
        widget.owner.id,
        _sessionGeneration,
        widget.chatRoomId,
      );
      _pendingCommand = null;
      _retryPending = false;
      unawaited(widget.state.refreshWalletBalanceQuietly());
      if (!mounted || !_sameOwner) return;
      final parsedReceipt = parseRoomGiftReceipt(message.content);
      final receiverLabel = parsedReceipt != null
          ? '${parsedReceipt.recipients.take(2).map((item) => item.name).join('、')}${parsedReceipt.recipients.length > 2 ? '等 ${parsedReceipt.recipients.length} 人' : ''}'
          : (_singleRecipient?.name ?? widget.roomName);
      Navigator.pop(
        context,
        RoomGiftSendOutcome(
          message: message,
          receipt: GiftSuccessReceipt(
            giftName: parsedReceipt?.giftName ?? sku?.name ?? '已赠送的礼物',
            giftIcon: parsedReceipt?.giftIcon ?? sku?.icon ?? '',
            quantity: parsedReceipt?.quantity ?? command.quantity,
            recipientCount:
                parsedReceipt?.recipients.length ?? command.receiverUserIds.length,
            receiverName: receiverLabel,
          ),
        ),
      );
    } catch (failure) {
      if (!mounted || !_sameOwner) return;
      final isApiError = failure is ApiError;
      final uncertain =
          !writeAttempted ||
          !isApiError ||
          failure.kind == ApiErrorKind.network ||
          failure.kind == ApiErrorKind.timeout ||
          failure.kind == ApiErrorKind.protocol;
      if (!uncertain) {
        gifts.clearPendingRoomGift(
          widget.owner.id,
          _sessionGeneration,
          widget.chatRoomId,
        );
        _pendingCommand = null;
      }
      if (isApiError && isGiftBalanceInsufficientCode(failure.code)) {
        setState(() {
          _retryPending = false;
          _serverInsufficient = true;
          _submitting = false;
        });
        unawaited(widget.state.refreshWalletBalanceQuietly());
      } else {
        setState(() {
          _retryPending = uncertain;
          _formError = uncertain
              ? '结果待确认，请重试确认；不会重复扣款'
              : failure.message;
          _submitting = false;
        });
        if (!uncertain) {
          unawaited(_refreshRecipientsAfterFailure());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (!identical(state.currentUser, widget.owner)) {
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

    final sku = _selectedSku;
    final unitFace = sku?.price ?? 0;
    final parsed = parseGiftQuantity(_qtyController.text, unitFace);
    final recipientCount = _selectedUserIds.length;
    final totalFace = computeRoomGiftTotal(parsed.total, recipientCount);
    final currency = state.playerCurrencyName;
    final balance = state.playerAvailableBalance ?? state.balance;
    final shortfall =
        totalFace != null && totalFace > balance ? totalFace - balance : 0;
    final insufficient = _serverInsufficient || shortfall > 0;
    final maxAffordable = unitFace > 0 && recipientCount > 0
        ? (balance ~/ (unitFace * recipientCount)).clamp(0, maxGiftQuantity)
        : 0;
    final insufficientMessage =
        shortfall > 0 && unitFace > 0 && recipientCount > 0
        ? '余额不足，还差 ${formatGroupedInt(shortfall)} $currency。当前余额${recipientCount > 1 ? '每人' : ''}最多可送 ${formatGroupedInt(maxAffordable)} 个。'
        : '余额不足';
    final canRecharge = state.rechargeEnabled;
    final statusMessage = _recoveryError.isNotEmpty
        ? _recoveryError
        : _formError.isNotEmpty
        ? _formError
        : (_singleRecipient != null && recipientCount == 0)
        ? '收礼人员已变化，请重新打开赠礼窗口'
        : (!parsed.valid && sku != null)
        ? '请输入有效的正整数数量，合计金额不能超出支持范围'
        : insufficient
        ? insufficientMessage
        : (totalFace == null && recipientCount > 0)
        ? '合计金额超出支持范围，请减少数量或人数'
        : '';

    final canSubmit =
        _retryPending ||
        (sku != null &&
            parsed.valid &&
            recipientCount > 0 &&
            totalFace != null &&
            !_submitting &&
            !_loadingSkus &&
            _loadError.isEmpty);
    final buttonDisabled =
        _submitting ||
        _checkingRecovery ||
        (_recoveryError.isEmpty &&
            (!canSubmit ||
                (!_retryPending &&
                    (_skus.isEmpty || (insufficient && !canRecharge)))));

    final buttonLabel = _recoveryError.isNotEmpty
        ? '重新核对'
        : _checkingRecovery
        ? '正在核对…'
        : _submitting
        ? '赠送中…'
        : _retryPending
        ? '重试确认结果'
        : insufficient
        ? (canRecharge ? '去充值' : '余额不足')
        : '确认赠送';

    final recipientTitle = _singleRecipient?.name ?? widget.roomName;

    return PopScope(
      canPop: !_submitting,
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
            key: const Key('room-gift-sheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: OriginColors.hot.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: OriginColors.hot.withValues(alpha: .48),
                      ),
                    ),
                    child: const Icon(
                      Icons.card_giftcard_rounded,
                      color: OriginColors.hot,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '送给 $recipientTitle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              '余额 ${formatGroupedInt(balance)} $currency',
                              style: TextStyle(
                                color: insufficient
                                    ? OriginColors.warning
                                    : OriginColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (canRecharge) ...[
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: _submitting ? null : _openRecharge,
                                child: const Text(
                                  '充值',
                                  style: TextStyle(
                                    color: OriginColors.accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: _submitting ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_loadingSkus)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_loadError.isNotEmpty)
                TwitchEmptyState(
                  icon: Icons.card_giftcard_rounded,
                  title: _loadError,
                  actionLabel: '重新加载',
                  onAction: _loadSkus,
                )
              else if (_skus.isEmpty)
                const TwitchEmptyState(
                  icon: Icons.card_giftcard_rounded,
                  title: '暂无可赠送的礼物',
                )
              else ...[
                if (_retryPending) ...[
                  const TwitchNoticeBanner(
                    message: '上次赠礼结果尚未确认，已锁定原礼物与数量以避免重复扣款。',
                    tone: OriginColors.warning,
                    icon: Icons.hourglass_top_rounded,
                  ),
                  const SizedBox(height: 12),
                ],
                GiftSkuGrid(
                  gifts: _skus,
                  selected: sku,
                  quantity: parsed.valid ? parsed.quantity : 0,
                  currency: currency,
                  apiBaseUrl: state.apiBaseUrl,
                  enabled: !_editingLocked,
                  onSelect: (gift) {
                    if (_editingLocked) return;
                    if (sku?.id == gift.id) {
                      _incrementQty();
                      return;
                    }
                    setState(() {
                      _selectedSkuId = gift.id;
                      _qtyController.text = '1';
                      _formError = '';
                      _serverInsufficient = false;
                    });
                  },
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
                          Text(
                            _singleRecipient == null ? '每人数量' : '数量',
                            style: const TextStyle(
                              color: OriginColors.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: '减少数量',
                            onPressed:
                                _editingLocked || !parsed.valid || parsed.quantity <= 1
                                ? null
                                : () => _updateQty('${parsed.quantity - 1}'),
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
                              key: const Key('room-gift-qty-field'),
                              controller: _qtyController,
                              enabled: !_editingLocked,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(9),
                              ],
                              onChanged: _updateQty,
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
                            onPressed: _editingLocked ? null : _incrementQty,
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
                      if (!_editingLocked) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final preset in const [1, 5, 10, 52])
                              TwitchCategoryPill(
                                label: '× $preset',
                                selected: parsed.valid && parsed.quantity == preset,
                                selectedColor: OriginColors.signal,
                                selectedTextColor: OriginColors.ink,
                                onTap: () => _updateQty('$preset'),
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
                          : OriginColors.limeSoftBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '合计',
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${_pendingCommand != null ? formatGroupedInt(_pendingCommand!.expectedTotalFace) : (totalFace != null ? formatGroupedInt(totalFace) : '—')} $currency',
                            style: TextStyle(
                              color: insufficient
                                  ? OriginColors.warning
                                  : OriginColors.accent,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '礼物不参与会员折扣 · 赠送后不可撤销',
                        style: TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  TwitchNoticeBanner(
                    message: statusMessage,
                    tone: insufficient
                        ? OriginColors.warning
                        : OriginColors.danger,
                    icon: Icons.error_outline_rounded,
                  ),
                ],
                const SizedBox(height: 12),
                PrimaryButton(
                  key: const Key('room-gift-submit-button'),
                  label: buttonLabel,
                  icon: Icons.card_giftcard_rounded,
                  onPressed: buttonDisabled ? null : _submit,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
