import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:tencent_rtc_sdk/trtc_cloud.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_def.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_listener.dart';

import 'trtc_models.dart';
import 'voice_engine.dart';

/// 薄适配层，封装 [TRTCCloud] 静态单例以便测试连接序列化、超时恢复与热重启重置逻辑。
@visibleForTesting
abstract class TrtcCloudBridge {
  Future<TRTCCloud> sharedInstance();
  void destroySharedInstance();
}

class _SdkTrtcCloudBridge implements TrtcCloudBridge {
  const _SdkTrtcCloudBridge();

  @override
  Future<TRTCCloud> sharedInstance() => TRTCCloud.sharedInstance();

  @override
  void destroySharedInstance() => TRTCCloud.destroySharedInstance();
}

class TrtcVoiceEngine implements ObservableVoiceEngine {
  TrtcVoiceEngine({
    @visibleForTesting TrtcCloudBridge? bridge,
    @visibleForTesting Duration? enterTimeout,
    @visibleForTesting Duration? retryEnterTimeout,
    @visibleForTesting Duration? exitTimeout,
    @visibleForTesting Duration? resetCooldown,
    @visibleForTesting bool? resetNativeOnFirstEnter,
  }) : _bridge = bridge ?? const _SdkTrtcCloudBridge(),
       _enterTimeout = enterTimeout ?? const Duration(seconds: 12),
       _retryEnterTimeout = retryEnterTimeout ?? const Duration(seconds: 10),
       _exitTimeout = exitTimeout ?? const Duration(seconds: 5),
       _resetCooldown = resetCooldown ?? const Duration(milliseconds: 120),
       _resetNativeOnFirstEnter = resetNativeOnFirstEnter ?? kDebugMode;

  final TrtcCloudBridge _bridge;
  final Duration _enterTimeout;
  final Duration _retryEnterTimeout;
  final Duration _exitTimeout;
  final Duration _resetCooldown;
  final bool _resetNativeOnFirstEnter;

  TRTCCloud? _cloud;
  TRTCCloudListener? _listener;
  Completer<void>? _activeEntering;
  Completer<void>? _exiting;
  Future<void> _opChain = Future<void>.value();
  bool _hasEnteredOnce = false;
  bool _needsNativeReset = false;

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

  /// 严格串行化所有进房 / 退房 / 重置操作，避免前一次 `exit()` 误删下一次 `enter()` 的监听器。
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _opChain = _opChain.catchError((Object _) {}).then((_) async {
      try {
        final result = await action();
        if (!completer.isCompleted) completer.complete(result);
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });
    return completer.future;
  }

  @override
  Future<void> enter(TrtcCredential credential) {
    if (!credential.isValid) {
      return Future<void>.error(StateError('TRTC 凭证不完整'));
    }
    return _enqueue(() => _enterSerialized(credential));
  }

  Future<void> _enterSerialized(TrtcCredential credential) async {
    if (_disposed) {
      throw StateError('语音引擎已释放');
    }

    var resetPerformed = false;
    if (!_hasEnteredOnce && _resetNativeOnFirstEnter) {
      // Flutter 热重启会重置 Dart 静态状态，但原生 C++ TRTCCloud 单例仍可能停留在旧房间
      // 并绑定着失效的 ReceivePort；首次进房前主动重置可避免 onEnterRoom 永远超时。
      debugPrint('[trtc] resetting stale native cloud before initial enter');
      await _resetNativeCloud();
      resetPerformed = true;
    } else if (_needsNativeReset) {
      await _resetNativeCloud();
      resetPerformed = true;
    } else if (connected || _cloud != null || _listener != null) {
      await _exitSerialized();
      if (_needsNativeReset) {
        await _resetNativeCloud();
        resetPerformed = true;
      }
    }
    _hasEnteredOnce = true;

    try {
      await _attemptEnter(credential, timeout: _enterTimeout);
    } on TimeoutException catch (error) {
      if (resetPerformed || _disposed) rethrow;
      // 原生 SDK 可能处于异常挂起或旧回调失效状态：彻底销毁重建单例后再自动重试一次。
      debugPrint(
        '[trtc] enterRoom timed out ($error), resetting native cloud and retrying once',
      );
      await _resetNativeCloud();
      if (_disposed) rethrow;
      await _attemptEnter(credential, timeout: _retryEnterTimeout);
    }
  }

