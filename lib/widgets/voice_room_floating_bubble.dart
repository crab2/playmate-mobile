import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../screens/voice_room_screen.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';
import 'voice_room_aurora_backdrop.dart';

const Key voiceRoomFloatingBubbleKey = Key('voice-room-floating-bubble');
const Key voiceRoomFloatingSpinnerKey = Key('voice-room-floating-spinner');

/// 全局语音房悬浮球宿主，挂载在 [MaterialApp.builder] 之上，使最小化后的旋转圆形浮球
/// 在订单详情、首页、找陪玩、个人中心等任意页面都保持可见，并记住用户拖动后的停靠边缘。
class VoiceRoomFloatingOverlay extends StatefulWidget {
  const VoiceRoomFloatingOverlay({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  static bool hasHost(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_VoiceRoomFloatingHostScope>() !=
        null;
  }

  @override
  State<VoiceRoomFloatingOverlay> createState() =>
      _VoiceRoomFloatingOverlayState();
}

class _VoiceRoomFloatingOverlayState extends State<VoiceRoomFloatingOverlay> {
  String? _trackedSessionId;
  bool _dockedRight = true;
  double _verticalRatio = 0.70;

  void _syncSessionDock(VoiceRoomSession? session) {
    final nextId = session?.id;
    if (nextId == _trackedSessionId) return;
    _trackedSessionId = nextId;
    if (nextId == null) {
      _dockedRight = true;
      _verticalRatio = 0.70;
    }
  }

  void _handleOpen(ClubState state) {
    if (!state.hasMinimizedVoiceBubble) return;
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return;
    state.expandVoiceRoom();
    final theme = state.workspace == UserWorkspace.companion
        ? OriginTheme.companion()
        : OriginTheme.dark();
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Theme(data: theme, child: const VoiceRoomScreen()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.maybeOf(context);
    final session = state?.activeVoiceRoom;
    _syncSessionDock(session);
    final showBubble = state != null && state.hasMinimizedVoiceBubble;

    return _VoiceRoomFloatingHostScope(
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (showBubble)
            VoiceRoomFloatingBubbleLayer(
              animate: Theme.of(context).platform != TargetPlatform.iOS,
              initialDockedRight: _dockedRight,
              initialVerticalRatio: _verticalRatio,
              onDockChanged: (dockedRight, verticalRatio) {
                _dockedRight = dockedRight;
                _verticalRatio = verticalRatio;
              },
              onOpen: () => _handleOpen(state),
            ),
        ],
      ),
    );
  }
}

class _VoiceRoomFloatingHostScope extends InheritedWidget {
  const _VoiceRoomFloatingHostScope({required super.child});

  @override
  bool updateShouldNotify(covariant _VoiceRoomFloatingHostScope oldWidget) =>
      false;
}

/// 最小化后的旋转圆形语音房悬浮球层。
///
/// - 图标持续平滑旋转，直观反馈语音房正在后台保持通话；
/// - 支持手指任意拖动，松手后自动吸附到最近的左侧或右侧边缘；
/// - 点击圆形图标即可重新打开语音房。
class VoiceRoomFloatingBubbleLayer extends StatefulWidget {
  const VoiceRoomFloatingBubbleLayer({
    super.key,
    required this.onOpen,
    this.initialDockedRight = true,
    this.initialVerticalRatio = 0.70,
    this.onDockChanged,
    this.animate = true,
  });

  static const double bubbleSize = 60.0;
  static const double edgeMargin = 10.0;

  final VoidCallback onOpen;
  final bool initialDockedRight;
  final double initialVerticalRatio;
  final void Function(bool dockedRight, double verticalRatio)? onDockChanged;
  final bool animate;

  @override
  State<VoiceRoomFloatingBubbleLayer> createState() =>
      _VoiceRoomFloatingBubbleLayerState();
}

class _VoiceRoomFloatingBubbleLayerState
    extends State<VoiceRoomFloatingBubbleLayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _spinController;
  late final AnimationController _snapController;
  late final CurvedAnimation _snapCurve;

