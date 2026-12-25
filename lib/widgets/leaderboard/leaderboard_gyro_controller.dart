import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../backdrop/backdrop_gyro_service.dart';

/// 榜单 3D 视差与全息折射控制器：
/// - 手机端实时订阅原生陀螺仪通道 [BackdropGyroService]（Android / iOS / Mobile Web）；
/// - 桌面端或支持指针悬停/滑动的设备自动响应指针微倾交互；
/// - 内部通过有限时长阻尼控制器平滑收敛，不会阻塞 `pumpAndSettle` 自动化测试。
class LeaderboardGyroController extends ChangeNotifier {
  LeaderboardGyroController({
    required TickerProvider vsync,
    Stream<BackdropGyroSample>? gyroStream,
  }) : _gyroStream = gyroStream ?? BackdropGyroService.instance.stream {
    _settleController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 680),
    )..addListener(_stepSettle);
  }

  final Stream<BackdropGyroSample> _gyroStream;
  late final AnimationController _settleController;
  StreamSubscription<BackdropGyroSample>? _gyroSub;

  Offset _currentTilt = Offset.zero;
  Offset _targetTilt = Offset.zero;
  double _currentEnergy = 0.0;
  double _targetEnergy = 0.0;
  bool _enabled = true;
  bool _hasSensorSignal = false;
  bool _pointerHovering = false;
  bool _disposed = false;

  /// 当前平滑后的水平倾角（-1.0 ~ 1.0）。
  double get tiltX => _currentTilt.dx;

  /// 当前平滑后的垂直倾角（-1.0 ~ 1.0）。
  double get tiltY => _currentTilt.dy;

  /// 当前姿态偏移量。
  Offset get tilt => _currentTilt;

  /// 当前角速度/交互能量强度（0.0 ~ 1.0），用于驱动全息高光与粒子加速。
  double get energy => _currentEnergy;

  /// 是否已接收到陀螺仪信号或正在指针交互中。
  bool get isInteractive => _hasSensorSignal || _pointerHovering;

  /// 是否正在接收硬件陀螺仪信号。
  bool get hasSensorSignal => _hasSensorSignal;

  /// 启用或暂停传感器监听（遵循无障碍减动效与前后台生命周期）。
  void setEnabled(bool enabled) {
    if (_disposed || _enabled == enabled) return;
    _enabled = enabled;
    if (!enabled) {
      _stopSubscription();
      _settleController.stop();
      _pointerHovering = false;
      _currentTilt = Offset.zero;
      _targetTilt = Offset.zero;
      _currentEnergy = 0.0;
      _targetEnergy = 0.0;
      notifyListeners();
    } else {
      _startSubscription();
    }
  }

  /// 启动陀螺仪监听。
  void start() {
    if (_disposed || !_enabled) return;
    _startSubscription();
  }

  void _startSubscription() {
    if (_gyroSub != null || _disposed) return;
    _gyroSub = _gyroStream.listen(_onGyroSample, onError: (_) {});
  }

  void _stopSubscription() {
    _gyroSub?.cancel();
    _gyroSub = null;
  }

  void _onGyroSample(BackdropGyroSample sample) {
    if (_disposed || !_enabled) return;
    _hasSensorSignal = true;
    final nextTilt = Offset(
      sample.tiltX.clamp(-1.0, 1.0),
      sample.tiltY.clamp(-1.0, 1.0),
    );
    final delta = (nextTilt - _targetTilt).distance;
    _targetTilt = nextTilt;
    final rawEnergy = math.max(
      sample.rateMagnitude * 0.85,
      math.min(1.0, delta * 3.2 + sample.tiltMagnitude * 0.25),
    );
    _targetEnergy = rawEnergy.clamp(0.0, 1.0);
    _kickSettle();
  }

  /// 桌面端鼠标悬停或触摸移动时的归一化局部坐标（-1.0 ~ 1.0）。
  void updatePointerNormalized(Offset normalized) {
    if (_disposed || !_enabled) return;
    _pointerHovering = true;
    final clamped = Offset(
      normalized.dx.clamp(-1.0, 1.0),
      normalized.dy.clamp(-1.0, 1.0),
    );
    final delta = (clamped - _targetTilt).distance;
    _targetTilt = clamped;
    _targetEnergy = math.max(_targetEnergy * 0.7, (delta * 2.8 + 0.35)).clamp(
      0.0,
      1.0,
    );
    _kickSettle();
  }

  /// 指针离开时平滑回正。
  void clearPointer() {
    if (_disposed || !_pointerHovering) return;
    _pointerHovering = false;
    if (!_hasSensorSignal) {
      _targetTilt = Offset.zero;
      _targetEnergy = 0.0;
      _kickSettle();
    }
  }

  void _kickSettle() {
    if (_disposed || !_enabled) return;
    if (!_settleController.isAnimating) {
      _settleController.forward(from: 0.0);
    } else if (_settleController.value > 0.72) {
      _settleController.forward(from: 0.0);
    }
  }

  void _stepSettle() {
    if (_disposed) return;
    const tiltLerp = 0.24;
    const energyLerp = 0.16;

    _currentTilt = Offset(
      _currentTilt.dx + (_targetTilt.dx - _currentTilt.dx) * tiltLerp,
      _currentTilt.dy + (_targetTilt.dy - _currentTilt.dy) * tiltLerp,
    );
    _currentEnergy += (_targetEnergy - _currentEnergy) * energyLerp;

    // 能量在静止后自然衰减，保留余韵
    if (!_pointerHovering) {
      _targetEnergy *= 0.90;
    }

    final tiltSettled = (_currentTilt - _targetTilt).distance < 0.002;
    final energySettled = (_currentEnergy - _targetEnergy).abs() < 0.004;
    if (tiltSettled && energySettled) {
      _currentTilt = _targetTilt;
      _currentEnergy = _targetEnergy < 0.01 ? 0.0 : _targetEnergy;
      _settleController.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopSubscription();
    _settleController.dispose();
    super.dispose();
  }
}
