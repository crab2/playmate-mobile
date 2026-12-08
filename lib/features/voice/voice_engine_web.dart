import '../../core/api/api_error.dart';
import 'trtc_models.dart';
import 'voice_engine.dart';

VoiceEngine createVoiceEngine() => _UnsupportedWebVoiceEngine();

class _UnsupportedWebVoiceEngine extends NoopVoiceEngine {
  @override
  Future<void> enter(TrtcCredential credential) async {
    throw const ApiError(
      '当前 Web 端不支持实时语音，请使用移动客户端；文字沟通仍可用',
      kind: ApiErrorKind.configuration,
    );
  }
}