  Future<void> _attemptEnter(
    TrtcCredential credential, {
    required Duration timeout,
  }) async {
    _remoteUserIds.clear();
    _speakingUserIds = <String>{};
    _localRtcUserId = credential.rtcUserId;
    final cloud = await _bridge.sharedInstance();
    _cloud = cloud;
    final entering = Completer<void>();
    _activeEntering = entering;
    var enteredNative = false;

    final listener = TRTCCloudListener(
      onEnterRoom: (result) {
        debugPrint('[trtc] onEnterRoom result=$result');
        if (entering.isCompleted) return;
        if (result >= 0) {
          enteredNative = true;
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
      onWarning: (code, message) {
        debugPrint('[trtc] warning $code $message');
      },
      onError: (code, message) {
        debugPrint('[trtc] error $code $message');
        if (!entering.isCompleted) {
          entering.completeError(
            StateError(message.isEmpty ? '语音连接失败（$code）' : message),
          );
        }
      },
      onExitRoom: (reason) {
        debugPrint('[trtc] onExitRoom reason=$reason');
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

    _listener = listener;
    cloud.registerListener(listener);
    try {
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
        timeout,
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
    } catch (error) {
      // TRTC 要求无论进房是否成功，enterRoom 必须与 exitRoom 配对，否则后续重试会异常或超时。
      connected = false;
      _remoteUserIds.clear();
      _speakingUserIds = <String>{};
      _localRtcUserId = '';
      try {
        cloud.exitRoom();
      } catch (_) {}
      if (identical(_listener, listener)) {
        try {
          cloud.unRegisterListener(listener);
        } catch (_) {}
        _listener = null;
      }
      if (identical(_cloud, cloud)) {
        _cloud = null;
      }
      if (error is TimeoutException || enteredNative) {
        _needsNativeReset = true;
      }
      rethrow;
    } finally {
      if (identical(_activeEntering, entering)) {
        _activeEntering = null;
      }
    }
  }

  @override
  Future<void> exit() {
    // 若当前正在等待进房回调，立即中断等待，避免退出房间被 12s 进房超时卡住。
    final pendingEnter = _activeEntering;
    if (pendingEnter != null && !pendingEnter.isCompleted) {
      pendingEnter.completeError(StateError('已取消连接语音房间'));
    }
    return _enqueue(_exitSerialized);
  }

  Future<void> _exitSerialized() async {
    final cloud = _cloud;
    final listener = _listener;
    _remoteUserIds.clear();
    _speakingUserIds = <String>{};
    _localRtcUserId = '';
    if (cloud == null) {
      connected = false;
      _listener = null;
      _exiting = null;
      return;
    }
    final shouldWaitExit = connected && listener != null;
    Completer<void>? exiting;
    if (shouldWaitExit) {
      exiting = Completer<void>();
      _exiting = exiting;
    }
    try {
      cloud.exitRoom();
    } catch (_) {}
    if (exiting != null) {
      try {
        await exiting.future.timeout(_exitTimeout);
      } on TimeoutException {
        debugPrint('[trtc] exitRoom timed out; scheduling native cloud reset');
        _needsNativeReset = true;
      }
    }
    if (listener != null) {
      try {
        cloud.unRegisterListener(listener);
      } catch (_) {}
    }
    if (identical(_listener, listener)) _listener = null;
    if (identical(_cloud, cloud)) _cloud = null;
    if (identical(_exiting, exiting)) _exiting = null;
    connected = false;
  }

  Future<void> _resetNativeCloud() async {
    final existingCloud = _cloud;
    final existingListener = _listener;
    if (existingCloud != null && existingListener != null) {
      try {
        existingCloud.unRegisterListener(existingListener);
      } catch (_) {}
    }
    _listener = null;
    _cloud = null;
    _exiting = null;
    connected = false;
    _remoteUserIds.clear();
    _speakingUserIds = <String>{};
    _localRtcUserId = '';
    try {
      final cloud = existingCloud ?? await _bridge.sharedInstance();
      try {
        cloud.exitRoom();
      } catch (_) {}
      _bridge.destroySharedInstance();
      if (_resetCooldown > Duration.zero) {
        await Future<void>.delayed(_resetCooldown);
      }
    } catch (error) {
      debugPrint('[trtc] reset native cloud skipped: $error');
    } finally {
      _needsNativeReset = false;
    }
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {
    final cloud = _cloud;
    if (cloud == null || !connected) return;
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
    final cloud = _cloud;
    if (cloud == null || !connected) return;
    cloud.muteAllRemoteAudio(!enabled);
  }

  @override
  void dispose() {
    _disposed = true;
    final pendingEnter = _activeEntering;
    if (pendingEnter != null && !pendingEnter.isCompleted) {
      pendingEnter.completeError(StateError('语音引擎已释放'));
    }
    unawaited(_events.close());
    unawaited(_enqueue(_exitSerialized));
  }
}
