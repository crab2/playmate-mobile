import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:tencent_rtc_sdk/trtc_cloud.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_def.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_listener.dart';

import 'trtc_models.dart';
import 'voice_engine.dart';

class TrtcVoiceEngine implements ObservableVoiceEngine {
  TRTCCloud? _cloud;
  TRTCCloudListener? _listener;
  Completer<void>? _exiting;
  final StreamController<VoiceEngineEvent> _events =
      StreamController<VoiceEngineEvent>.broadcast();
  final Set<String> _remoteUserIds = <String>{};
  Set<String> _speakingUserIds = <String>{};
  String _localRtcUserId = '';
  bool _disposed = false;

  @override
  bool connected = false;

  @override
  Stream<VoiceEngineEvent> get events => _events.stream;

  @override
  Set<String> get remoteUserIds => Set<String>.unmodifiable(_remoteUserIds);

  void _emit(VoiceEngineEvent event) {
    if (_disposed || _events.isClosed) return;
    _events.add(event);
  }

  @override
  Future<void> enter(TrtcCredential credential) async {
    if (!credential.isValid) {
      throw StateError('TRTC 凭证不完整');
    }
    if (connected) await exit();
    _remoteUserIds.clear();
    _speakingUserIds = <String>{};
    _localRtcUserId = credential.rtcUserId;
    final cloud = await TRTCCloud.sharedInstance();
    _cloud = cloud;
    final entering = Completer<void>();
    _listener = TRTCCloudListener(
      onEnterRoom: (result) {
        if (entering.isCompleted) return;
        if (result >= 0) {
          entering.complete();
        } else {
          entering.completeError(StateError('进入语音房间失败（$result）'));
        }
      },
      onRemoteUserEnterRoom: (userId) {
        if (userId.isEmpty || _remoteUserIds.contains(userId)) return;
        _remoteUserIds.add(userId);
        _emit(
          VoiceEngineEvent(
            kind: VoiceEngineEventKind.remoteUserEntered,
            rtcUserId: userId,
          ),
        );
      },
      onUserAudioAvailable: (userId, available) {
        if (!available || userId.isEmpty || _remoteUserIds.contains(userId)) {
          return;
        }
        _remoteUserIds.add(userId);
        _emit(
          VoiceEngineEvent(
            kind: VoiceEngineEventKind.remoteUserEntered,
            rtcUserId: userId,
          ),
        );
      },
      onRemoteUserLeaveRoom: (userId, reason) {
        if (userId.isEmpty) return;
        _remoteUserIds.remove(userId);
        if (_speakingUserIds.contains(userId)) {
          _speakingUserIds = Set<String>.from(_speakingUserIds)..remove(userId);
          _emit(
            VoiceEngineEvent(
              kind: VoiceEngineEventKind.speakingChanged,
              speakingUserIds: Set<String>.unmodifiable(_speakingUserIds),
            ),
          );
        }
        _emit(
          VoiceEngineEvent(
            kind: VoiceEngineEventKind.remoteUserLeft,
            rtcUserId: userId,
            reason: '$reason',
          ),
        );
      },
      onUserVoiceVolume: (userVolumes, totalVolume) {
        final next = <String>{};
        for (final info in userVolumes) {
          if (info.volume < 15 && info.vad != 1) continue;
          final id = info.userId.isEmpty ? _localRtcUserId : info.userId;
          if (id.isNotEmpty) next.add(id);
        }
        if (setEquals(next, _speakingUserIds)) return;
        _speakingUserIds = next;
        _emit(
          VoiceEngineEvent(
            kind: VoiceEngineEventKind.speakingChanged,
            speakingUserIds: Set<String>.unmodifiable(next),
          ),
        );
      },
      onError: (code, message) {
        debugPrint('[trtc] error $code $message');
        if (!entering.isCompleted) {
          entering.completeError(StateError(message.isEmpty ? '语音连接失败' : message));
        }
      },
      onExitRoom: (reason) {
        final wasConnected = connected;
        connected = false;
        _remoteUserIds.clear();
        _speakingUserIds = <String>{};
        final exiting = _exiting;
        if (exiting != null && !exiting.isCompleted) exiting.complete();
        if (wasConnected && _exiting == null) {
          _emit(
            VoiceEngineEvent(
              kind: VoiceEngineEventKind.disconnected,
              reason: '$reason',
            ),
          );
        }
      },
    );
    cloud.registerListener(_listener!);
    cloud.enterRoom(
      TRTCParams(
        sdkAppId: credential.sdkAppId,
        userId: credential.rtcUserId,
        userSig: credential.userSig,
        roomId: 0,
        strRoomId: credential.strRoomId,
        role: credential.isAudience
            ? TRTCRoleType.audience
            : TRTCRoleType.anchor,
        privateMapKey: credential.privateMapKey,
      ),
      credential.isAudioCall
          ? TRTCAppScene.audioCall
          : TRTCAppScene.voiceChatRoom,
    );
    await entering.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw TimeoutException('连接语音房间超时'),
    );
    cloud.enableAudioVolumeEvaluation(
      true,
      TRTCAudioVolumeEvaluateParams(
        interval: 300,
        enableVadDetection: true,
      ),
    );
    cloud.startLocalAudio(TRTCAudioQuality.speech);
    cloud.muteLocalAudio(false);
    cloud.muteAllRemoteAudio(false);
    connected = true;
  }

  @override
  Future<void> exit() async {
    final cloud = _cloud;
    _remoteUserIds.clear();
    _speakingUserIds = <String>{};
    _localRtcUserId = '';
    if (cloud == null) {
      connected = false;
      return;
    }
    final exiting = Completer<void>();
    _exiting = exiting;
    cloud.exitRoom();
    try {
      await exiting.future.timeout(const Duration(seconds: 8));
    } on TimeoutException {
      // 继续本地清理，避免卡在退房。
    }
    final listener = _listener;
    if (listener != null) {
      cloud.unRegisterListener(listener);
    }
    _listener = null;
    _cloud = null;
    _exiting = null;
    connected = false;
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {
    final cloud = _cloud;
    if (cloud == null) return;
    if (enabled) {
      cloud.startLocalAudio(TRTCAudioQuality.speech);
      cloud.muteLocalAudio(false);
      return;
    }
    cloud.muteLocalAudio(true);
    cloud.stopLocalAudio();
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    _cloud?.muteAllRemoteAudio(!enabled);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events.close());
    unawaited(exit());
  }
}
