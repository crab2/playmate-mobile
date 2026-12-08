import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'scene_find_art.dart';
import 'scene_home_art.dart';
import 'scene_orders_art.dart';
import 'scene_profile_art.dart';

/// Dispatches vector gaming artwork painting for each [BackdropScene].
class GameBackdropPainter extends CustomPainter {
  GameBackdropPainter({
    required this.scene,
    required this.motion,
    required this.themeAccent,
  }) : super(repaint: motion);

  final BackdropScene scene;
  final GameBackdropMotion motion;
  final Color themeAccent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (scene) {
      case BackdropScene.home:
        drawHomeScene(canvas, size, motion);
      case BackdropScene.find:
        drawFindScene(canvas, size, motion);
      case BackdropScene.orders:
        drawOrdersScene(canvas, size, motion);
      case BackdropScene.profile:
        drawProfileScene(canvas, size, motion);
      case BackdropScene.general:
        drawGeneralScene(canvas, size, motion, accent: themeAccent);
    }
  }

  @override
  bool shouldRepaint(covariant GameBackdropPainter oldDelegate) {
    return oldDelegate.scene != scene ||
        oldDelegate.motion != motion ||
        oldDelegate.themeAccent != themeAccent;
  }
}
