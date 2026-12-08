import 'dart:async';

import '../../core/api/json_codec.dart';
import '../../core/api/realtime_socket.dart';

const orderRealtimeEvents = <String>{
  'order.matching.changed',
  'order.changed',
  'order.audition.candidate.changed',
  'order.audition.closed',
};

const roomRealtimeEvents = <String>{
  'chat.message.created',
  'chat.message.ack',
  'chat.room.joined',
  'chat.sync',
  'chat.room.updated',
  'socket.error',
  'voice.room.presence.changed',
  'voice.room.closed',
  'voice.room.changed',
  'voice.room.member.added',
  'voice.room.member.joined',
  'voice.room.member.left',
  'voice.room.member.voice.added',
  'voice.room.member.hangup',
  'voice.room.member.microphone.changed',
  'voice.room.audition.queue.changed',
  'voice.room.member.removed',
  'voice.call.created',
  'voice.call.changed',
};

class OrderRealtimeHint {
  const OrderRealtimeHint({
    this.eventId = '',
    this.resourceType = '',
    this.resourceId = '',
    this.resourceVersion,
    this.orderId = '',
    this.orderVersion,
    this.matchingStatus = '',
    this.status,
  });

  final String eventId;
  final String resourceType;
  final String resourceId;
  final int? resourceVersion;
  final String orderId;
  final int? orderVersion;
  final String matchingStatus;
  final int? status;

  String get resolvedOrderId => orderId.isNotEmpty ? orderId : resourceId;

  int? get resolvedVersion => resourceVersion ?? orderVersion;

  String get resourceKey {
    final type = resourceType.isEmpty ? 'ORDER' : resourceType;
    final id = resourceId.isNotEmpty ? resourceId : orderId;
    return '$type:$id';
  }

  factory OrderRealtimeHint.fromData(dynamic data) {
    final json = asJsonMap(data);
    return OrderRealtimeHint(
      eventId: asString(json['eventId']),
      resourceType: asString(json['resourceType']),
      resourceId: asId(json['resourceId']),
      resourceVersion: _asOptionalInt(json['resourceVersion']),
      orderId: asId(json['orderId'], asId(json['resourceId'])),
      orderVersion: _asOptionalInt(json['orderVersion']),
      matchingStatus: asString(json['matchingStatus']),
      status: _asOptionalInt(json['status']),
    );
  }
}

int? _asOptionalInt(dynamic value) {
  if (value is num) return value.toInt();
  if (value == null || value == '') return null;
  return int.tryParse(value.toString().trim());
}

class OrderRealtimeCoordinator {
  OrderRealtimeCoordinator({
    required this.socket,
    required this.onOrderHint,
    this.onWalletHint,
    this.onNoticeHint,
    this.onSocketOpen,
    this.onRoomEvent,
    this.debounce = const Duration(milliseconds: 300),
    this.seenEventLimit = 200,
  });

  final RealtimeSocket socket;
  final Future<void> Function(OrderRealtimeHint hint) onOrderHint;
  final Future<void> Function()? onWalletHint;
  final Future<void> Function()? onNoticeHint;
  final Future<void> Function()? onSocketOpen;
  final Future<void> Function(RealtimeEnvelope envelope)? onRoomEvent;
  final Duration debounce;
  final int seenEventLimit;

  final _seenEventIds = <String>{};
  final _resourceVersions = <String, int>{};
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _orderTimer;
  OrderRealtimeHint? _pendingHint;
  bool _walletPending = false;

  bool get hasPendingRefresh => _orderTimer != null || _pendingHint != null;

  void attach() {
    detach();
    _subscriptions.add(socket.messages.listen(handleEnvelope));
    _subscriptions.add(socket.statuses.listen(_handleStatus));
    socket.connect();
  }

  void detach() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _orderTimer?.cancel();
    _orderTimer = null;
    _pendingHint = null;
    _walletPending = false;
  }

  void handleEnvelope(RealtimeEnvelope envelope) {
    if (envelope.event == 'user.notice.created' ||
        envelope.event == 'user.notice.changed') {
      final onNotice = onNoticeHint;
      if (onNotice != null && asJsonMap(envelope.data)['category'] != 'ROOM') {
        unawaited(onNotice());
      }
      return;
    }
    if (roomRealtimeEvents.contains(envelope.event)) {
      final onRoom = onRoomEvent;
      if (onRoom != null) unawaited(onRoom(envelope));
      return;
    }
    if (!orderRealtimeEvents.contains(envelope.event)) return;
    final hint = OrderRealtimeHint.fromData(envelope.data);
    if (!rememberEvent(hint)) return;
    _scheduleOrderRefresh(hint);
    if (envelope.event == 'order.changed') {
      _walletPending = true;
    }
  }

  bool rememberEvent(OrderRealtimeHint hint) {
    if (hint.eventId.isNotEmpty) {
      if (_seenEventIds.contains(hint.eventId)) return false;
      _seenEventIds.add(hint.eventId);
      if (_seenEventIds.length > seenEventLimit) {
        _seenEventIds.remove(_seenEventIds.first);
      }
    }
    final version = hint.resolvedVersion;
    if (version != null) {
      final previous = _resourceVersions[hint.resourceKey];
      if (previous != null && version < previous) return false;
      _resourceVersions[hint.resourceKey] = version;
    }
    return true;
  }

  void _handleStatus(RealtimeSocketStatus status) {
    if (status != RealtimeSocketStatus.open) return;
    final open = onSocketOpen;
    if (open != null) unawaited(open());
  }

  void _scheduleOrderRefresh(OrderRealtimeHint hint) {
    _flushSoon(hint);
  }

  void _flushSoon(OrderRealtimeHint hint) {
    _pendingHint = hint.resolvedOrderId.isNotEmpty || _pendingHint == null
        ? hint
        : _pendingHint;
    _orderTimer?.cancel();
    if (debounce == Duration.zero) {
      unawaited(_flush());
      return;
    }
    _orderTimer = Timer(debounce, () {
      _orderTimer = null;
      unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    final hint = _pendingHint ?? const OrderRealtimeHint();
    final refreshWallet = _walletPending;
    _pendingHint = null;
    _walletPending = false;
    await onOrderHint(hint);
    if (refreshWallet) {
      await onWalletHint?.call();
    }
  }
}
