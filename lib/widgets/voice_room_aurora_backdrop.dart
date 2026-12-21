import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 亮色通透流动极光语音房背景色板（与 Stitch 语音房设计对齐）。
///
/// 采用冷灰白至极淡青柠/薄荷绿的清爽日光画布底色，搭配柔彩薄荷青、青柠绿与晴空青流光丝绸。
abstract final class VoiceRoomAuroraPalette {
  static const obsidianTop = Color(0xFFF3F9F2);
  static const obsidianMid = Color(0xFFEEF7F4);
  static const obsidianBottom = Color(0xFFEBF6F2);

  static const cobalt = Color(0xFF0D9488);
  static const geminiBlue = Color(0xFF38BDF8);
  static const electricCyan = Color(0xFF14B8A6);
  static const aquaMint = Color(0xFF84CC16);
  static const deepIndigo = Color(0xFF65A30D);
  static const geminiViolet = Color(0xFF0EA5E9);
  static const prismMagenta = Color(0xFF22C55E);
  static const softRose = Color(0xFF34D399);
}

/// 参考 Gemini App（Gemini Live / 屏幕流光极光）设计的语音房流动光影背景。
///
/// 视觉分层：
/// 1. 深空黑曜石底色（轻微随相位呼吸，保持高质感暗场底色）；
/// 2. 大尺度定向极光云（钴蓝、极光紫、电光青、绯紫沿闭合轨道缓慢漫游）；
/// 3. 双层雕塑感液态丝绸光幕（宽幅漫反射光晕 + 纤细丝绸光脊，营造真实「光与影」折痕）；
/// 4. 底部输入栏上方 Gemini Live 呼吸地平线光浪（自对话栏上方柔和漫溢）；
/// 5. 标志性 Gemini 屏幕边缘流光晕（随旋转光谱贴合视口边缘流转）；
/// 6. 聊天区动态暗影折槽，在保留流光氛围的同时确保麦位信息与聊天文字清晰可读。
class VoiceRoomAuroraBackdrop extends StatefulWidget {
  const VoiceRoomAuroraBackdrop({
    super.key,
    this.voiceOnline = false,
    this.speakingCount = 0,
    this.animate = true,
    this.debugPhase,
    this.debugEnergy,
  });

  /// 语音通道是否已连接（影响流光整体亮度与活跃度）。
  final bool voiceOnline;

  /// 当前正在发言的人数（有人发言时流光亮度与波幅柔和增强）。
  final int speakingCount;

  /// 是否开启动态流动（为 false 或系统开启减少动态效果时保持优雅静态光影）。
  final bool animate;

  /// 仅用于测试/快照渲染的固定相位（`0.0 ~ 1.0`）。
  final double? debugPhase;

  /// 仅用于测试/快照渲染的固定能量值（`0.0 ~ 1.0`）。
  final double? debugEnergy;

  @override
  State<VoiceRoomAuroraBackdrop> createState() =>
      _VoiceRoomAuroraBackdropState();
}

