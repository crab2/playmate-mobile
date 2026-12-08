import 'dart:async';

import 'trtc_models.dart';

enum VoiceEngineEventKind {
  remoteUserEntered,
  remoteUserLeft,
  speakingChanged,
  disconnected,
}

class VoiceEngineEvent {
  const VoiceEngineEvent({
    required this.kind,
    this.rtcUserId = '',
    this.speakingUserIds = const {},
    this.reason = '',
  });

  final VoiceEngineEventKind kind;
  final String rtcUserId;
  final Set<String> speakingUserIds;
  final String reason;
}

abstract class VoiceEngine {
  bool get connected;

  Future<void> enter(TrtcCredential credential);

  Future<void> exit();

  Future<void> setMicrophoneEnabled(bool enabled);

  Future<void> setSpeakerEnabled(bool enabled);

  void dispose();
}

abstract interface class ObservableVoiceEngine implements VoiceEngine {
  Stream<VoiceEngineEvent> get events;

  Set<String> get remoteUserIds;
}

class NoopVoiceEngine implements VoiceEngine {
  @override
  bool connected = false;

  @override
  Future<void> enter(TrtcCredential credential) async {
    connected = credential.isValid;
  }

  @override
  Future<void> exit() async {
    connected = false;
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {}

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {}

  @override
  void dispose() {
    connected = false;
  }
}
