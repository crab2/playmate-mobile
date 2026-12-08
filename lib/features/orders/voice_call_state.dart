import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';
import 'room_models.dart';

enum VoiceCallStatus {
  ringing,
  accepted,
  rejected,
  cancelled,
  timeout,
  ended,
  unknown,
}

VoiceCallStatus parseVoiceCallStatus(String raw) {
  switch (raw.trim().toUpperCase()) {
    case 'RINGING':
      return VoiceCallStatus.ringing;
    case 'ACCEPTED':
      return VoiceCallStatus.accepted;
    case 'REJECTED':
      return VoiceCallStatus.rejected;
    case 'CANCELLED':
    case 'CANCELED':
      return VoiceCallStatus.cancelled;
    case 'TIMEOUT':
    case 'EXPIRED':
      return VoiceCallStatus.timeout;
    case 'ENDED':
    case 'FINISHED':
    case 'CLOSED':
      return VoiceCallStatus.ended;
    default:
      return VoiceCallStatus.unknown;
  }
}

DateTime? parseServerTimestamp(Object? value) {
  if (value == null) return null;
  if (value is num) {
    final raw = value.toInt();
    if (raw <= 0) return null;
    final millis = raw < 10000000000 ? raw * 1000 : raw;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  final numeric = int.tryParse(text);
  if (numeric != null && numeric > 0) {
    final millis = numeric < 10000000000 ? numeric * 1000 : numeric;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

class VoiceCall {
  const VoiceCall({
    required this.id,
    required this.roomId,
    this.chatRoomId = '',
    this.orderId = '',
    this.callerUserId = '',
    this.callerUserType = 2,
    this.callerDisplayName = '',
    this.callerAvatarUrl = '',
    this.calleeUserId = '',
    this.calleeUserType = 2,
    this.calleeDisplayName = '',
    this.calleeAvatarUrl = '',
    this.status = VoiceCallStatus.unknown,
    this.rawStatus = '',
    this.roomPurpose = '',
    this.roomTitle = '',
    this.supportCall = false,
    this.createdTime,
    this.expiresTime,
    this.acceptedTime,
    this.endedTime,
    this.serverTimeOffsetMs = 0,
  });

  final String id;
  final String roomId;
  final String chatRoomId;
  final String orderId;
  final String callerUserId;
  final int callerUserType;
  final String callerDisplayName;
  final String callerAvatarUrl;
  final String calleeUserId;
  final int calleeUserType;
  final String calleeDisplayName;
  final String calleeAvatarUrl;
  final VoiceCallStatus status;
  final String rawStatus;
  final String roomPurpose;
  final String roomTitle;
  final bool supportCall;
  final DateTime? createdTime;
  final DateTime? expiresTime;
  final DateTime? acceptedTime;
  final DateTime? endedTime;
  final int serverTimeOffsetMs;

  bool get isRinging => status == VoiceCallStatus.ringing;
  bool get isTerminal => status != VoiceCallStatus.ringing;

  bool isIncomingFor(String currentUserId) {
    if (currentUserId.isNotEmpty && calleeUserId.isNotEmpty) {
      return calleeUserId == currentUserId && calleeUserType == 2;
    }
    return calleeUserType == 2 && callerUserId != currentUserId;
  }

  bool isOutgoingFrom(String currentUserId) {
    if (currentUserId.isNotEmpty && callerUserId.isNotEmpty) {
      return callerUserId == currentUserId && callerUserType == 2;
    }
    return false;
  }

  int remainingSecondsAt([DateTime? now]) {
    final expires = expiresTime;
    if (expires == null) return 0;
    final current = now ?? DateTime.now();
    final serverNowMs = current.millisecondsSinceEpoch + serverTimeOffsetMs;
    final diffMs = expires.millisecondsSinceEpoch - serverNowMs;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil().clamp(0, 3600);
  }

  String statusMessage({bool outgoing = false}) {
    switch (status) {
      case VoiceCallStatus.ringing:
        return outgoing ? '正在呼叫对方...' : '邀请你加入语音聊天';
      case VoiceCallStatus.accepted:
        return '对方已接通';
      case VoiceCallStatus.rejected:
        return outgoing ? '对方已拒绝语音邀请' : '已拒绝语音邀请';
      case VoiceCallStatus.cancelled:
        return outgoing ? '已取消语音呼叫' : '对方已取消语音邀请';
      case VoiceCallStatus.timeout:
        return '呼叫超时，对方暂未接听';
      case VoiceCallStatus.ended:
        return '语音通话已结束';
      case VoiceCallStatus.unknown:
        return '语音状态已更新';
    }
  }
}

VoiceCall mapVoiceCall(Map<String, dynamic> dto) {
  final rawStatus = asString(dto['status']);
  final roomPurpose = asString(dto['roomPurpose']).toUpperCase();
  final serverTime = parseServerTimestamp(dto['serverTime']);
  final offsetMs = serverTime == null
      ? 0
      : serverTime.millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch;
  final callerRole = asString(dto['callerRole']).toUpperCase();
  final callerType = asInt(dto['callerUserType'], 2);
  final calleeType = asInt(dto['calleeUserType'], 2);
  return VoiceCall(
    id: asId(dto['callId'], asId(dto['id'])),
    roomId: asId(dto['roomId']),
    chatRoomId: asId(dto['chatRoomId']),
    orderId: asId(dto['orderId']),
    callerUserId: asId(dto['callerUserId']),
    callerUserType: callerType,
    callerDisplayName: asString(
      dto['callerDisplayName'],
      asString(dto['callerName'], '语音邀请'),
    ),
    callerAvatarUrl: asString(dto['callerAvatarUrl']),
    calleeUserId: asId(dto['calleeUserId']),
    calleeUserType: calleeType,
    calleeDisplayName: asString(
      dto['calleeDisplayName'],
      asString(dto['calleeName']),
    ),
    calleeAvatarUrl: asString(dto['calleeAvatarUrl']),
    status: parseVoiceCallStatus(rawStatus),
    rawStatus: rawStatus,
    roomPurpose: roomPurpose,
    roomTitle: asString(dto['roomTitle'], asString(dto['roomName'])),
    supportCall:
        asBool(dto['supportCall']) ||
        roomPurpose == 'CUSTOMER_SERVICE' ||
        callerType == 1 ||
        calleeType == 1 ||
        callerRole.contains('CS'),
    createdTime: parseServerTimestamp(dto['createdTime']),
    expiresTime: parseServerTimestamp(dto['expiresTime']),
    acceptedTime: parseServerTimestamp(dto['acceptedTime']),
    endedTime: parseServerTimestamp(dto['endedTime']),
    serverTimeOffsetMs: offsetMs,
  );
}

/// 防止终端推送与轮询竞态导致的已结束来电/房间短暂回弹。
class TerminationGate {
  TerminationGate({this.ttl = const Duration(seconds: 45)});

  final Duration ttl;
  final Map<String, DateTime> _terminatedRooms = <String, DateTime>{};
  final Map<String, DateTime> _terminatedCalls = <String, DateTime>{};

  void markRoomTerminated(String roomId, [DateTime? now]) {
    if (roomId.isEmpty) return;
    _terminatedRooms[roomId] = now ?? DateTime.now();
  }

  void markCallTerminated(String callId, [DateTime? now]) {
    if (callId.isEmpty) return;
    _terminatedCalls[callId] = now ?? DateTime.now();
  }

  void clearRoomTermination(String roomId) {
    if (roomId.isEmpty) return;
    _terminatedRooms.remove(roomId);
  }

  bool isRoomTerminated(String roomId) {
    _prune(DateTime.now());
    return _terminatedRooms.containsKey(roomId);
  }

  bool isSuppressed(VoiceCall call, [DateTime? now]) {
    final current = now ?? DateTime.now();
    _prune(current);
    if (call.id.isNotEmpty && _terminatedCalls.containsKey(call.id)) {
      return true;
    }
    if (call.roomId.isNotEmpty && _terminatedRooms.containsKey(call.roomId)) {
      return true;
    }
    return false;
  }

  void _prune(DateTime now) {
    _terminatedRooms.removeWhere((_, at) => now.difference(at) > ttl);
    _terminatedCalls.removeWhere((_, at) => now.difference(at) > ttl);
  }

  void clear() {
    _terminatedRooms.clear();
    _terminatedCalls.clear();
  }
}

bool isBusyVoiceError(Object error) {
  if (error is! ApiError) return false;
  final code = error.code?.toString().trim();
  return code == '1002027024' || code == '1002027002';
}

bool isAlreadyVoiceOnlineError(Object error) {
  if (error is! ApiError) return false;
  return error.code?.toString().trim() == '1002027023';
}

bool isCallNoLongerRingingError(Object error) {
  if (error is! ApiError) return false;
  return error.code?.toString().trim() == '1002027006';
}

OrderRoomMember? pickCounterpartMember(
  OrderRoomSnapshot room,
  String currentUserId, {
  bool preferSupport = false,
}) {
  final others = room.members.where(
    (m) => m.inRoom && m.userId.isNotEmpty && m.userId != currentUserId,
  );
  if (preferSupport) {
    for (final m in others) {
      if (m.userType == 1 || m.role == '客服') return m;
    }
  }
  for (final m in others) {
    return m;
  }
  return null;
}

bool hasOtherVoiceOnlineMember(
  OrderRoomSnapshot room,
  String currentUserId,
) {
  return room.members.any(
    (m) =>
        m.inRoom &&
        m.voiceOnline &&
        (currentUserId.isEmpty || m.userId != currentUserId),
  );
}

