import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Identifies which module's vector gaming backdrop artwork to render.
enum BackdropScene { general, home, find, orders, profile }

/// Mutable interaction telemetry shared with [CustomPainter] repaints without
/// forcing widget subtree rebuilds during scrolls, pointer gestures, or
/// gyroscope tilt updates.
class GameBackdropMotion extends ChangeNotifier {
  double _verticalScroll = 0;
  double _horizontalScroll = 0;
  double _channelProgress = 1;
  double _phaseProgress = 0;
  Offset? _pointerNormalized;
  double _impulse = 0;
  double _impulsePhase = 0;
  double _entrance = 1;
  Offset _gyroTilt = Offset.zero;
  double _wavePhase = 0;
  double _waveEnergy = 0;
  Offset _waveDirection = const Offset(0.86, -0.51);

  // 首页「心愿匹配」流光背景专属动态遥测（精选大厅 ↔ 心愿匹配无缝溶合）
  double _ambientPhase = 0.18;
  bool _hasLiveStageMorph = false;
  double _stageMorph = 0.0;
  double _verticalDragTension = 0.0;
  double _carouselDrift = 0.0;
  Color _wishPrimaryColor = const Color(0xFFFF5C9A);
  Color _wishSecondaryColor = const Color(0xFF9146FF);
  double _wishBloom = 0.0;

  double get verticalScroll => _verticalScroll;
  double get horizontalScroll => _horizontalScroll;
  double get channelProgress => _channelProgress;
  double get phaseProgress => _phaseProgress;
  Offset? get pointerNormalized => _pointerNormalized;
  double get impulse => _impulse;
  double get impulsePhase => _impulsePhase;
  double get entrance => _entrance;
  Offset get gyroTilt => _gyroTilt;
  double get wavePhase => _wavePhase;
  double get waveEnergy => _waveEnergy;
  Offset get waveDirection => _waveDirection;

  double get ambientPhase => _ambientPhase;
  double get effectiveHomeMorph =>
      (_hasLiveStageMorph ? _stageMorph : _phaseProgress).clamp(0.0, 1.0);
  double get verticalDragTension => _verticalDragTension;
  double get carouselDrift => _carouselDrift;
  Color get wishPrimaryColor => _wishPrimaryColor;
  Color get wishSecondaryColor => _wishSecondaryColor;
  double get wishBloom => _wishBloom;

  /// Accumulates bounded scroll delta so switching sub-views never jumps.
  void addScrollDelta({double vertical = 0, double horizontal = 0}) {
    if (vertical == 0 && horizontal == 0) return;
    _verticalScroll = (_verticalScroll + vertical).clamp(-24000.0, 24000.0);
    _horizontalScroll = (_horizontalScroll + horizontal).clamp(-8000.0, 8000.0);
    _wavePhase = (_wavePhase + (vertical * 0.0024 + horizontal * 0.0020)) %
        (math.pi * 2000);
    notifyListeners();
  }

  void setChannelProgress(double value) {
    final clamped = value.clamp(0.0, 2.0);
    if ((clamped - _channelProgress).abs() < 0.0005) return;
    _channelProgress = clamped;
    notifyListeners();
  }

  void setPhaseProgress(double value) {
    final clamped = value.clamp(0.0, 3.0);
    if ((clamped - _phaseProgress).abs() < 0.0005) return;
    _phaseProgress = clamped;
    notifyListeners();
  }

  void setPointerNormalized(Offset? normalized) {
    _pointerNormalized = normalized;
    notifyListeners();
  }

  void setImpulse({required double strength, required double phase}) {
    _impulse = strength.clamp(0.0, 1.0);
    _impulsePhase = phase.clamp(0.0, 1.0);
    notifyListeners();
  }

  void setEntrance(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if ((clamped - _entrance).abs() < 0.0005) return;
    _entrance = clamped;
    notifyListeners();
  }

  /// Updates gyroscope-driven tilt, wave propagation phase, and wave energy.
  void setGyroWave({
    required Offset tilt,
    required double wavePhase,
    required double waveEnergy,
    Offset? waveDirection,
  }) {
    final nextTilt = Offset(
      tilt.dx.clamp(-1.0, 1.0),
      tilt.dy.clamp(-1.0, 1.0),
    );
    final nextEnergy = waveEnergy.clamp(0.0, 1.0);
    final nextPhase = wavePhase % (math.pi * 2000);
    final nextDir = waveDirection ?? _waveDirection;

    final changed =
        (nextTilt - _gyroTilt).distanceSquared > 0.000001 ||
        (nextEnergy - _waveEnergy).abs() > 0.0004 ||
        (nextPhase - _wavePhase).abs() > 0.0004 ||
        (nextDir - _waveDirection).distanceSquared > 0.000004;
    if (!changed) return;

    _gyroTilt = nextTilt;
    _waveEnergy = nextEnergy;
    _wavePhase = nextPhase;
    _waveDirection = nextDir;
    notifyListeners();
  }

