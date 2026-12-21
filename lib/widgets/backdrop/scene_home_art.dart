import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';

/// 首页双屏背景入口（Apple HIG 扁平化系统分组灰底）：
/// - 精选大厅与心愿匹配统一采用纯平中性系统分组背景（`#F2F2F7`），
///   彻底移除渐变底面、径向光晕、极光云幕与装饰线条，让纯白平面卡片建立清晰轻盈的层次；
/// - 保留 [GameBackdropMotion] 驱动接口以兼容双屏切换与手势状态同步。
void drawHomeScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  if (size.isEmpty) return;

  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = const Color(0xFFF2F2F7),
  );
}
