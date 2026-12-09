import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/account/avatar_image.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';

/// 打开头像裁切器，与 PC `AvatarCropEditor` 保持一致的缩放、拖拽、旋转和三尺寸预览体验。
Future<PendingAvatarUpload?> showAvatarCropEditor(
  BuildContext context, {
  required AvatarImageSource initialSource,
  required Future<AvatarImageSource?> Function() onChooseAnother,
}) {
  return pushScreen<PendingAvatarUpload>(
    context,
    AvatarCropScreen(
      initialSource: initialSource,
      onChooseAnother: onChooseAnother,
    ),
  );
}

class AvatarCropScreen extends StatefulWidget {
  const AvatarCropScreen({
    super.key,
    required this.initialSource,
    required this.onChooseAnother,
  });

  final AvatarImageSource initialSource;
  final Future<AvatarImageSource?> Function() onChooseAnother;

  @override
  State<AvatarCropScreen> createState() => _AvatarCropScreenState();
}

class _AvatarCropScreenState extends State<AvatarCropScreen> {
  late AvatarImageSource _source = widget.initialSource;
  AvatarCropTransform _crop = const AvatarCropTransform();
  bool _processing = false;
  bool _reselecting = false;
  String? _error;

  double _gestureStartZoom = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocalPoint = Offset.zero;

  double get _maxZoom => resolveAvatarMaxZoom(_source.width, _source.height);

  AvatarCropLayout _layoutFor(AvatarCropTransform transform) =>
      resolveAvatarCropLayout(
        sourceWidth: _source.width,
        sourceHeight: _source.height,
        zoom: transform.zoom,
        rotation: transform.rotation,
      );

  void _updateZoom(double nextZoom) {
    final clampedZoom = nextZoom.clamp(1.0, _maxZoom);
    final nextLayout = resolveAvatarCropLayout(
      sourceWidth: _source.width,
      sourceHeight: _source.height,
      zoom: clampedZoom,
      rotation: _crop.rotation,
    );
    final clampedOffset = clampAvatarCropOffset(
      Offset(_crop.offsetX, _crop.offsetY),
      nextLayout,
    );
    setState(() {
      _crop = _crop.copyWith(
        zoom: clampedZoom,
        offsetX: clampedOffset.dx,
        offsetY: clampedOffset.dy,
      );
    });
  }

  void _rotate() {
    setState(() {
      _crop = AvatarCropTransform(
        zoom: 1.0,
        offsetX: 0.0,
        offsetY: 0.0,
        rotation: normalizeAvatarRotation(_crop.rotation + 90),
      );
    });
  }

  void _handleScaleStart(ScaleStartDetails details) {
    if (_processing) return;
    _gestureStartZoom = _crop.zoom;
    _gestureStartOffset = Offset(_crop.offsetX, _crop.offsetY);
    _gestureStartFocalPoint = details.localFocalPoint;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details, double displaySize) {
    if (_processing) return;
    final nextZoom = (_gestureStartZoom * details.scale).clamp(1.0, _maxZoom);
    final nextLayout = resolveAvatarCropLayout(
      sourceWidth: _source.width,
      sourceHeight: _source.height,
      zoom: nextZoom,
      rotation: _crop.rotation,
    );
    final delta = details.localFocalPoint - _gestureStartFocalPoint;
    final rawOffset = Offset(
      _gestureStartOffset.dx +
          resolveAvatarCropPointerDelta(delta.dx, displaySize),
      _gestureStartOffset.dy +
          resolveAvatarCropPointerDelta(delta.dy, displaySize),
    );
    final clamped = clampAvatarCropOffset(rawOffset, nextLayout);
    setState(() {
      _crop = _crop.copyWith(
        zoom: nextZoom,
        offsetX: clamped.dx,
        offsetY: clamped.dy,
      );
    });
  }