  /// Clears live gyroscope state (used when reduce-motion accessibility is on).
  void resetGyro() {
    if (_gyroTilt == Offset.zero && _waveEnergy == 0) return;
    _gyroTilt = Offset.zero;
    _waveEnergy = 0;
    notifyListeners();
  }

  /// 更新首页流光的连续呼吸相位（`0.0 ~ 1.0` 无缝循环）。
  void setAmbientPhase(double value) {
    final normalized = value % 1.0;
    final clamped = normalized < 0 ? normalized + 1.0 : normalized;
    if ((clamped - _ambientPhase).abs() < 0.0001) return;
    _ambientPhase = clamped;
    notifyListeners();
  }

  /// 同步首页双屏切换进度与实时拖拽张力（`0.0` 精选大厅 ↔ `1.0` 心愿匹配）。
  void setHomeStageState({
    required double morph,
    required double dragTension,
    bool live = true,
  }) {
    final nextMorph = morph.clamp(0.0, 1.0);
    final nextTension = dragTension.clamp(-1.0, 1.0);
    if (_hasLiveStageMorph == live &&
        (nextMorph - _stageMorph).abs() < 0.0005 &&
        (nextTension - _verticalDragTension).abs() < 0.0005) {
      return;
    }
    _hasLiveStageMorph = live;
    _stageMorph = nextMorph;
    _verticalDragTension = nextTension;
    notifyListeners();
  }

  /// 同步首页横向卡片轮播（服务轮播 / 3D 心愿卡）带来的流光侧向漂移。
  void setCarouselDrift(double value) {
    final clamped = value.clamp(-1.8, 1.8);
    if ((clamped - _carouselDrift).abs() < 0.0008) return;
    _carouselDrift = clamped;
    notifyListeners();
  }

  /// 同步心愿匹配动态主题色板与柔光呼吸光涌。
  void setHomeChromaticState({
    Color? wishPrimary,
    Color? wishSecondary,
    double? wishBloom,
  }) {
    final nextWishPrimary = wishPrimary ?? _wishPrimaryColor;
    final nextWishSecondary = wishSecondary ?? _wishSecondaryColor;
    final nextBloom = (wishBloom ?? _wishBloom).clamp(0.0, 1.0);

    if (nextWishPrimary == _wishPrimaryColor &&
        nextWishSecondary == _wishSecondaryColor &&
        (nextBloom - _wishBloom).abs() < 0.0008) {
      return;
    }
    _wishPrimaryColor = nextWishPrimary;
    _wishSecondaryColor = nextWishSecondary;
    _wishBloom = nextBloom;
    notifyListeners();
  }

  /// Softly bounded parallax offset combining scroll, gyroscope tilt, pointer
  /// impulse, and entrance.
  Offset parallaxShift({
    double maxY = 24,
    double maxX = 16,
    double pointerWeight = 6,
    double gyroWeight = 11,
  }) {
    final vRatio = _verticalScroll / (_verticalScroll.abs() + 420.0);
    final hRatio = _horizontalScroll / (_horizontalScroll.abs() + 320.0);
    final dy =
        -maxY * vRatio +
        math.sin(_verticalScroll * 0.0045) * 4.0 +
        (1.0 - _entrance) * 10.0 -
        (_pointerNormalized?.dy ?? 0) * pointerWeight * _impulse +
        _gyroTilt.dy * gyroWeight;
    final dx =
        -maxX * hRatio -
        (_pointerNormalized?.dx ?? 0) * pointerWeight * _impulse +
        _gyroTilt.dx * gyroWeight;
    return Offset(dx, dy);
  }

  /// Subtle micro-rotation driven by vertical/horizontal travel & phone roll.
  double get scrollTilt =>
      math.sin(_verticalScroll * 0.0032) * 0.042 +
      (_horizontalScroll / (_horizontalScroll.abs() + 400.0)) * 0.028 +
      _gyroTilt.dx * 0.065;

  /// Extra alpha boost near an active pointer touch.
  double localGlowBoost(Offset anchor, Size size) {
    final pointer = _pointerNormalized;
    if (pointer == null || _impulse <= 0.002) return 0;
    final pointerPx = Offset(
      size.width * (0.5 + pointer.dx * 0.5),
      size.height * (0.5 + pointer.dy * 0.5),
    );
    final radius = math.max(120.0, size.shortestSide * 0.55);
    final distance = (pointerPx - anchor).distance;
    final proximity = (1.0 - (distance / radius)).clamp(0.0, 1.0);
    return _impulse * proximity * 0.045;
  }
}