class _VoiceRoomAuroraBackdropState extends State<VoiceRoomAuroraBackdrop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _flowPeriodMs = 14000.0;
  static const _energyDuration = Duration(milliseconds: 650);
  static const _staticRestPhase = 0.16;

  late final Ticker _flowTicker;
  late final ValueNotifier<double> _phaseNotifier;
  late final AnimationController _energyController;
  late final ValueNotifier<double> _energyNotifier;

  Duration? _lastTickElapsed;
  double _energyFrom = 0.48;
  double _energyTo = 0.48;
  bool _appResumed = true;
  bool _disableAnimations = false;
  bool _tickerEnabled = true;

  double get _targetEnergy {
    if (widget.debugEnergy != null) {
      return widget.debugEnergy!.clamp(0.0, 1.0);
    }
    if (widget.speakingCount > 0) return 1.0;
    if (widget.voiceOnline) return 0.76;
    return 0.48;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final initialPhase = widget.debugPhase?.clamp(0.0, 1.0) ?? _staticRestPhase;
    _phaseNotifier = ValueNotifier<double>(initialPhase);
    _flowTicker = createTicker(_handleFlowTick);

    final initialEnergy = _targetEnergy;
    _energyFrom = initialEnergy;
    _energyTo = initialEnergy;
    _energyNotifier = ValueNotifier<double>(initialEnergy);

    _energyController = AnimationController(
      vsync: this,
      duration: _energyDuration,
      value: 1.0,
    )..addListener(_handleEnergyTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.of(context);
    _syncFlowPlayback();
  }

  @override
  void didUpdateWidget(covariant VoiceRoomAuroraBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.debugPhase != oldWidget.debugPhase &&
        widget.debugPhase != null) {
      _phaseNotifier.value = widget.debugPhase!.clamp(0.0, 1.0);
    }

    final nextEnergy = _targetEnergy;
    if ((nextEnergy - _energyTo).abs() > 0.001) {
      _animateEnergyTo(nextEnergy);
    }

    if (oldWidget.animate != widget.animate ||
        oldWidget.debugPhase != widget.debugPhase) {
      _syncFlowPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncFlowPlayback();
  }

  void _handleFlowTick(Duration elapsed) {
    final previous = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (previous == null) return;
    final dtMs = (elapsed - previous).inMicroseconds / 1000.0;
    if (dtMs <= 0) return;
    _phaseNotifier.value = (_phaseNotifier.value + dtMs / _flowPeriodMs) % 1.0;
  }

  void _handleEnergyTick() {
    final t = Curves.easeInOutCubic.transform(_energyController.value);
    _energyNotifier.value =
        lerpDouble(_energyFrom, _energyTo, t) ?? _energyTo;
  }

  void _animateEnergyTo(double target) {
    if (_disableAnimations || !widget.animate || widget.debugEnergy != null) {
      _energyController.stop();
      _energyFrom = target;
      _energyTo = target;
      _energyNotifier.value = target;
      return;
    }
    _energyFrom = _energyNotifier.value;
    _energyTo = target;
    _energyController.forward(from: 0.0);
  }

  void _syncFlowPlayback() {
    final shouldRun =
        widget.animate &&
        widget.debugPhase == null &&
        !_disableAnimations &&
        _tickerEnabled &&
        _appResumed;

    if (shouldRun) {
      if (!_flowTicker.isActive) {
        _lastTickElapsed = null;
        _flowTicker.start();
      }
    } else {
      if (_flowTicker.isActive) {
        _flowTicker.stop(canceled: false);
        _lastTickElapsed = null;
      }
      if (widget.debugPhase != null) {
        _phaseNotifier.value = widget.debugPhase!.clamp(0.0, 1.0);
      } else if (_disableAnimations || !widget.animate) {
        _phaseNotifier.value = _staticRestPhase;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flowTicker.dispose();
    _phaseNotifier.dispose();
    _energyController.dispose();
    _energyNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: CustomPaint(
          key: const Key('voice-room-aurora-paint'),
          painter: VoiceRoomAuroraPainter(
            phaseListenable: _phaseNotifier,
            energyListenable: _energyNotifier,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// 负责逐帧绘制 Gemini 风格流动光影的 [CustomPainter]。
///
/// 通过 `Listenable.merge` 直接监听动画控制器，逐帧重绘只在画布层完成，
/// 不会触发外层 Widget 树重建。
class VoiceRoomAuroraPainter extends CustomPainter {
  VoiceRoomAuroraPainter({
    required this.phaseListenable,
    required this.energyListenable,
  }) : super(repaint: Listenable.merge([phaseListenable, energyListenable]));

  final ValueListenable<double> phaseListenable;
  final ValueListenable<double> energyListenable;

  double get currentPhase => phaseListenable.value;
  double get currentEnergy => energyListenable.value;

  static const _tau = math.pi * 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final phase = phaseListenable.value.clamp(0.0, 1.0);
    final energy = energyListenable.value.clamp(0.0, 1.0);
    final theta = phase * _tau;
    final rect = Offset.zero & size;

    canvas.save();
    canvas.clipRect(rect);

    _drawObsidianBase(canvas, rect, theta, energy);
    _drawAmbientAuraClouds(canvas, size, theta, energy);
    _drawSculptedSilkWaves(canvas, size, theta, energy);
    _drawGeminiHorizonGlow(canvas, size, theta, energy);
    _drawFlowingShadowTroughs(canvas, rect, theta, energy);
    _drawGeminiEdgeRim(canvas, rect, theta, energy);

    canvas.restore();
  }

  /// 第 1 层：清爽通透日光薄荷青柠渐变底色。
  void _drawObsidianBase(
    Canvas canvas,
    Rect rect,
    double theta,
    double energy,
  ) {
    final breath = (math.sin(theta) + 1.0) * 0.5;
    final topColor =
        Color.lerp(
          VoiceRoomAuroraPalette.obsidianTop,
          const Color(0xFFF6FBE9),
          breath * 0.45 + energy * 0.20,
        ) ??
        VoiceRoomAuroraPalette.obsidianTop;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            topColor,
            VoiceRoomAuroraPalette.obsidianMid,
            VoiceRoomAuroraPalette.obsidianBottom,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect),
    );
  }

  /// 第 2 层：通透柔和日光极光云。
  void _drawAmbientAuraClouds(
    Canvas canvas,
    Size size,
    double theta,
    double energy,
  ) {
    final w = size.width;
    final h = size.height;
    final shortSide = math.min(w, h);
    final intensity = 0.65 + energy * 0.30;

    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.20 + 0.24 * math.cos(theta - 0.3)),
        h * (0.09 + 0.07 * math.sin(theta + 0.4)),
      ),
      radius: shortSide * (0.76 + 0.06 * math.sin(2 * theta)),
      scaleX: 1.55,
      scaleY: 0.78,
      rotation: -0.32 + 0.18 * math.sin(theta),
      color: VoiceRoomAuroraPalette.aquaMint,
      opacity: 0.16 * intensity,
      blendMode: BlendMode.srcOver,
    );

    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.86 + 0.16 * math.sin(theta - 0.6)),
        h * (0.18 + 0.11 * math.cos(theta + 0.5)),
      ),
      radius: shortSide * (0.78 + 0.06 * math.cos(2 * theta)),
      scaleX: 1.35,
      scaleY: 1.05,
      rotation: 0.38 + 0.22 * math.cos(theta),
      color: VoiceRoomAuroraPalette.electricCyan,
      opacity: 0.14 * intensity,
      blendMode: BlendMode.srcOver,
    );

    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.48 + 0.36 * math.sin(theta + 1.2)),
        h * (0.42 + 0.09 * math.cos(2 * theta - 0.5)),
      ),
      radius: shortSide * (0.64 + 0.07 * math.sin(theta + 0.8)),
      scaleX: 1.72,
      scaleY: 0.58,
      rotation: -0.36 + 0.16 * math.cos(theta),
      color: Color.lerp(
        VoiceRoomAuroraPalette.electricCyan,
        VoiceRoomAuroraPalette.geminiBlue,
        (math.cos(theta) + 1.0) * 0.32,
      )!,
      opacity: (0.10 + energy * 0.04) * intensity,
      blendMode: BlendMode.srcOver,
    );

    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.08 + 0.26 * math.cos(theta + 2.1)),
        h * (0.35 + 0.12 * math.sin(theta - 0.9)),
      ),
      radius: shortSide * 0.58,
      scaleX: 1.28,
      scaleY: 0.88,
      rotation: 0.42 + 0.20 * math.sin(theta),
      color: Color.lerp(
        VoiceRoomAuroraPalette.geminiViolet,
        VoiceRoomAuroraPalette.softRose,
        (math.sin(theta + 0.7) + 1.0) * 0.45,
      )!,
      opacity: 0.08 * intensity,
      blendMode: BlendMode.srcOver,
    );
  }

  /// 第 3 层：雕塑感液态丝绸光幕（外层漫反射光晕 + 内层高亮丝绸光脊）。
  ///
  /// 与单纯的模糊圆斑不同，双层丝绸光带会形成清晰的明暗折痕与流动波形，
  /// 在深黑曜石底色上呈现出接近 Gemini Live 的液态玻璃极光质感。
  void _drawSculptedSilkWaves(
    Canvas canvas,
    Size size,
    double theta,
    double energy,
  ) {
    final w = size.width;
    final h = size.height;
    final shortSide = math.min(w, h);
    final intensity = 0.36 + energy * 0.18;

    // 光幕 A：贯穿麦位背后并斜向舒展的主极光丝绸（蓝 -> 青 -> 紫 -> 绯紫）
    _drawSilkCurtain(
      canvas: canvas,
      size: size,
      yBase: h * 0.27,
      amplitude: h * (0.044 + energy * 0.015),
      outerThickness: shortSide * 0.26,
      coreThickness: shortSide * 0.075,
      theta: theta,
      phaseShift: 0.25,
      waveCycles: 1.05,
      tilt: h * (-0.055 + 0.030 * math.sin(theta)),
      outerBlur: 38,
      coreBlur: 17,
      outerColors: [
        VoiceRoomAuroraPalette.cobalt.withValues(alpha: 0.0),
        VoiceRoomAuroraPalette.cobalt.withValues(alpha: 0.30 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.32 * intensity),
        VoiceRoomAuroraPalette.prismMagenta.withValues(alpha: 0.20 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.0),
      ],
      coreColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.22 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.30 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.softRose.withValues(alpha: 0.14 * intensity),
        Colors.transparent,
      ],
      stops: const [0.0, 0.16, 0.42, 0.68, 0.86, 1.0],
    );

    // 光幕 B：横跨中景空白区的次级反相流光丝绸（让麦位与聊天区之间的暗场灵动呼吸）
    _drawSilkCurtain(
      canvas: canvas,
      size: size,
      yBase: h * 0.46,
      amplitude: h * (0.050 + energy * 0.015),
      outerThickness: shortSide * 0.24,
      coreThickness: shortSide * 0.064,
      theta: -theta,
      phaseShift: 2.15,
      waveCycles: 1.18,
      tilt: h * (0.068 + 0.026 * math.cos(theta)),
      outerBlur: 40,
      coreBlur: 18,
      outerColors: [
        VoiceRoomAuroraPalette.deepIndigo.withValues(alpha: 0.0),
        VoiceRoomAuroraPalette.prismMagenta.withValues(alpha: 0.19 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.25 * intensity),
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.28 * intensity),
        VoiceRoomAuroraPalette.aquaMint.withValues(alpha: 0.18 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.0),
      ],
      coreColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.prismMagenta.withValues(alpha: 0.14 * intensity),
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.24 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.aquaMint.withValues(alpha: 0.14 * intensity),
        Colors.transparent,
      ],
      stops: const [0.0, 0.20, 0.42, 0.64, 0.84, 1.0],
    );

    // 光幕 C：顶部极光折射穹顶（轻轻掠过顶部标题与房间信息之上）
    _drawSilkCurtain(
      canvas: canvas,
      size: size,
      yBase: h * 0.075,
      amplitude: h * 0.022,
      outerThickness: shortSide * 0.18,
      coreThickness: shortSide * 0.048,
      theta: theta * 2.0,
      phaseShift: 1.4,
      waveCycles: 1.25,
      tilt: h * 0.020 * math.cos(theta),
      outerBlur: 32,
      coreBlur: 14,
      outerColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.18 * intensity),
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.softRose.withValues(alpha: 0.14 * intensity),
        Colors.transparent,
      ],
      coreColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.18 * intensity),
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.22 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.20 * intensity),
        Colors.transparent,
        Colors.transparent,
      ],
      stops: const [0.0, 0.18, 0.42, 0.68, 0.88, 1.0],
    );
  }

  /// 第 4 层：底部 Gemini Live 地平线光浪。
  ///
  /// 精确停靠在底部 `ChatComposerBar` 上缘附近（`y ≈ 0.84 ~ 0.90`），
  /// 让蓝-青-紫极光波从输入栏上方与玻璃状态卡背后温柔漫溢而出。
  void _drawGeminiHorizonGlow(
    Canvas canvas,
    Size size,
    double theta,
    double energy,
  ) {
    final w = size.width;
    final h = size.height;
    final shortSide = math.min(w, h);
    final intensity = 0.34 + energy * 0.20;

    // 底部主光池（偏向输入栏上沿左右呼吸漂移）
    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.50 + 0.28 * math.sin(theta + 0.7)),
        h * 0.895,
      ),
      radius: shortSide * (0.76 + 0.06 * energy),
      scaleX: 1.85,
      scaleY: 0.46,
      rotation: 0.04 * math.cos(theta),
      color: Color.lerp(
        VoiceRoomAuroraPalette.aquaMint,
        VoiceRoomAuroraPalette.electricCyan,
        (math.sin(theta) + 1.0) * 0.45,
      )!,
      opacity: 0.22 * intensity,
      blendMode: BlendMode.srcOver,
    );

    // 底部次级薄荷反光峰
    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(
        w * (0.50 - 0.30 * math.cos(theta - 0.4)),
        h * 0.885,
      ),
      radius: shortSide * 0.52,
      scaleX: 1.65,
      scaleY: 0.36,
      rotation: -0.05 * math.sin(theta),
      color: VoiceRoomAuroraPalette.electricCyan,
      opacity: 0.18 * intensity,
      blendMode: BlendMode.srcOver,
    );

    // 底部轻柔地平线丝绸波浪
    _drawSilkCurtain(
      canvas: canvas,
      size: size,
      yBase: h * 0.858,
      amplitude: h * (0.015 + energy * 0.011),
      outerThickness: shortSide * 0.15,
      coreThickness: shortSide * 0.038,
      theta: theta * 2.0,
      phaseShift: 3.1,
      waveCycles: 1.45,
      tilt: h * 0.008 * math.sin(theta),
      outerBlur: 30,
      coreBlur: 14,
      outerColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.cobalt.withValues(alpha: 0.22 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.24 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.26 * intensity),
        VoiceRoomAuroraPalette.prismMagenta.withValues(alpha: 0.16 * intensity),
        Colors.transparent,
      ],
      coreColors: [
        Colors.transparent,
        VoiceRoomAuroraPalette.geminiBlue.withValues(alpha: 0.18 * intensity),
        VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.28 * intensity),
        VoiceRoomAuroraPalette.geminiViolet.withValues(alpha: 0.22 * intensity),
        VoiceRoomAuroraPalette.softRose.withValues(alpha: 0.12 * intensity),
        Colors.transparent,
      ],
      stops: const [0.0, 0.18, 0.42, 0.66, 0.86, 1.0],
    );
  }

  /// 第 5 层：亮色柔雾护目层，确保白色麦位卡与聊天记录高对比清晰可读。
  void _drawFlowingShadowTroughs(
    Canvas canvas,
    Rect rect,
    double theta,
    double energy,
  ) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFF5F7FA).withValues(alpha: 0.30),
            Colors.transparent,
            const Color(0xFFF5F7FA).withValues(alpha: 0.22),
            const Color(0xFFF5F7FA).withValues(alpha: 0.32 - energy * 0.04),
            const Color(0xFFF5F7FA).withValues(alpha: 0.14),
          ],
          stops: const [0.0, 0.22, 0.52, 0.74, 0.92],
        ).createShader(rect),
    );
  }

  /// 第 6 层：轻盈亮色边缘极光微晕。
  void _drawGeminiEdgeRim(
    Canvas canvas,
    Rect rect,
    double theta,
    double energy,
  ) {
    final w = rect.width;
    final h = rect.height;
    final shortSide = math.min(w, h);
    final auraAlpha = 0.12 + energy * 0.08;

    final topShift = math.sin(theta) * 0.28;
    final topGlowRect = Rect.fromLTWH(-w * 0.05, -24, w * 1.10, 56);
    canvas.drawOval(
      topGlowRect,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26)
        ..shader = LinearGradient(
          begin: Alignment(-1.0 + topShift, 0),
          end: Alignment(1.0 + topShift, 0),
          colors: [
            VoiceRoomAuroraPalette.aquaMint.withValues(alpha: auraAlpha * 0.85),
            VoiceRoomAuroraPalette.electricCyan.withValues(
              alpha: auraAlpha * 0.90,
            ),
            VoiceRoomAuroraPalette.geminiBlue.withValues(
              alpha: auraAlpha * 0.70,
            ),
            VoiceRoomAuroraPalette.softRose.withValues(alpha: auraAlpha * 0.65),
          ],
          stops: const [0.0, 0.34, 0.68, 1.0],
        ).createShader(topGlowRect),
    );

    final leftY = h * (0.34 + 0.18 * math.sin(theta - 0.5));
    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(-shortSide * 0.08, leftY),
      radius: shortSide * 0.38,
      scaleX: 0.42,
      scaleY: 1.85,
      rotation: 0.0,
      color: VoiceRoomAuroraPalette.aquaMint,
      opacity: auraAlpha * 0.70,
      blendMode: BlendMode.srcOver,
    );

    final rightY = h * (0.48 - 0.20 * math.cos(theta + 0.4));
    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(w + shortSide * 0.08, rightY),
      radius: shortSide * 0.40,
      scaleX: 0.42,
      scaleY: 1.90,
      rotation: 0.0,
      color: VoiceRoomAuroraPalette.electricCyan,
      opacity: auraAlpha * 0.72,
      blendMode: BlendMode.srcOver,
    );
  }

  void _drawGaussianPlume({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double scaleX,
    required double scaleY,
    required double rotation,
    required Color color,
    required double opacity,
    required BlendMode blendMode,
  }) {
    final alpha = opacity.clamp(0.0, 1.0);
    if (alpha <= 0.002 || radius <= 1.0) return;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scaleX, scaleY);

    final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
    final paint = Paint()
      ..blendMode = blendMode
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.64),
          color.withValues(alpha: alpha * 0.26),
          color.withValues(alpha: alpha * 0.06),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.26, 0.54, 0.80, 1.0],
      ).createShader(bounds);

    canvas.drawCircle(Offset.zero, radius, paint);
    canvas.restore();
  }

  void _drawSilkCurtain({
    required Canvas canvas,
    required Size size,
    required double yBase,
    required double amplitude,
    required double outerThickness,
    required double coreThickness,
    required double theta,
    required double phaseShift,
    required double waveCycles,
    required double tilt,
    required double outerBlur,
    required double coreBlur,
    required List<Color> outerColors,
    required List<Color> coreColors,
    required List<double> stops,
  }) {
    final w = size.width;
    final outerPath = _buildWaveBandPath(
      width: w,
      yBase: yBase,
      amplitude: amplitude,
      thickness: outerThickness,
      theta: theta,
      phaseShift: phaseShift,
      waveCycles: waveCycles,
      tilt: tilt,
      crestOffset: 0.0,
    );

    final gradShift = math.sin(theta + phaseShift) * 0.22;
    final shaderRect = Rect.fromLTWH(
      0,
      yBase - outerThickness * 1.6,
      w,
      outerThickness * 3.2,
    );

    // 外层漫反射光幕
    canvas.drawPath(
      outerPath,
      Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, outerBlur)
        ..shader = LinearGradient(
          begin: Alignment(-1.0 + gradShift, -0.18),
          end: Alignment(1.0 + gradShift, 0.18),
          colors: outerColors,
          stops: stops,
        ).createShader(shaderRect),
    );

    // 内层丝绸光脊
    final corePath = _buildWaveBandPath(
      width: w,
      yBase: yBase,
      amplitude: amplitude * 1.04,
      thickness: coreThickness,
      theta: theta,
      phaseShift: phaseShift + 0.12,
      waveCycles: waveCycles,
      tilt: tilt,
      crestOffset: -outerThickness * 0.14,
    );

    canvas.drawPath(
      corePath,
      Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, coreBlur)
        ..shader = LinearGradient(
          begin: Alignment(-1.0 + gradShift * 1.2, -0.1),
          end: Alignment(1.0 + gradShift * 1.2, 0.1),
          colors: coreColors,
          stops: stops,
        ).createShader(shaderRect),
    );
  }

  Path _buildWaveBandPath({
    required double width,
    required double yBase,
    required double amplitude,
    required double thickness,
    required double theta,
    required double phaseShift,
    required double waveCycles,
    required double tilt,
    required double crestOffset,
  }) {
    const segments = 24;
    final startX = -width * 0.16;
    final endX = width * 1.16;
    final spanX = endX - startX;

    final topPoints = <Offset>[];
    final bottomPoints = <Offset>[];

    for (var i = 0; i <= segments; i++) {
      final u = i / segments;
      final x = startX + spanX * u;
      final w1 = math.sin(u * _tau * waveCycles + theta + phaseShift);
      final w2 =
          0.46 *
          math.sin(u * _tau * (waveCycles * 1.75) - theta + phaseShift * 1.5);
      final centerY =
          yBase + crestOffset + tilt * (u - 0.5) + amplitude * (w1 + w2);

      // 中段舒展起伏、两端柔化收束，配合动态宽度呼吸形成丝绸褶皱。
      final envelope = 0.34 + 0.66 * math.sin(u * math.pi);
      final fold =
          0.74 + 0.34 * math.cos(u * _tau * 1.25 + theta * 1.0 + phaseShift);
      final halfH = thickness * 0.5 * envelope * fold;

      topPoints.add(Offset(x, centerY - halfH));
      bottomPoints.add(Offset(x, centerY + halfH));
    }

    final path = Path()..moveTo(topPoints.first.dx, topPoints.first.dy);
    for (var i = 0; i < topPoints.length - 1; i++) {
      final p0 = topPoints[i];
      final p1 = topPoints[i + 1];
      final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(topPoints.last.dx, topPoints.last.dy);
    path.lineTo(bottomPoints.last.dx, bottomPoints.last.dy);
    for (var i = bottomPoints.length - 1; i > 0; i--) {
      final p0 = bottomPoints[i];
      final p1 = bottomPoints[i - 1];
      final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant VoiceRoomAuroraPainter oldDelegate) {
    return oldDelegate.phaseListenable != phaseListenable ||
        oldDelegate.energyListenable != energyListenable;
  }
}
