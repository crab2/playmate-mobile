import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'home_quick_entry_icons.dart';

export 'home_quick_entry_icons.dart' show HomeQuickEntryType;

/// 首页「推荐服务」上方的四宫格快捷入口条（颜值 / 技术 / 物资 / 定制）：
/// - 采用轻盈不对称柔和渐变托盘 + 顶部悬浮凸出 3D 质感图标 + 居中清晰分类文字；
/// - 颜值 → 找陪玩-陪玩；技术 / 物资 → 找陪玩-服务（自动匹配对应服务类型）；定制 → 找陪玩-客服。
class HomeQuickEntryRow extends StatelessWidget {
  const HomeQuickEntryRow({
    super.key,
    required this.onSelect,
    this.compact = false,
    this.height,
  });

  final ValueChanged<HomeQuickEntryType> onSelect;
  final bool compact;
  final double? height;

  static const _items = <_QuickEntrySpec>[
    _QuickEntrySpec(
      type: HomeQuickEntryType.beauty,
      itemKey: Key('home-quick-entry-beauty'),
      label: '颜值',
      semanticHint: '跳转至找陪玩陪玩频道',
      topTint: Color(0xFFFFDCE8),
      midTint: Color(0xFFFFF0F5),
      rimTint: Color(0x99FFC2D6),
    ),
    _QuickEntrySpec(
      type: HomeQuickEntryType.tech,
      itemKey: Key('home-quick-entry-tech'),
      label: '技术',
      semanticHint: '跳转至找陪玩服务频道并筛选技术服务',
      topTint: Color(0xFFD5EDFF),
      midTint: Color(0xFFEDF7FF),
      rimTint: Color(0x99B5E0FF),
    ),
    _QuickEntrySpec(
      type: HomeQuickEntryType.supply,
      itemKey: Key('home-quick-entry-supply'),
      label: '物资',
      semanticHint: '跳转至找陪玩服务频道并筛选物资服务',
      topTint: Color(0xFFD1FAE5),
      midTint: Color(0xFFECFDF5),
      rimTint: Color(0x99A7F3D0),
    ),
    _QuickEntrySpec(
      type: HomeQuickEntryType.custom,
      itemKey: Key('home-quick-entry-custom'),
      label: '定制',
      semanticHint: '跳转至找陪玩客服频道',
      topTint: Color(0xFFE3DCFF),
      midTint: Color(0xFFF3F0FF),
      rimTint: Color(0x99CEC2FF),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 8.0 : 10.0;
    final totalHeight = height ?? (compact ? 62.0 : 68.0);

    return SizedBox(
      key: const Key('home-quick-entry-row'),
      height: totalHeight,
      width: double.infinity,
      child: Row(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: _QuickEntryTile(
                spec: _items[i],
                height: totalHeight,
                compact: compact,
                onTap: () => onSelect(_items[i].type),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickEntrySpec {
  const _QuickEntrySpec({
    required this.type,
    required this.itemKey,
    required this.label,
    required this.semanticHint,
    required this.topTint,
    required this.midTint,
    required this.rimTint,
  });

  final HomeQuickEntryType type;
  final Key itemKey;
  final String label;
  final String semanticHint;
  final Color topTint;
  final Color midTint;
  final Color rimTint;
}

class _QuickEntryTile extends StatelessWidget {
  const _QuickEntryTile({
    required this.spec,
    required this.height,
    required this.compact,
    required this.onTap,
  });

  final _QuickEntrySpec spec;
  final double height;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ((height - 48.0) / (68.0 - 48.0)).clamp(0.0, 1.0);
    final iconSize = 27.0 + t * 12.0;
    final pedestalTop = 8.0 + t * 4.5;
    final labelBottom = 3.0 + t * 3.5;
    final fontSize = 11.0 + t * 1.5;
    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(17.0 + t * 7.0),
      topRight: Radius.circular(9.0 + t * 3.0),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(12),
    );

    return Semantics(
      button: true,
      label: '${spec.label}，${spec.semanticHint}',
      child: TactilePressScale(
        pressedScale: 0.94,
        hapticOnPress: true,
        child: GestureDetector(
          key: spec.itemKey,
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // 柔和渐变斜肩底座（底部自然融入浅色画布）
              Positioned.fill(
                top: pedestalTop,
                child: CustomPaint(
                  painter: _AsymmetricPedestalPainter(
                    topTint: spec.topTint,
                    midTint: spec.midTint,
                    rimTint: spec.rimTint,
                    borderRadius: borderRadius,
                  ),
                ),
              ),
              // 顶部悬浮凸出 3D 图标
              Positioned(
                top: 0,
                child: HomeQuickEntryGlossyIcon(
                  type: spec.type,
                  size: iconSize,
                ),
              ),
              // 底部居中类型文字
              Positioned(
                left: 4,
                right: 4,
                bottom: labelBottom,
                child: Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFF374151),
                    fontSize: fontSize,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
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

class _AsymmetricPedestalPainter extends CustomPainter {
  const _AsymmetricPedestalPainter({
    required this.topTint,
    required this.midTint,
    required this.rimTint,
    required this.borderRadius,
  });

  final Color topTint;
  final Color midTint;
  final Color rimTint;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            topTint,
            midTint,
            midTint.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(rect),
    );

    // 顶部柔和微高光描边，向下渐隐保持无硬边通透感
    canvas.drawRRect(
      rrect.deflate(0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            rimTint,
            rimTint.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.65],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _AsymmetricPedestalPainter oldDelegate) =>
      oldDelegate.topTint != topTint ||
      oldDelegate.midTint != midTint ||
      oldDelegate.rimTint != rimTint ||
      oldDelegate.borderRadius != borderRadius;
}

/// 首页 4 宫格快捷入口下方的「服务类型」横向文字 Tag 栏：
/// - 左侧展示弱化标签「服务类型」，右侧为横向可滑动胶囊（默认「全部」浅绿高亮，其余为服务类型 Tag）；
/// - 点击任意 Tag 直接跳转至「找陪玩 - 服务」并自动选中对应服务类型。
class HomeServiceTypeTagBar extends StatelessWidget {
  const HomeServiceTypeTagBar({
    super.key,
    required this.categories,
    required this.onSelectCategory,
    this.compact = false,
    this.height,
  });

  /// key 为分类键（如 `store:101` 或分类名），value 为展示文案（如 `技术护航`）。
  final Map<String, String> categories;
  final ValueChanged<String> onSelectCategory;
  final bool compact;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final resolvedHeight = height ?? (compact ? 28.0 : 30.0);
    final entries = <MapEntry<String, String>>[
      const MapEntry('', '全部'),
      ...categories.entries.where((e) => e.value.trim().isNotEmpty),
    ];

    return SizedBox(
      key: const Key('home-service-type-tag-bar'),
      height: resolvedHeight,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              '服务类型',
              style: TextStyle(
                color: OriginColors.muted,
                fontSize: compact ? 11.5 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: EdgeFadedFilterStrip(
              height: resolvedHeight,
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  TactileFilterPill(
                    pillKey: ValueKey('home-service-tag-${entries[i].key}'),
                    label: entries[i].value,
                    selected: entries[i].key.isEmpty,
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    compact: true,
                    onTap: () => onSelectCategory(entries[i].key),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