  late bool _dockedRight;
  late double _verticalRatio;

  bool _dragging = false;
  bool _snapping = false;
  Offset _dragPosition = Offset.zero;
  Offset _snapFrom = Offset.zero;
  Offset _snapTo = Offset.zero;

  bool _appResumed = true;
  bool _disableAnimations = false;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dockedRight = widget.initialDockedRight;
    _verticalRatio = widget.initialVerticalRatio.clamp(0.0, 1.0);

    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _snapController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _snapping = false);
          }
        });
    _snapCurve = CurvedAnimation(
      parent: _snapController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.of(context);
    _syncSpinPlayback();
  }

  @override
  void didUpdateWidget(covariant VoiceRoomFloatingBubbleLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncSpinPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncSpinPlayback();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _snapCurve.dispose();
    _snapController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  void _syncSpinPlayback() {
    final shouldSpin =
        widget.animate && !_disableAnimations && _tickerEnabled && _appResumed;
    if (shouldSpin) {
      if (!_spinController.isAnimating) {
        _spinController.repeat();
      }
    } else {
      if (_spinController.isAnimating) {
        _spinController.stop(canceled: false);
      }
    }
  }

  _BubbleBounds _computeBounds(Size size, EdgeInsets safePadding) {
    final frameWidth = size.width > 600 ? 560.0 : size.width;
    final frameLeft = (size.width - frameWidth) / 2;
    final frameRight = frameLeft + frameWidth;
    final leftSnapX = frameLeft + VoiceRoomFloatingBubbleLayer.edgeMargin;
    final rightSnapX = math.max(
      leftSnapX,
      frameRight -
          VoiceRoomFloatingBubbleLayer.edgeMargin -
          VoiceRoomFloatingBubbleLayer.bubbleSize,
    );
    final minY = safePadding.top + 16.0;
    final maxY = math.max(
      minY,
      size.height -
          safePadding.bottom -
          16.0 -
          VoiceRoomFloatingBubbleLayer.bubbleSize,
    );
    return _BubbleBounds(
      frameLeft: frameLeft,
      frameRight: frameRight,
      leftSnapX: leftSnapX,
      rightSnapX: rightSnapX,
      midX: frameLeft + frameWidth / 2,
      minY: minY,
      maxY: maxY,
    );
  }

  Offset _dockedOffset(_BubbleBounds bounds) {
    final x = _dockedRight ? bounds.rightSnapX : bounds.leftSnapX;
    final y = (bounds.minY + bounds.yRange * _verticalRatio).clamp(
      bounds.minY,
      bounds.maxY,
    );
    return Offset(x, y);
  }

  Offset _currentOffset(_BubbleBounds bounds) {
    if (_dragging) return _dragPosition;
    if (_snapping) {
      return Offset.lerp(_snapFrom, _snapTo, _snapCurve.value) ?? _snapTo;
    }
    return _dockedOffset(bounds);
  }

  void _handlePanStart(_BubbleBounds bounds) {
    final current = _currentOffset(bounds);
    _snapController.stop();
    setState(() {
      _snapping = false;
      _dragging = true;
      _dragPosition = current;
    });
  }

  void _handlePanUpdate(DragUpdateDetails details, _BubbleBounds bounds) {
    if (!_dragging) return;
    final minDragX = bounds.frameLeft + 4.0;
    final maxDragX = math.max(
      minDragX,
      bounds.frameRight - 4.0 - VoiceRoomFloatingBubbleLayer.bubbleSize,
    );
    final nextX = (_dragPosition.dx + details.delta.dx).clamp(
      minDragX,
      maxDragX,
    );
    final nextY = (_dragPosition.dy + details.delta.dy).clamp(
      bounds.minY,
      bounds.maxY,
    );
    setState(() {
      _dragPosition = Offset(nextX, nextY);
    });
  }

  void _handlePanFinish(_BubbleBounds bounds) {
    if (!_dragging) return;
    final bubbleCenterX =
        _dragPosition.dx + VoiceRoomFloatingBubbleLayer.bubbleSize / 2;
    final snapRight = bubbleCenterX >= bounds.midX;
    final targetX = snapRight ? bounds.rightSnapX : bounds.leftSnapX;
    final targetY = _dragPosition.dy.clamp(bounds.minY, bounds.maxY);
    final target = Offset(targetX, targetY);
    final nextRatio = bounds.yRange <= 0
        ? _verticalRatio
        : ((targetY - bounds.minY) / bounds.yRange).clamp(0.0, 1.0);

    _dockedRight = snapRight;
    _verticalRatio = nextRatio;
    widget.onDockChanged?.call(_dockedRight, _verticalRatio);
    HapticFeedback.selectionClick();

    if (_disableAnimations || (target - _dragPosition).distance < 0.5) {
      setState(() {
        _dragging = false;
        _snapping = false;
      });
      return;
    }

    _snapFrom = _dragPosition;
    _snapTo = target;
    setState(() {
      _dragging = false;
      _snapping = true;
    });
    _snapController.forward(from: 0.0);
  }

  String _resolveAvatarUrl(ClubState state, VoiceRoomSession session) {
    if (session.companionAvatarUrl.isNotEmpty) {
      return session.companionAvatarUrl;
    }
    final members = state.activeOrderRoom?.members ?? const [];
    for (final member in members) {
      if (member.role == '陪玩' && member.avatarUrl.isNotEmpty) {
        return member.avatarUrl;
      }
    }
    final selfId = state.currentUser?.id ?? '';
    for (final member in members) {
      if (member.userId != selfId && member.avatarUrl.isNotEmpty) {
        return member.avatarUrl;
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final session = state.activeVoiceRoom;
    if (session == null || !state.hasMinimizedVoiceBubble) {
      return const SizedBox.shrink();
    }

    final safePadding = MediaQuery.paddingOf(context);
    final avatarUrl = _resolveAvatarUrl(state, session);
    final avatarAsset = session.companionAvatarAsset;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = _computeBounds(constraints.biggest, safePadding);
        return AnimatedBuilder(
          animation: _snapController,
          builder: (context, child) {
            final offset = _currentOffset(bounds);
            return Stack(
              children: [
                Positioned(
                  left: offset.dx,
                  top: offset.dy,
                  width: VoiceRoomFloatingBubbleLayer.bubbleSize,
                  height: VoiceRoomFloatingBubbleLayer.bubbleSize,
                  child: GestureDetector(
                    key: voiceRoomFloatingBubbleKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onOpen,
                    onPanStart: (_) => _handlePanStart(bounds),
                    onPanUpdate: (details) => _handlePanUpdate(details, bounds),
                    onPanEnd: (_) => _handlePanFinish(bounds),
                    onPanCancel: () => _handlePanFinish(bounds),
                    child: child,
                  ),
                ),
              ],
            );
          },
          child: _FloatingVoiceDisc(
            spin: _spinController,
            dragging: _dragging,
            companionName: session.companionName,
            avatarUrl: avatarUrl,
            avatarAsset: avatarAsset,
            voiceOnline: state.isVoiceOnline,
            microphoneMuted: state.voiceMicrophoneMuted,
          ),
        );
      },
    );
  }
}

