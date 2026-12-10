import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../features/orders/order_service_timing.dart';
import 'order_service_completion_dialog.dart';

typedef _OrderRound = ({String id, String roundId});

/// Schedules against active orders, independently of any room or order route.
class OrderServiceCompletionReminder extends NavigatorObserver
    with WidgetsBindingObserver {
  OrderServiceCompletionReminder(this._state) {
    _state.addListener(_schedule);
    WidgetsBinding.instance.addObserver(this);
  }

  final ClubState _state;
  final _reminded = <_OrderRound>{};
  final _failedSamples = <String, OrderServiceTiming?>{};
  NoticeSession? _owner;
  Route<dynamic>? _top;
  Timer? _timer;
  bool _checking = false;
  bool _disposed = false;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top = topRoute;
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule();

  bool get _canPrompt {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return !_disposed &&
        _top is PageRoute &&
        navigator?.mounted == true &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
  }

  _OrderRound _key(ClubOrder order) =>
      (id: order.id, roundId: order.currentRoundId);

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final owner = _state.noticeSession;
    if (_owner != owner) {
      _owner = owner;
      _reminded.clear();
      _failedSamples.clear();
    }
    if (owner == null || !_canPrompt || _checking) return;

    ClubOrder? next;
    Duration? delay;
    for (final order in _state.orders) {
      if (!_state.canEndOrderService(order) ||
          _reminded.contains(_key(order)) ||
          _failedSamples[order.id] == order.serviceTiming) {
        continue;
      }
      final remaining = order.remainingServiceTime;
      if (remaining != null && (delay == null || remaining < delay)) {
        next = order;
        delay = remaining;
      }
    }
    if (next == null || delay == null) return;
    final candidate = next;
    _timer = Timer(delay, () => unawaited(_checkAndPrompt(candidate, owner)));
  }

  Future<void> _checkAndPrompt(ClubOrder candidate, NoticeSession owner) async {
    if (!_canPrompt || owner != _state.noticeSession) return;
    _checking = true;
    try {
      final ClubOrder latest;
      try {
        latest = await _state.refreshOrder(candidate.id);
      } catch (_) {
        // A fresh sample after a later refresh can retry the failed read.
        if (owner == _state.noticeSession) {
          _failedSamples[candidate.id] = candidate.serviceTiming;
        }
        return;
      }
      final nav = navigator;
      if (nav == null ||
          !nav.mounted ||
          !_canPrompt ||
          owner != _state.noticeSession ||
          !_state.canEndOrderService(latest) ||
          latest.remainingServiceTime != Duration.zero ||
          !_reminded.add(_key(latest))) {
        return;
      }
      _failedSamples.remove(candidate.id);
      await showOrderServiceCompletion(
        nav.context,
        _state,
        latest,
        expired: true,
      );
    } finally {
      _checking = false;
      _schedule();
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _state.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
  }
}
