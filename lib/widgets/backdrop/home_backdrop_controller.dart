import 'package:flutter/material.dart';

/// 首页双屏与「心愿匹配」流光背景之间的轻量状态桥接器。
///
/// 由 `HomeScreen` 持有并透传给 `AppBackdrop` / `GameVectorBackdrop`：
/// - 精选大厅与心愿匹配之间的实时手势拖拽与切屏过渡；
/// - 心愿匹配选中心愿词时的光谱色温平滑渐变、3D 轮播环绕偏转与翻牌柔光呼吸。
///
/// 更新仅通知画布重绘，不触发 `HomeScreen` Widget 树重建。
class HomeBackdropController extends ChangeNotifier {
  double _stageMorph = 0.0;
  double _verticalDragTension = 0.0;
  bool _hasLiveStage = false;
  double _wishCarouselDrift = 0.0;
  Color _wishPrimaryColor = const Color(0xFFFF5C9A);
  Color _wishSecondaryColor = const Color(0xFF9146FF);
  int _wishPulseToken = 0;

  double get stageMorph => _stageMorph;
  double get verticalDragTension => _verticalDragTension;
  bool get hasLiveStage => _hasLiveStage;
  double get wishCarouselDrift => _wishCarouselDrift;
  Color get wishPrimaryColor => _wishPrimaryColor;
  Color get wishSecondaryColor => _wishSecondaryColor;
  int get wishPulseToken => _wishPulseToken;

  /// 由双屏容器实时上报当前屏幕过渡进度与拖拽张力。
  void updateStageTransition({
    required double morph,
    required double dragTension,
  }) {
    final nextMorph = morph.clamp(0.0, 1.0);
    final nextTension = dragTension.clamp(-1.0, 1.0);
    if (_hasLiveStage &&
        (nextMorph - _stageMorph).abs() < 0.001 &&
        (nextTension - _verticalDragTension).abs() < 0.001) {
      return;
    }
    _hasLiveStage = true;
    _stageMorph = nextMorph;
    _verticalDragTension = nextTension;
    notifyListeners();
  }

  /// 由心愿匹配 3D 焦点轮播上报连续环绕角度，驱动背景环幕光环同步旋转。
  void updateWishCarouselDrift(double drift) {
    final next = drift.clamp(-1.6, 1.6);
    if ((next - _wishCarouselDrift).abs() < 0.002) return;
    _wishCarouselDrift = next;
    notifyListeners();
  }

  /// 由心愿匹配切换心愿词或点击「重新匹配」时同步光谱色板并触发柔和呼吸光涌。
  void updateWishTheme({
    required Color primary,
    required Color secondary,
    bool pulse = false,
  }) {
    final colorChanged =
        primary != _wishPrimaryColor || secondary != _wishSecondaryColor;
    if (!colorChanged && !pulse) return;
    _wishPrimaryColor = primary;
    _wishSecondaryColor = secondary;
    if (pulse) {
      _wishPulseToken += 1;
    }
    notifyListeners();
  }
}
