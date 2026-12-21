import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/theme.dart';

/// 订单各阶段统一的亮色语义色板（单一事实来源）。
///
/// 与 [OriginColors] 亮色活力电竞体系保持一致：
/// - 玩家端主操作按钮（去支付 / 验收 / 结束服务 / 评价）保持活力青柠 `#C8F53B` + 深炭字 `#111827`；
/// - 实时订单房入口统一使用清透薄荷青柔底（`#E6F7F5` / `#0F766E` / `#99F6E4`）；
/// - 卡片与徽章统一使用经过校准的 `*Soft` 柔底 + `*Border` 细描边，避免深色低透明叠加导致发脏发灰。
class OrderStatusPalette {
  const OrderStatusPalette({
    required this.fg,
    required this.dot,
    required this.bg,
    required this.border,
    required this.heroTop,
    required this.cardTint,
    required this.stepCompleted,
  });

  /// 状态文字、图标、时间线激活环颜色（均满足亮底高对比度）。
  final Color fg;

  /// 状态圆点指示色。
  final Color dot;

  /// 状态胶囊浅色柔底。
  final Color bg;

  /// 状态胶囊与强调卡片 1px 描边色。
  final Color border;

  /// 订单详情页顶部状态卡顶部极浅晕染底色（过渡至纯白 `#FFFFFF`）。
  final Color heroTop;

  /// 订单列表卡片底部极浅微光底色（仅用于需要突出的阶段）。
  final Color cardTint;

  /// 时间线已完成历史节点颜色。
  final Color stepCompleted;

  /// 品牌进行态：审核中 / 匹配中 / 待抢单 / 待派单。
  static const accent = OrderStatusPalette(
    fg: OriginColors.accentDeep,
    dot: OriginColors.accentLight,
    bg: OriginColors.limeSoft,
    border: OriginColors.limeSoftBorder,
    heroTop: Color(0xFFF7FDE9),
    cardTint: Color(0xFFF9FEEB),
    stepCompleted: OriginColors.accent,
  );

  /// 待处理 / 等待确认态：待接单 / 待支付 / 待验收 / 待完单资料 / 售后中。
  static const warning = OrderStatusPalette(
    fg: OriginColors.warning,
    dot: OriginColors.gold,
    bg: OriginColors.warningSoft,
    border: OriginColors.warningBorder,
    heroTop: Color(0xFFFFFCF2),
    cardTint: Color(0xFFFFFDF4),
    stepCompleted: OriginColors.success,
  );

  /// 服务进行态：服务中（与「进入订单房」薄荷青语义一致）。
  static const inService = OrderStatusPalette(
    fg: OriginColors.infoDeep,
    dot: OriginColors.info,
    bg: OriginColors.infoSoft,
    border: OriginColors.infoBorder,
    heroTop: Color(0xFFF2FBFA),
    cardTint: Color(0xFFF3FCFA),
    stepCompleted: OriginColors.info,
  );

  /// 成功 / 已就绪态：已支付 / 待开始 / 已完成。
  static const success = OrderStatusPalette(
    fg: OriginColors.success,
    dot: Color(0xFF16A34A),
    bg: OriginColors.successSoft,
    border: OriginColors.successBorder,
    heroTop: Color(0xFFF3FCF6),
    cardTint: Color(0xFFF4FCF7),
    stepCompleted: OriginColors.success,
  );

  /// 异常警示态：履约异常。
  static const danger = OrderStatusPalette(
    fg: OriginColors.danger,
    dot: OriginColors.danger,
    bg: OriginColors.dangerSoft,
    border: OriginColors.dangerBorder,
    heroTop: Color(0xFFFFF6F6),
    cardTint: Color(0xFFFFF8F8),
    stepCompleted: OriginColors.borderStrong,
  );

  /// 中性归档态：已取消 / 未知兜底状态。
  static const muted = OrderStatusPalette(
    fg: OriginColors.secondary,
    dot: OriginColors.borderStrong,
    bg: OriginColors.raised,
    border: OriginColors.border,
    heroTop: Color(0xFFF7F9FC),
    cardTint: OriginColors.surface,
    stepCompleted: OriginColors.borderStrong,
  );
}

/// 根据订单展示状态与回退 [OrderTone] 解析统一语义色板。
OrderStatusPalette resolveOrderStatusPalette(
  String status, {
  OrderTone? tone,
}) {
  if (status == '服务中') return OrderStatusPalette.inService;
  if (status == '已取消') return OrderStatusPalette.muted;
  if (status == '履约异常') return OrderStatusPalette.danger;
  if (status == '已完成' || status == '已支付' || status == '待开始') {
    return OrderStatusPalette.success;
  }
  if (status == '待支付' ||
      status == '待验收' ||
      status == '待完单资料' ||
      status == '待接单' ||
      status == '售后中') {
    return OrderStatusPalette.warning;
  }
  if (status == '匹配中' ||
      status == '待抢单' ||
      status == '待派单' ||
      status == '审核中' ||
      status == '待客服确认' ||
      status == '处理中') {
    return OrderStatusPalette.accent;
  }
  return switch (tone) {
    OrderTone.warning => OrderStatusPalette.warning,
    OrderTone.accent => OrderStatusPalette.accent,
    OrderTone.success => OrderStatusPalette.success,
    OrderTone.danger => OrderStatusPalette.danger,
    OrderTone.muted || null => OrderStatusPalette.muted,
  };
}

/// 订单列表、订单详情与售后页共用的亮色高可读状态胶囊。
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({
    super.key,
    required this.label,
    this.tone,
    this.compact = false,
  });

  final String label;
  final OrderTone? tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = resolveOrderStatusPalette(label, tone: tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 10,
        vertical: compact ? 3.5 : 4,
      ),
      decoration: BoxDecoration(
        color: palette.bg,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: palette.fg,
              fontSize: 11,
              height: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