class _BubbleBounds {
  const _BubbleBounds({
    required this.frameLeft,
    required this.frameRight,
    required this.leftSnapX,
    required this.rightSnapX,
    required this.midX,
    required this.minY,
    required this.maxY,
  });

  final double frameLeft;
  final double frameRight;
  final double leftSnapX;
  final double rightSnapX;
  final double midX;
  final double minY;
  final double maxY;

  double get yRange => math.max(0.0, maxY - minY);
}

class _FloatingVoiceDisc extends StatelessWidget {
  const _FloatingVoiceDisc({
    required this.spin,
    required this.dragging,
    required this.companionName,
    required this.avatarUrl,
    required this.avatarAsset,
    required this.voiceOnline,
    required this.microphoneMuted,
  });

  final Animation<double> spin;
  final bool dragging;
  final String companionName;
  final String avatarUrl;
  final String avatarAsset;
  final bool voiceOnline;
  final bool microphoneMuted;

  @override
  Widget build(BuildContext context) {
    final badgeColor = !voiceOnline
        ? OriginColors.warning
        : microphoneMuted
        ? OriginColors.danger
        : TwitchDiscoveryColors.supportMint;
    final badgeIcon = !voiceOnline
        ? Icons.sync_rounded
        : microphoneMuted
        ? Icons.mic_off_rounded
        : Icons.graphic_eq_rounded;
    final badgeIconColor = microphoneMuted && voiceOnline
        ? Colors.white
        : OriginColors.bgDeep;
    final hasAvatar = avatarUrl.isNotEmpty || avatarAsset.isNotEmpty;
    final semanticLabel = companionName.isEmpty
        ? '语音房已最小化，点击返回语音房'
        : '$companionName 语音房已最小化，点击返回语音房';

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedScale(
          scale: dragging ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0E1324),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.52),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: badgeColor.withValues(
                          alpha: dragging ? 0.36 : 0.24,
                        ),
                        blurRadius: dragging ? 18 : 14,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RotationTransition(
                        turns: spin,
                        child: CustomPaint(
                          painter: _AuroraRingPainter(
                            primaryAccent: badgeColor,
                            muted: microphoneMuted || !voiceOnline,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(5),
                        child: RotationTransition(
                          key: voiceRoomFloatingSpinnerKey,
                          turns: spin,
                          child: ClipOval(
                            child: hasAvatar
                                ? OriginMedia(
                                    url: avatarUrl,
                                    asset: avatarAsset,
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                    placeholderIcon: Icons.headset_mic_rounded,
                                  )
                                : _FallbackVoiceDiscArt(accent: badgeColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badgeColor,
                    border: Border.all(
                      color: OriginColors.bgDeep,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: badgeColor.withValues(alpha: 0.45),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Icon(badgeIcon, size: 11, color: badgeIconColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackVoiceDiscArt extends StatelessWidget {
  const _FallbackVoiceDiscArt({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.35),
          radius: 1.0,
          colors: [
            VoiceRoomAuroraPalette.deepIndigo.withValues(alpha: 0.92),
            const Color(0xFF12182C),
            const Color(0xFF0A0D1A),
          ],
        ),
      ),
      child: Center(
        child: Icon(Icons.headset_mic_rounded, size: 22, color: accent),
      ),
    );
  }
}

class _AuroraRingPainter extends CustomPainter {
  const _AuroraRingPainter({
    required this.primaryAccent,
    required this.muted,
  });

  final Color primaryAccent;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - 3.0) / 2;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = Colors.white.withValues(alpha: 0.12);
    canvas.drawCircle(center, radius, trackPaint);

    final sweepColors = muted
        ? <Color>[
            primaryAccent.withValues(alpha: 0.04),
            primaryAccent.withValues(alpha: 0.45),
            primaryAccent.withValues(alpha: 0.92),
          ]
        : <Color>[
            VoiceRoomAuroraPalette.electricCyan.withValues(alpha: 0.05),
            VoiceRoomAuroraPalette.electricCyan,
            VoiceRoomAuroraPalette.geminiViolet,
            OriginColors.signal,
          ];

    const sweepAngle = math.pi * 1.65;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: sweepAngle,
        tileMode: TileMode.clamp,
        colors: sweepColors,
      ).createShader(rect);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      0.0,
      sweepAngle,
      false,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraRingPainter oldDelegate) {
    return oldDelegate.primaryAccent != primaryAccent ||
        oldDelegate.muted != muted;
  }
}
