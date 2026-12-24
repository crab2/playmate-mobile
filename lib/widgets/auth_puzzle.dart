import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_state.dart';
import '../core/api/api_error.dart';

Future<T> runWithAuthPuzzle<T>(
  BuildContext context,
  Future<T> Function(ClubState, String?) action,
) async {
  final state = ClubScope.of(context);
  try {
    return await action(state, null);
  } on AuthPuzzleRequired catch (e) {
    if (!context.mounted) rethrow;
    final proof = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _Puzzle(state, e.question),
    );
    if (!context.mounted || proof == null) {
      throw const ApiError('已取消验证', kind: ApiErrorKind.business);
    }
    return action(state, proof);
  }
}

class _Puzzle extends StatefulWidget {
  const _Puzzle(this.club, this.question);
  final ClubState club;
  final Map<String, dynamic> question;
  @override
  State<_Puzzle> createState() => _PuzzleState();
}

class _PuzzleState extends State<_Puzzle> {
  late Map<String, dynamic> q;
  Uint8List? bg, piece;
  double ratio = 0, dx = 0;
  bool busy = false;
  String? error;
  int? pointer;
  int start = 0;
  Offset origin = Offset.zero;
  final points = <Map<String, dynamic>>[];
  @override
  void initState() {
    super.initState();
    install(widget.question);
  }

  void install(Map<String, dynamic> v) {
    q = v;
    bg = null;
    piece = null;
    dx = 0;
    pointer = null;
    points.clear();
    try {
      Uint8List image(String key) {
        final s = q[key];
        if (s is! String ||
            s.length > 1200000 ||
            !RegExp(r'^data:image/(png|jpeg|jpg);base64,').hasMatch(s)) {
          throw const FormatException();
        }
        return base64Decode(s.substring(s.indexOf(',') + 1));
      }

      final w = q['backgroundImageWidth'], p = q['templateImageWidth'];
      if (w is! int ||
          p is! int ||
          p <= 0 ||
          p >= w ||
          !RegExp(r'^[a-f0-9]{32}$').hasMatch('${q['challengeId']}')) {
        throw const FormatException();
      }
      ratio = p / w;
      bg = image('backgroundImage');
      piece = image('templateImage');
    } catch (_) {
      error = '验证图像无效，请关闭后重试';
      bg = null;
    }
  }

  void record(PointerEvent e, String type) {
    points.add({
      'x': (e.position.dx - origin.dx).round(),
      'y': (e.position.dy - origin.dy).round(),
      'type': type,
      't': DateTime.now().millisecondsSinceEpoch - start,
    });
  }

  Future<void> send([Map<String, dynamic>? track]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final proof = await widget.club.checkAuthPuzzle({
        'challengeId': q['challengeId'],
        'refresh': track == null,
        'track': ?track,
      });
      if (mounted && track != null) Navigator.pop(context, proof);
    } on AuthPuzzleRequired catch (e) {
      if (mounted) {
        setState(() {
          error = track == null ? null : '验证未通过，请再试一次';
          install(e.question);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          bg = null;
          error = '验证已中断，请关闭后重试';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('拖动滑块完成拼图'),
    content: SizedBox(
      width: 300,
      child: LayoutBuilder(
        builder: (ctx, c) {
          final w = c.maxWidth.clamp(0.0, 320.0).toDouble(),
              h = w / 2,
              p = w * ratio;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bg != null && piece != null && w >= 150) ...[
                SizedBox(
                  width: w,
                  height: h,
                  child: Stack(
                    children: [
                      Image.memory(bg!, width: w, height: h, fit: BoxFit.fill),
                      Positioned(
                        left: dx,
                        child: Image.memory(
                          piece!,
                          width: p,
                          height: h,
                          fit: BoxFit.fill,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: w,
                  height: 46,
                  child: Stack(
                    children: [
                      const Center(child: Text('向右拖动')),
                      Positioned(
                        left: dx,
                        child: Listener(
                          onPointerDown: (e) {
                            if (busy || pointer != null) return;
                            pointer = e.pointer;
                            origin = e.position;
                            start = DateTime.now().millisecondsSinceEpoch;
                            points.clear();
                            record(e, 'down');
                          },
                          onPointerMove: (e) {
                            if (e.pointer != pointer) return;
                            record(e, 'move');
                            setState(
                              () => dx = (e.position.dx - origin.dx)
                                  .clamp(0, w - p)
                                  .toDouble(),
                            );
                          },
                          onPointerCancel: (e) {
                            if (e.pointer == pointer) {
                              setState(() {
                                pointer = null;
                                dx = 0;
                              });
                            }
                          },
                          onPointerUp: (e) {
                            if (e.pointer != pointer) return;
                            pointer = null;
                            record(e, 'up');
                            send({
                              'bgImageWidth': w.round(),
                              'bgImageHeight': h.round(),
                              'templateImageWidth': p.round(),
                              'templateImageHeight': h.round(),
                              'startTime': start,
                              'stopTime': DateTime.now().millisecondsSinceEpoch,
                              'trackList': List.of(points),
                            });
                          },
                          child: Container(
                            width: p,
                            height: 46,
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: const Icon(Icons.chevron_right),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (error != null) Text(error!),
              if (busy) const LinearProgressIndicator(),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      if (bg != null)
        TextButton(
          onPressed: busy ? null : () => send(),
          child: const Text('换一张'),
        ),
    ],
  );
}
