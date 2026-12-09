import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/chat/chat_gift_policy.dart';
import '../gift_sku_grid.dart';
import '../twitch_discovery_ui.dart';

const Duration giftSuccessDuration = Duration(milliseconds: 4400);

class GiftSuccessReceipt {
  const GiftSuccessReceipt({
    required this.giftName,
    required this.quantity,
    required this.receiverName,
    this.giftIcon = '',
    this.recipientCount = 1,
  });

  final String giftName;
  final String giftIcon;
  final int quantity;
  final String receiverName;
  final int recipientCount;
}

/// 送礼成功全屏动效层：与 PC `GiftSuccessFeedback` 一致，4.4 秒自动结束，点击任意位置或关闭按钮立即收起。
Future<void> showGiftSuccessOverlay(
  BuildContext context, {
  required GiftSuccessReceipt receipt,
  String? apiBaseUrl,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '点击任意位置收起礼物特效',
    barrierColor: Colors.black.withValues(alpha: .72),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => _GiftSuccessOverlayContent(
      receipt: receipt,
      apiBaseUrl: apiBaseUrl,
      onComplete: () {
        if (Navigator.of(dialogContext).canPop()) {
          Navigator.of(dialogContext).pop();
        }
      },
    ),
  );
}

class _GiftSuccessOverlayContent extends StatefulWidget {
  const _GiftSuccessOverlayContent({
    required this.receipt,
    required this.onComplete,
    this.apiBaseUrl,
  });

  final GiftSuccessReceipt receipt;
  final String? apiBaseUrl;
  final VoidCallback onComplete;

  @override
  State<_GiftSuccessOverlayContent> createState() =>
      _GiftSuccessOverlayContentState();
}

class _GiftSuccessOverlayContentState extends State<_GiftSuccessOverlayContent>
    with SingleTickerProviderStateMixin {
  Timer? _autoDismiss;
  AnimationController? _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _autoDismiss = Timer(giftSuccessDuration, _finish);
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    _autoDismiss?.cancel();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final receipt = widget.receipt;
    final multiCopy = receipt.recipientCount > 1
        ? '，每人 ${formatGroupedInt(receipt.quantity)} 个'
        : '';

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const Key('gift-success-dismiss-area'),
              behavior: HitTestBehavior.opaque,
              onTap: _finish,
              child: const SizedBox.expand(),
            ),
          ),
          Center(
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.favorite_rounded,
                          size: 14,
                          color: OriginColors.hot,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '心意已送达',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    AnimatedBuilder(
                      animation: _controller!,
                      builder: (context, child) {
                        final pulse = disableAnim ? 0.5 : _controller!.value;
                        return Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 152 + pulse * 14,
                              height: 152 + pulse * 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    OriginColors.hot.withValues(alpha: .36),
                                    TwitchDiscoveryColors.violet.withValues(
                                      alpha: .16,
                                    ),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              width: 116,
                              height: 116,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: TwitchDiscoveryColors.cardBg.withValues(
                                  alpha: .92,
                                ),
                                border: Border.all(
                                  color: OriginColors.signal.withValues(
                                    alpha: .72,
                                  ),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: OriginColors.hot.withValues(
                                      alpha: .35,
                                    ),
                                    blurRadius: 28,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: receipt.giftIcon.trim().isNotEmpty
                                    ? GiftSkuIcon(
                                        icon: receipt.giftIcon,
                                        apiBaseUrl: widget.apiBaseUrl,
                                        size: 74,
                                        selected: true,
                                      )
                                    : const Icon(
                                        Icons.card_giftcard_rounded,
                                        size: 62,
                                        color: OriginColors.hot,
                                      ),
                              ),
                            ),
                            Positioned(
                              right: -6,
                              bottom: 2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: OriginColors.signal,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: .4),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  '× ${formatGroupedInt(receipt.quantity)}',
                                  style: const TextStyle(
                                    color: OriginColors.bgDeep,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      receipt.giftName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '你送给 ${receipt.receiverName}$multiCopy',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 14,
            right: 16,
            child: IconButton(
              key: const Key('gift-success-close'),
              tooltip: '收起礼物特效',
              onPressed: _finish,
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: .55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
