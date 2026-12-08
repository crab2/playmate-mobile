import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'backdrop/backdrop_gyro_service.dart';
import 'backdrop/game_backdrop_motion.dart';
import 'backdrop/game_backdrop_painter.dart';

export 'backdrop/game_backdrop_motion.dart' show BackdropScene;

/// Interactive vector dot-matrix & mesh backdrop that responds subtly to
/// device gyroscope wave motion, scroll, channel/filter switches, and pointer
/// interactions without impacting foreground readability.
class GameVectorBackdrop extends StatefulWidget {
  const GameVectorBackdrop({
    super.key,
    required this.child,
    this.scene = BackdropScene.general,
    this.safeTop = true,
    this.pageProgress,
    this.initialChannel = 0,
    this.phaseIndex = 0,
    this.isActive = true,
  });

  final Widget child;
  final BackdropScene scene;
  final bool safeTop;
  final Listenable? pageProgress;
  final int initialChannel;
  final int phaseIndex;
  final bool isActive;

  @override
  State<GameVectorBackdrop> createState() => _GameVectorBackdropState();
}

class _GameVectorBackdropState extends State<GameVectorBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _motion = GameBackdropMotion();
  late final AnimationController _impulseController;
  late final AnimationController _phaseController;
  late final AnimationController _entranceController;
  late final AnimationController _gyroWaveController;

  StreamSubscription<BackdropGyroSample>? _gyroSub;
  bool _appResumed = true;
  double _impulsePeak = 0;
  double _phaseFrom = 0;
  double _phaseTo = 0;
  bool _disableAnimations = false;

  Offset _currentGyroTilt = Offset.zero;
  Offset _targetGyroTilt = Offset.zero;
  Offset _waveDirection = const Offset(0.86, -0.51);
  double _wavePhase = 0;
  double _waveEnergy = 0;
  double _lastWaveTickValue = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motion.setChannelProgress(widget.initialChannel.toDouble());
    _motion.setPhaseProgress(widget.phaseIndex.toDouble());
    _phaseFrom = widget.phaseIndex.toDouble();
    _phaseTo = widget.phaseIndex.toDouble();

    _impulseController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 520),
        )..addListener(() {
          final t = _impulseController.value;
          final envelope = t >= 0.999
              ? 0.0
              : _impulsePeak * math.sin(math.pi * t) * (1.0 - t * 0.25);
          _motion.setImpulse(strength: envelope, phase: t);
        });

    _phaseController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 360),
        )..addListener(() {
          final t = Curves.easeOutCubic.transform(_phaseController.value);
          _motion.setPhaseProgress(_phaseFrom + (_phaseTo - _phaseFrom) * t);
        });

    _entranceController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 380),
          value: 1.0,
        )..addListener(() {
          _motion.setEntrance(
            Curves.easeOutCubic.transform(_entranceController.value),
          );
        });

    _gyroWaveController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 900),
        )..addListener(_stepGyroWave);

    widget.pageProgress?.addListener(_syncPageProgress);
    _syncPageProgress();
    _syncGyroSubscription();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncGyroSubscription();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      _impulseController.stop();
      _phaseController.stop();
      _gyroWaveController.stop();
      _entranceController.value = 1.0;
      _motion.setImpulse(strength: 0, phase: 0);
      _motion.setEntrance(1.0);
      _currentGyroTilt = Offset.zero;
      _targetGyroTilt = Offset.zero;
      _waveEnergy = 0;
      _motion.resetGyro();
    }
    _syncGyroSubscription();
  }

  @override
  void didUpdateWidget(GameVectorBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageProgress != widget.pageProgress) {
      oldWidget.pageProgress?.removeListener(_syncPageProgress);
      widget.pageProgress?.addListener(_syncPageProgress);
      _syncPageProgress();
    } else if (oldWidget.initialChannel != widget.initialChannel &&
        widget.pageProgress == null) {
      _motion.setChannelProgress(widget.initialChannel.toDouble());
    }

    if (oldWidget.phaseIndex != widget.phaseIndex) {
      _animatePhaseTo(widget.phaseIndex.toDouble());
    }

    if (oldWidget.isActive != widget.isActive) {
      if (!oldWidget.isActive && widget.isActive) {
        _triggerEntrance();
      }
      _syncGyroSubscription();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gyroSub?.cancel();
    _gyroSub = null;
    widget.pageProgress?.removeListener(_syncPageProgress);
    _impulseController.dispose();
    _phaseController.dispose();
    _entranceController.dispose();
    _gyroWaveController.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _syncGyroSubscription() {
    final shouldListen = widget.isActive && !_disableAnimations && _appResumed;
    if (shouldListen && _gyroSub == null) {
      _gyroSub = BackdropGyroService.instance.stream.listen(_onGyroSample);
    } else if (!shouldListen && _gyroSub != null) {
      _gyroSub?.cancel();
      _gyroSub = null;
    }
  }

  void _onGyroSample(BackdropGyroSample sample) {
    if (_disableAnimations || !widget.isActive) return;

    final nextTarget = Offset(
      sample.tiltX.clamp(-1.0, 1.0),
      sample.tiltY.clamp(-1.0, 1.0),
    );
    final tiltDelta = (nextTarget - _targetGyroTilt).distance;
    _targetGyroTilt = nextTarget;

    // Steer wave propagation direction gently along phone tilt vector.
    final dirVec = Offset(
      sample.tiltX * 0.72 + sample.rateX * 0.45,
      sample.tiltY * 0.72 + sample.rateY * 0.45,
    );
    final dirLen = dirVec.distance;
    if (dirLen > 0.08) {
      final norm = dirVec / dirLen;
      _waveDirection = Offset(
        _waveDirection.dx + (norm.dx - _waveDirection.dx) * 0.16,
        _waveDirection.dy + (norm.dy - _waveDirection.dy) * 0.16,
      );
      final smoothLen = _waveDirection.distance;
      if (smoothLen > 0.001) {
        _waveDirection = _waveDirection / smoothLen;
      }
    }

    // Immediate smoothed response + wave energy excitation.
    _currentGyroTilt = Offset(
      _currentGyroTilt.dx + (_targetGyroTilt.dx - _currentGyroTilt.dx) * 0.28,
      _currentGyroTilt.dy + (_targetGyroTilt.dy - _currentGyroTilt.dy) * 0.28,
    );
    final excitation = (sample.rateMagnitude * 0.58 + tiltDelta * 1.45).clamp(
      0.0,
      1.0,
    );
    _waveEnergy = math.max(_waveEnergy * 0.92, excitation).clamp(0.0, 1.0);
    _wavePhase += 0.065 + sample.rateMagnitude * 0.22 + tiltDelta * 0.35;

    _motion.setGyroWave(
      tilt: _currentGyroTilt,
      wavePhase: _wavePhase,
      waveEnergy: _waveEnergy,
      waveDirection: _waveDirection,
    );

    if (!_gyroWaveController.isAnimating || _gyroWaveController.value > 0.28) {
      _lastWaveTickValue = 0;
      _gyroWaveController.forward(from: 0);
    }
  }

  void _stepGyroWave() {
    if (_disableAnimations) return;
    final value = _gyroWaveController.value;
    final dtFraction = (value - _lastWaveTickValue).clamp(0.0, 0.12);
    _lastWaveTickValue = value;
    if (dtFraction <= 0) return;

    // Smoothly approach latest tilt and glide wave ripple to a calm stop.
    final lerpFactor = (dtFraction * 7.5).clamp(0.0, 1.0);
    _currentGyroTilt = Offset(
      _currentGyroTilt.dx +
          (_targetGyroTilt.dx - _currentGyroTilt.dx) * lerpFactor,
      _currentGyroTilt.dy +
          (_targetGyroTilt.dy - _currentGyroTilt.dy) * lerpFactor,
    );

    final decay = math.exp(-dtFraction * 4.4);
    _waveEnergy *= decay;
    if (value >= 0.999 || _waveEnergy < 0.008) {
      _waveEnergy = 0;
    }
    _wavePhase += dtFraction * (1.1 + _waveEnergy * 3.6);

    _motion.setGyroWave(
      tilt: _currentGyroTilt,
      wavePhase: _wavePhase,
      waveEnergy: _waveEnergy,
      waveDirection: _waveDirection,
    );
  }

  void _syncPageProgress() {
    final progress = widget.pageProgress;
    if (progress is PageController) {
      if (progress.hasClients && progress.position.haveDimensions) {
        _motion.setChannelProgress(
          progress.page ?? widget.initialChannel.toDouble(),
        );
      } else {
        _motion.setChannelProgress(widget.initialChannel.toDouble());
      }
    }
  }

  void _animatePhaseTo(double target) {
    if (_disableAnimations) {
      _phaseController.stop();
      _phaseFrom = target;
      _phaseTo = target;
      _motion.setPhaseProgress(target);
      return;
    }
    _phaseFrom = _motion.phaseProgress;
    _phaseTo = target;
    _phaseController.forward(from: 0);
    _triggerImpulse(strength: 0.55);
  }

  void _triggerEntrance() {
    if (_disableAnimations) {
      _motion.setEntrance(1.0);
      return;
    }
    _entranceController.forward(from: 0);
  }

  void _triggerImpulse({required double strength}) {
    if (_disableAnimations) return;
    _impulsePeak = strength;
    _impulseController.forward(from: 0);
  }

  void _updatePointer(Offset localPosition, Size size) {
    if (size.isEmpty) return;
    final nx = ((localPosition.dx / size.width) - 0.5) * 2.0;
    final ny = ((localPosition.dy / size.height) - 0.5) * 2.0;
    _motion.setPointerNormalized(
      Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0)),
    );
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      if (delta == 0) return false;
      if (notification.metrics.axis == Axis.vertical) {
        _motion.addScrollDelta(vertical: delta);
      } else if (notification.metrics is! PageMetrics) {
        _motion.addScrollDelta(horizontal: delta);
      }
    } else if (notification is OverscrollNotification) {
      final overscroll = notification.overscroll;
      if (overscroll == 0) return false;
      if (notification.metrics.axis == Axis.vertical) {
        _motion.addScrollDelta(vertical: overscroll * 0.35);
      } else if (notification.metrics is! PageMetrics) {
        _motion.addScrollDelta(horizontal: overscroll * 0.35);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final themeAccent = Theme.of(context).colorScheme.primary;
    final content = widget.safeTop
        ? SafeArea(bottom: false, child: widget.child)
        : widget.child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
        );
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            _updatePointer(event.localPosition, viewportSize);
            _triggerImpulse(strength: 0.9);
          },
          onPointerMove: (event) {
            _updatePointer(event.localPosition, viewportSize);
            if (!_impulseController.isAnimating) {
              _triggerImpulse(strength: 0.45);
            }
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: GameBackdropPainter(
                            scene: widget.scene,
                            motion: _motion,
                            themeAccent: themeAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                content,
              ],
            ),
          ),
        );
      },
    );
  }
}
