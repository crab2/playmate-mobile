import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart' show receptionProtocolVersion;
import '../../core/api/json_codec.dart';

typedef ReceptionRequest = ({String id, int version});
typedef WaitingRound = ({String id, int? version});

/// The reception request and the staff work session are different resources.
class ReceptionRound {
  const ReceptionRound._(
    this.request,
    this.queuedSessionId,
    this.workStatus,
    this.label,
  );

  final ReceptionRequest? request;
  final String? queuedSessionId;
  WaitingRound? get waiting =>
      request ??
      (queuedSessionId == null ? null : (id: queuedSessionId!, version: null));
  final int workStatus;
  final String label;

  factory ReceptionRound.fromJson(Object? raw, String roomId) {
    final data = asJsonMap(raw);
    final request = asJsonMap(data['receptionRequest']);
    final work = asJsonMap(data['workSession']);
    final version = request['version'];
    if (data['receptionRequestVersion'] != receptionProtocolVersion ||
        data['receptionRequest'] != null &&
            (asId(request['roomId']) != roomId ||
                asId(request['id']).isEmpty ||
                version is! int ||
                version < 1 ||
                !const {1, 2, 3, 4}.contains(request['status'])) ||
        data['workSession'] != null &&
            (asId(work['roomId']) != roomId ||
                asId(work['sessionId']).isEmpty ||
                !const {1, 2, 3, 4}.contains(work['status']))) {
      throw const ApiError('接待状态暂不可用，请刷新', kind: ApiErrorKind.protocol);
    }
    final workStatus = asInt(work['status']);
    final waiting = request['status'] == 1 && workStatus != 2;
    final position = asInt(data['queuePosition']);
    final String label;
    if (workStatus == 2) {
      label =
          work['operatorInitiated'] == true &&
              work['operatorMessageSent'] != true
          ? '咨询已建立'
          : '客服接待中';
    } else if (waiting || workStatus == 1) {
      label = data['agentOnline'] == false
          ? '等待客服上线'
          : position > 0
          ? '等待接待 · 第 $position 位'
          : '等待客服接入';
    } else {
      label = request['status'] == 3 || workStatus == 4
          ? '已取消等待'
          : workStatus == 3 || request['status'] == 4
          ? '本轮接待已结束'
          : '接待记录';
    }
    return ReceptionRound._(
      waiting ? (id: asId(request['id']), version: version as int) : null,
      workStatus == 1 ? asId(work['sessionId']) : null,
      workStatus,
      label,
    );
  }
}

class ActiveReception {
  const ActiveReception._(
    this.roomId,
    this.agentId,
    this.agentName,
    this.round,
    this.label,
    this.canCancel,
    this.canSwitch,
    this.switchDisabledReason,
  );

  final String roomId, agentId, agentName, label, switchDisabledReason;
  final ReceptionRound round;
  final bool canCancel, canSwitch;

  factory ActiveReception.fromJson(Object? raw) {
    final data = asJsonMap(raw);
    final roomId = asId(data['roomId']);
    if (data['interactionVersion'] != 1 ||
        roomId.isEmpty ||
        data['canSwitch'] is! bool ||
        data['voiceActive'] is! bool ||
        data['voiceConnected'] is! bool) {
      throw const ApiError('当前咨询状态暂不可用，请刷新', kind: ApiErrorKind.protocol);
    }
    final agent = asJsonMap(data['agent']);
    final agentId = asId(agent['agentId']);
    final round = ReceptionRound.fromJson(data['reception'], roomId);
    final inCall =
        data['callId'] != null ||
        data['callStatus'] != null ||
        data['voiceActive'] == true ||
        data['voiceConnected'] == true;
    final label = data['voiceConnected'] == true
        ? '通话中'
        : data['callStatus'] == 'RINGING'
        ? (data['callIncoming'] == true ? '客服正在呼叫你' : '正在呼叫客服')
        : inCall
        ? '语音会话已开启'
        : round.label;
    return ActiveReception._(
      roomId,
      agentId,
      asString(agent['displayName'], '俱乐部客服'),
      round,
      label,
      !inCall && round.waiting != null,
      data['canSwitch'] == true &&
          agentId.isNotEmpty &&
          !inCall &&
          round.request != null,
      asString(data['switchDisabledReason'], '请继续当前咨询，接待结束后可选择其他客服'),
    );
  }
}
