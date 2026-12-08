class TrtcCredential {
  const TrtcCredential({
    required this.sdkAppId,
    required this.rtcUserId,
    required this.strRoomId,
    required this.userSig,
    this.privateMapKey = '',
    this.scene = 'VOICE_CHAT_ROOM',
    this.role = 'ANCHOR',
  });

  final int sdkAppId;
  final String rtcUserId;
  final String strRoomId;
  final String userSig;
  final String privateMapKey;
  final String scene;
  final String role;

  bool get isValid =>
      sdkAppId > 0 &&
      rtcUserId.isNotEmpty &&
      strRoomId.isNotEmpty &&
      userSig.isNotEmpty;

  bool get isAudioCall => scene.toUpperCase() == 'AUDIO_CALL';

  bool get isAudience => role.toUpperCase() == 'AUDIENCE';
}
