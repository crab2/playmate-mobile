import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'twitch_discovery_ui.dart';

class VoiceRoomStartCard extends StatelessWidget {
  const VoiceRoomStartCard({
    super.key,
    required this.stage,
    required this.order,
    required this.companionName,
    required this.canRequest,
    required this.canCancel,
    required this.busy,
    required this.dialogOpen,
    required this.onRequestStart,
    required this.onCancelStart,
    this.compact = false,
  });

  final VoiceRoomStartStage stage;
  final ClubOrder order;
  final String companionName;
  final bool canRequest;
  final bool canCancel;
  final bool busy;
  final bool dialogOpen;
  final VoidCallback onRequestStart;
  final VoidCallback onCancelStart;
  final bool compact;

  String get _resolvedCompanionName =>
      companionName.trim().isNotEmpty ? companionName.trim() : '陪玩师';

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 280);
    final child = switch (stage) {
      VoiceRoomStartStage.needsPlayerRequest => _NeedsPlayerConfirmCard(
        key: ValueKey('start-request-${order.id}-$compact'),
        order: order,
        companionName: _resolvedCompanionName,
        canRequest: canRequest,
        busy: busy,
        dialogOpen: dialogOpen,
        compact: compact,
        onRequestStart: onRequestStart,
      ),
      VoiceRoomStartStage.awaitingPlaymates => _AwaitingPlaymatesCard(
        key: ValueKey('start-awaiting-${order.id}-$compact'),
        order: order,
        companionName: _resolvedCompanionName,
        canCancel: canCancel,
        busy: busy,
        dialogOpen: dialogOpen,
        compact: compact,
        onCancelStart: onCancelStart,
      ),
      VoiceRoomStartStage.none => const SizedBox.shrink(),
    };

    return TweenAnimationBuilder<double>(
      key: ValueKey('start-entrance-${order.id}'),
      tween: Tween(begin: disableAnimations ? 1 : 0, end: 1),
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      builder: (context, value, content) {
        return Opacity(
          opacity: value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 10),
            child: Transform.scale(
              scale: 0.97 + 0.03 * value,
              child: content,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: child,
        ),
      ),
    );
  }
}

class _NeedsPlayerConfirmCard extends StatelessWidget {
  const _NeedsPlayerConfirmCard({
    super.key,
    required this.order,
    required this.companionName,
    required this.canRequest,
    required this.busy,
    required this.dialogOpen,
    required this.compact,
    required this.onRequestStart,
  });

  final ClubOrder order;
  final String companionName;
  final bool canRequest;
  final bool busy;
  final bool dialogOpen;
  final bool compact;
  final VoidCallback onRequestStart;

  @override
  Widget build(BuildContext context) {
    final enabled = canRequest && !busy && !dialogOpen;
    final subtitle = !canRequest
        ? '当前暂不可发起确认，请等待陪玩师就绪或刷新订单状态'
        : order.memberCount > 1
        ? '确认后将通知全部 ${order.memberCount} 位陪玩师，全员确认后正式开始服务'
        : '确认后将通知 $companionName，对方确认后即可开始服务';

    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: canRequest
            ? const [Color(0xFF212C17), Color(0xFF141B27)]
            : const [Color(0xFF1B1F2A), Color(0xFF121622)],
      ),
      border: Border.all(
        color: canRequest
            ? OriginColors.signal.withValues(alpha: 0.82)
            : TwitchDiscoveryColors.pillBorder,
        width: canRequest ? 1.5 : 1.0,
      ),
      boxShadow: canRequest
          ? [
              BoxShadow(
                color: OriginColors.signal.withValues(alpha: 0.2),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ]
          : null,
    );

