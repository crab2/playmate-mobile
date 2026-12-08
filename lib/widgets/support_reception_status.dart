import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/json_codec.dart';
import '../core/api/realtime_socket.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/reception/reception_state.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

/// Queue updates use the business room ID, independently of chat history.
class SupportReceptionStatus extends StatefulWidget {
  const SupportReceptionStatus({
    super.key,
    required this.roomId,
    required this.state,
    this.onStatusUpdated,
  });
  final String roomId;
  final ClubState state;
  final ValueChanged<ReceptionRound>? onStatusUpdated;

  @override
  State<SupportReceptionStatus> createState() => _SupportReceptionStatusState();
}

class _SupportReceptionStatusState extends State<SupportReceptionStatus> {
  late final owner = widget.state.currentUser;
  late final repository = widget.state.reception!;
  late Future<ReceptionRound> round = _fetchRound();
  StreamSubscription<RealtimeEnvelope>? events;
  StreamSubscription<RealtimeSocketStatus>? connection;
  Timer? refreshTimer;
  bool cancelling = false;
  bool get isCurrent => mounted && identical(owner, widget.state.currentUser);

  Future<ReceptionRound> _fetchRound() async {
    final result = await repository.roomState(widget.roomId);
    if (isCurrent) {
      widget.onStatusUpdated?.call(result);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    final socket = widget.state.chatSocket;
    events = socket?.messages.listen((event) {
      if ((event.event.startsWith('customer.reception.') ||
              event.event.startsWith('customer.session.')) &&
          asId(asJsonMap(event.data)['roomId']) == widget.roomId) {
        _scheduleRefresh();
      }
    });
    connection = socket?.statuses.listen((status) {
      if (status == RealtimeSocketStatus.open) _scheduleRefresh();
    });
  }

  void _scheduleRefresh() {
    refreshTimer?.cancel();
    refreshTimer = Timer(const Duration(milliseconds: 150), _refresh);
  }

  void _refresh() {
    if (!isCurrent) return;
    final next = _fetchRound();
    setState(() {
      round = next;
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    events?.cancel();
    connection?.cancel();
    super.dispose();
  }

  Future<void> _cancel(WaitingRound request) async {
    if (cancelling) return;
    setState(() => cancelling = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('取消本次等待？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('继续等待'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认取消'),
            ),
          ],
        ),
      );
      if (!isCurrent || confirmed != true) return;
      final active = await repository.current();
      if (!mounted || !isCurrent) return;
      if (active == null ||
          active.roomId != widget.roomId ||
          !active.canCancel ||
          active.round.waiting != request) {
        showOriginMessage(context, '接待状态已变化，请查看当前咨询');
        return;
      }
      await repository.cancelWaiting(widget.roomId, request);
      if (mounted && isCurrent) showOriginMessage(context, '已取消本次等待');
    } catch (error) {
      if (mounted && isCurrent) showOriginMessage(context, '$error');
    } finally {
      if (isCurrent) {
        setState(() => cancelling = false);
        _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReceptionRound>(
    future: round,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      if (snapshot.hasError) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TwitchNoticeBanner(
            message: '${snapshot.error}',
            tone: OriginColors.danger,
            icon: Icons.error_outline_rounded,
            actionLabel: '重试',
            onAction: _refresh,
          ),
        );
      }
      final status = snapshot.requireData;
      final request = status.waiting;
      if (status.label == '接待记录') return const SizedBox.shrink();
      final waiting = request != null;
      final tone = waiting
          ? OriginColors.warning
          : TwitchDiscoveryColors.supportMint;
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tone.withValues(alpha: .42)),
        ),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                status.label,
                style: TextStyle(
                  color: tone,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (request != null)
              TextButton(
                onPressed: cancelling ? null : () => _cancel(request),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: OriginColors.warning,
                ),
                child: const Text('取消等待'),
              ),
          ],
        ),
      );
    },
  );
}