  Future<void> _chooseAnother() async {
    if (_processing || _reselecting) return;
    setState(() {
      _reselecting = true;
      _error = null;
    });
    try {
      final next = await widget.onChooseAnother();
      if (!mounted || next == null) return;
      setState(() {
        _source = next;
        _crop = const AvatarCropTransform();
        _error = null;
      });
    } on AvatarImageValidationException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = '头像图片无法读取，请重新选择');
    } finally {
      if (mounted) setState(() => _reselecting = false);
    }
  }

  Future<void> _apply() async {
    if (_processing || _reselecting) return;
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final upload = await createNormalizedAvatarUpload(_source, _crop);
      if (!mounted) return;
      Navigator.pop(context, upload);
    } on AvatarImageValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = '头像处理失败，请重新选择图片';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layoutFor(_crop);
    final maxZoom = _maxZoom;
    final busy = _processing || _reselecting;

    return PopScope(
      canPop: !_processing,
      child: DetailScaffold(
        title: '调整头像',
        subtitle: '拖动照片调整位置，也可以使用下方工具缩放或旋转',
        scene: BackdropScene.profile,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stageSize = math.min(constraints.maxWidth, 288.0);
                      return Center(
                        child: Semantics(
                          label: '头像裁切区域，可拖动或双指缩放调整位置',
                          child: GestureDetector(
                            onScaleStart: _handleScaleStart,
                            onScaleUpdate: (details) =>
                                _handleScaleUpdate(details, stageSize),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: stageSize,
                                height: stageSize,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _CropImageViewport(
                                      source: _source,
                                      crop: _crop,
                                      layout: layout,
                                      size: stageSize,
                                    ),
                                    const IgnorePointer(
                                      child: CustomPaint(
                                        painter: _AvatarCropOverlayPainter(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _CropToolbar(
                    zoom: _crop.zoom,
                    maxZoom: maxZoom,
                    disabled: busy,
                    onZoomOut: () => _updateZoom(_crop.zoom - 0.1),
                    onZoomIn: () => _updateZoom(_crop.zoom + 0.1),
                    onZoomChanged: _updateZoom,
                    onRotate: _rotate,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '头像预览',
                              style: TextStyle(
                                color: OriginColors.text,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              '查看头像在不同展示尺寸下的效果',
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: busy ? null : _chooseAnother,
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 16,
                        ),
                        label: Text(_reselecting ? '读取中…' : '重新选择'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final size in avatarPreviewSizes) ...[
                        Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: TwitchDiscoveryColors.pillBorder,
                                ),
                              ),
                              child: ClipOval(
                                child: _CropImageViewport(
                                  source: _source,
                                  crop: _crop,
                                  layout: layout,
                                  size: size,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${size.toInt()}px',
                              style: const TextStyle(
                                color: OriginColors.muted,
                                fontSize: 11,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 16),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              TwitchNoticeBanner(
                message: _error!,
                tone: OriginColors.danger,
                icon: Icons.error_outline_rounded,
              ),
            ],
          ],
        ),
        bottom: TwitchBottomActionBar(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _processing ? null : () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: _processing ? '正在处理…' : '应用头像',
                  icon: Icons.check_rounded,
                  onPressed: busy ? null : _apply,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropImageViewport extends StatelessWidget {
  const _CropImageViewport({
    required this.source,
    required this.crop,
    required this.layout,
    required this.size,
  });

  final AvatarImageSource source;
  final AvatarCropTransform crop;
  final AvatarCropLayout layout;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scale = size / avatarCropViewportSize;
    final drawWidth = source.width * layout.baseScale * crop.zoom * scale;
    final drawHeight = source.height * layout.baseScale * crop.zoom * scale;
    return ClipRect(
      child: ColoredBox(
        color: OriginColors.bgDeep,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Transform.translate(
                offset: Offset(crop.offsetX * scale, crop.offsetY * scale),
                child: Transform.rotate(
                  angle: crop.rotation * math.pi / 180,
                  child: OverflowBox(
                    minWidth: drawWidth,
                    maxWidth: drawWidth,
                    minHeight: drawHeight,
                    maxHeight: drawHeight,
                    child: Image.memory(
                      source.bytes,
                      width: drawWidth,
                      height: drawHeight,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropToolbar extends StatelessWidget {
  const _CropToolbar({
    required this.zoom,
    required this.maxZoom,
    required this.disabled,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onZoomChanged,
    required this.onRotate,
  });

  final double zoom;
  final double maxZoom;
  final bool disabled;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onRotate;

  @override
  Widget build(BuildContext context) {
    final canZoom = !disabled && maxZoom > 1.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.pillBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '缩小',
            onPressed: !canZoom || zoom <= 1.0 ? null : onZoomOut,
            icon: const Icon(Icons.zoom_out_rounded, size: 19),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              ),
              child: Slider(
                value: zoom.clamp(1.0, math.max(1.0, maxZoom)),
                min: 1.0,
                max: math.max(1.0001, maxZoom),
                onChanged: canZoom ? onZoomChanged : null,
              ),
            ),
          ),
          IconButton(
            tooltip: '放大',
            onPressed: !canZoom || zoom >= maxZoom ? null : onZoomIn,
            icon: const Icon(Icons.zoom_in_rounded, size: 19),
            visualDensity: VisualDensity.compact,
          ),
          TextButton.icon(
            onPressed: disabled ? null : onRotate,
            icon: const Icon(Icons.rotate_right_rounded, size: 16),
            label: const Text('旋转'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarCropOverlayPainter extends CustomPainter {
  const _AvatarCropOverlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2;

    final shadePath = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawPath(shadePath, Paint()..color = const Color(0x9905080D));

    canvas.drawCircle(
      center,
      radius - 0.75,
      Paint()
        ..color = Colors.white.withValues(alpha: .72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: .22)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      guidePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      guidePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