    if (compact) {
      return Container(
        key: const Key('order-start-prompt-card'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: decoration,
        child: Row(
          children: [
            const _StatusPill(
              label: '待你确认',
              color: OriginColors.signal,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '确认后陪玩可开始服务',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: canRequest ? '确认并通知陪玩开始服务' : '服务端尚未开放玩家通知开始动作',
              child: FilledButton(
                key: const Key('confirm-start-service-button'),
                onPressed: enabled
                    ? () {
                        HapticFeedback.mediumImpact();
                        onRequestStart();
                      }
                    : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: OriginColors.signal,
                  foregroundColor: OriginColors.bgDeep,
                  disabledBackgroundColor: TwitchDiscoveryColors.pillBg,
                  disabledForegroundColor: OriginColors.secondary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  '确认开始',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const Key('order-start-prompt-card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _StatusPill(
                label: canRequest ? '待你确认' : '暂待就绪',
                color: canRequest ? OriginColors.signal : OriginColors.warning,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _StartStepTrail(playerConfirmed: false),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '请确认开始本次服务',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Tooltip(
            message: canRequest ? '确认并通知陪玩开始服务' : '服务端尚未开放玩家通知开始动作',
            child: TactilePressScale(
              enabled: enabled,
              pressedScale: 0.97,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: OriginColors.signal.withValues(alpha: 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    key: const Key('confirm-start-service-button'),
                    onPressed: enabled
                        ? () {
                            HapticFeedback.mediumImpact();
                            onRequestStart();
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: OriginColors.signal,
                      foregroundColor: OriginColors.bgDeep,
                      disabledBackgroundColor: TwitchDiscoveryColors.pillBg,
                      disabledForegroundColor: OriginColors.secondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      Icons.play_circle_filled_rounded,
                      size: 20,
                    ),
                    label: const Text(
                      '确认并通知陪玩开始',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AwaitingPlaymatesCard extends StatelessWidget {
  const _AwaitingPlaymatesCard({
    super.key,
    required this.order,
    required this.companionName,
    required this.canCancel,
    required this.busy,
    required this.dialogOpen,
    required this.compact,
    required this.onCancelStart,
  });

  final ClubOrder order;
  final String companionName;
  final bool canCancel;
  final bool busy;
  final bool dialogOpen;
  final bool compact;
  final VoidCallback onCancelStart;

  @override
  Widget build(BuildContext context) {
    final total = order.pendingStartFulfillmentTotal;
    final ready = order.pendingStartFulfillmentReady;
    final headline = total > 1
        ? '等待陪玩师确认开始（已确认 $ready/$total 位）'
        : '已通知 $companionName，等待对方确认开始';
    final canTapCancel = canCancel && !busy && !dialogOpen;

    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF10282C), Color(0xFF121926)],
      ),
      border: Border.all(
        color: OriginColors.info.withValues(alpha: 0.58),
        width: 1.2,
      ),
      boxShadow: [
        BoxShadow(
          color: OriginColors.info.withValues(alpha: 0.14),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    );

    if (compact) {
      return Container(
        key: const Key('awaiting-playmates-start-card'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: decoration,
        child: Row(
          children: [
            const _StatusPill(
              label: '你已确认',
              color: OriginColors.info,
              checked: true,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (canCancel) ...[
              const SizedBox(width: 8),
              _CancelStartButton(
                enabled: canTapCancel,
                onPressed: onCancelStart,
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      key: const Key('awaiting-playmates-start-card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              _StatusPill(
                label: '你已确认',
                color: OriginColors.info,
                checked: true,
              ),
              SizedBox(width: 8),
              Expanded(child: _StartStepTrail(playerConfirmed: true)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      '对方点击「确认开始」后将正式进入服务中并开始计时',
                      style: TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (canCancel) ...[
                const SizedBox(width: 10),
                _CancelStartButton(
                  enabled: canTapCancel,
                  onPressed: onCancelStart,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CancelStartButton extends StatelessWidget {
  const _CancelStartButton({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: const Key('cancel-start-service-button'),
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: OriginColors.text,
        side: BorderSide(
          color: Colors.white.withValues(alpha: enabled ? 0.24 : 0.1),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: const Text(
        '取消通知',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    this.checked = false,
  });

  final String label;
  final Color color;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (checked)
            Icon(Icons.check_circle_rounded, size: 12, color: color)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 6),
                ],
              ),
            ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _StartStepTrail extends StatelessWidget {
  const _StartStepTrail({required this.playerConfirmed});

  final bool playerConfirmed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              playerConfirmed ? '✓ 玩家已确认' : '1 玩家确认',
              style: TextStyle(
                color: playerConfirmed
                    ? OriginColors.info
                    : OriginColors.signal,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: OriginColors.muted,
              ),
            ),
            Text(
              playerConfirmed ? '2 等待陪玩开始' : '2 陪玩开始',
              style: TextStyle(
                color: playerConfirmed ? Colors.white : OriginColors.muted,
                fontSize: 11,
                fontWeight: playerConfirmed ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VoiceRoomStartConfirmDialog extends StatefulWidget {
  const VoiceRoomStartConfirmDialog({
    super.key,
    required this.state,
    required this.order,
    required this.companionName,
  });

  final ClubState state;
  final ClubOrder order;
  final String companionName;

  @override
  State<VoiceRoomStartConfirmDialog> createState() =>
      _VoiceRoomStartConfirmDialogState();
}

class _VoiceRoomStartConfirmDialogState
    extends State<VoiceRoomStartConfirmDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || widget.state.orderBusy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.requestOrderStart(widget.order);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError ? error.message : '通知开始服务失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final companion = widget.companionName.trim().isNotEmpty
        ? widget.companionName.trim()
        : '陪玩师';
    final description = widget.order.memberCount > 1
        ? '通知后，全部 ${widget.order.memberCount} 位陪玩师确认即可正式开始服务计时。'
        : '通知后，$companion 即可点击「确认开始」，对方确认后正式开始服务计时。';

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final canSubmit =
            widget.state.canRequestVoiceRoomStart &&
            widget.state.activeVoiceRoomOrder?.id == widget.order.id;
        return PopScope(
          canPop: !_busy,
          child: AlertDialog(
            backgroundColor: const Color(0xFF17142E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: OriginColors.signal.withValues(alpha: 0.45),
              ),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.play_circle_filled_rounded,
                  color: OriginColors.signal,
                  size: 22,
                ),
                SizedBox(width: 8),
                Expanded(child: Text('确认通知开始服务？')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  _DialogErrorBox(message: _error!),
                ] else if (!canSubmit && !_busy) ...[
                  const SizedBox(height: 10),
                  const _DialogErrorBox(
                    message: '开始服务状态已变化，请返回房间查看最新状态',
                    isWarning: true,
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              FilledButton.icon(
                key: const Key('submit-start-service-button'),
                onPressed: _busy || widget.state.orderBusy || !canSubmit
                    ? null
                    : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: OriginColors.signal,
                  foregroundColor: OriginColors.bgDeep,
                ),
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: OriginColors.bgDeep,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(_busy ? '正在通知…' : '确认通知'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class VoiceRoomCancelStartDialog extends StatefulWidget {
  const VoiceRoomCancelStartDialog({
    super.key,
    required this.state,
    required this.order,
  });

  final ClubState state;
  final ClubOrder order;

  @override
  State<VoiceRoomCancelStartDialog> createState() =>
      _VoiceRoomCancelStartDialogState();
}

class _VoiceRoomCancelStartDialogState
    extends State<VoiceRoomCancelStartDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || widget.state.orderBusy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.cancelOrderStartRequest(widget.order);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError ? error.message : '取消开始通知失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final canSubmit =
            widget.state.canCancelVoiceRoomStartRequest &&
            widget.state.activeVoiceRoomOrder?.id == widget.order.id;
        return PopScope(
          canPop: !_busy,
          child: AlertDialog(
            backgroundColor: const Color(0xFF17142E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
            ),
            title: const Text('取消开始通知？'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '撤回后陪玩师暂不可直接开始服务，稍后你可重新确认通知。',
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  _DialogErrorBox(message: _error!),
                ] else if (!canSubmit && !_busy) ...[
                  const SizedBox(height: 10),
                  const _DialogErrorBox(
                    message: '订单状态已更新，当前无需撤回通知',
                    isWarning: true,
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('再等等'),
              ),
              FilledButton(
                key: const Key('submit-cancel-start-button'),
                onPressed: _busy || widget.state.orderBusy || !canSubmit
                    ? null
                    : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: OriginColors.warning,
                  foregroundColor: OriginColors.bgDeep,
                ),
                child: Text(_busy ? '正在撤回…' : '确认撤回'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DialogErrorBox extends StatelessWidget {
  const _DialogErrorBox({required this.message, this.isWarning = false});

  final String message;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final color = isWarning ? OriginColors.warning : OriginColors.danger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        message,
        style: TextStyle(color: color, fontSize: 12.5, height: 1.4),
      ),
    );
  }
}
