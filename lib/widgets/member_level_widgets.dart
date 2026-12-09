import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/wallet/member_level_visual.dart';
import '../features/wallet/membership_models.dart';
import 'member_level_icon.dart';

/// PC 端会员模块共享色阶，与 `member-redesign.css` 一致。
abstract final class MemberLevelColors {
  static const gold = Color(0xFFD4B16E);
  static const goldBright = Color(0xFFEBD29B);
  static const goldText = Color(0xFFEBD29B);
  static const goldFill = Color(0x21D4B16E);
  static const goldBorder = Color(0x38D4B16E);
  static const goldBorderStrong = Color(0x5CD4B16E);
  static const leaf = Color(0xFFA8D8B0);
  static const leafFill = Color(0x1F33794E);
  static const leafBorder = Color(0x38A8D8B0);
  static const cardTopBg = Color(0xFF282622);
  static const cardBottomBg = Color(0xFF22211E);
  static const surfaceRaised = Color(0xFF262A30);
  static const surfaceBase = Color(0xFF1A1E24);
  static const rule = Color(0x403A4652);
}

/// 会员身份徽标（V 盾 Logo 图标 + 等级简称），与 PC `MemberBadge.tsx` 一致。
class MemberBadge extends StatelessWidget {
  const MemberBadge({
    super.key,
    required this.member,
    this.showOrdinary = false,
    this.iconSize = 22,
  });

  final MemberIdentityInfo? member;
  final bool showOrdinary;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final info = member;
    if (info == null || (!showOrdinary && info.levelCode == 0)) {
      return const SizedBox.shrink();
    }
    final label = info.badgeText.trim().isNotEmpty
        ? info.badgeText.trim()
        : info.name.trim();
    if (label.isEmpty && !showOrdinary) {
      return const SizedBox.shrink();
    }
    final palette = deriveMemberMetallicPalette(
      info.badgeColor,
      info.levelCode,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MemberLevelIcon(
          palette: palette,
          levelCode: info.levelCode,
          levelRank: info.levelRank,
          tierIndex: info.tierIndex,
          paidLevelCount: info.paidLevelCount,
          size: iconSize,
        ),
        if (label.isNotEmpty) ...[
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.darkText,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 会员等级卡片渐变进度轨道，支持微弱起步保底宽与减少动画偏好。
class MemberGrowthProgressBar extends StatelessWidget {
  const MemberGrowthProgressBar({
    super.key,
    required this.value,
    this.hasMinimalProgress = false,
    this.height = 8,
    this.semanticsLabel = '升级进度',
  });

  final double value;
  final bool hasMinimalProgress;
  final double height;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: semanticsLabel,
      value: '${(clamped * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
          var fillWidth = width * clamped;
          if (hasMinimalProgress && width >= 8) {
            fillWidth = math.max(8.0, fillWidth);
          }
          return Container(
            height: height,
            decoration: BoxDecoration(
              color: const Color(0x33473E30),
              borderRadius: BorderRadius.circular(999),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              width: fillWidth,
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(
                  colors: [MemberLevelColors.gold, MemberLevelColors.goldBright],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 会员等级概览卡星象仪背景纹理，与 PC `TierAmbientArt` 一致。
class TierAmbientArt extends StatelessWidget {
  const TierAmbientArt({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _TierAmbientPainter(),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _TierAmbientPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width - 56.0;
    const cy = 62.0;
    const gold = MemberLevelColors.goldBright;

    canvas.save();
    canvas.drawCircle(
      Offset(cx, cy),
      72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = gold.withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.55
        ..color = gold.withValues(alpha: 0.09),
    );

    for (var i = 0; i < 36; i++) {
      final major = i % 3 == 0;
      final rad = i * 10.0 * math.pi / 180.0;
      final innerR = major ? 63.0 : 66.0;
      const outerR = 72.0;
      canvas.drawLine(
        Offset(cx + math.sin(rad) * innerR, cy - math.cos(rad) * innerR),
        Offset(cx + math.sin(rad) * outerR, cy - math.cos(rad) * outerR),
        Paint()
          ..strokeWidth = major ? 1.1 : 0.65
          ..color = gold.withValues(alpha: major ? 0.24 : 0.12),
      );
    }

    canvas.drawCircle(
      Offset(cx, cy),
      42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = gold.withValues(alpha: 0.12),
    );

    final crown = Path()
      ..moveTo(cx - 16, cy + 9)
      ..lineTo(cx - 20, cy - 11)
      ..lineTo(cx - 8, cy - 3)
      ..lineTo(cx, cy - 16)
      ..lineTo(cx + 8, cy - 3)
      ..lineTo(cx + 20, cy - 11)
      ..lineTo(cx + 16, cy + 9)
      ..close();
    canvas.drawPath(crown, Paint()..color = gold.withValues(alpha: 0.06));
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeJoin = StrokeJoin.round
        ..color = gold.withValues(alpha: 0.18),
    );
    canvas.drawLine(
      Offset(cx - 15, cy + 14),
      Offset(cx + 15, cy + 14),
      Paint()
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = gold.withValues(alpha: 0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 展示专属客服 / 店长之友微信二维码弹窗，与 PC `MemberCenter.tsx` 一致。
Future<void> showMemberQrDialog(BuildContext context, MemberQrImage qr) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(qr.caption.isEmpty ? '微信二维码' : qr.caption),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 360),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            color: const Color(0xFF141820),
            padding: const EdgeInsets.all(10),
            child: Image.network(
              qr.url,
              fit: BoxFit.contain,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (_, _, _) => const SizedBox(
                height: 160,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 40,
                      color: MemberLevelColors.goldText,
                    ),
                    SizedBox(height: 8),
                    Text(
                      '二维码暂无法加载，请稍后重试',
                      style: TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('关闭'),
        ),
      ],
    ),
  );
}
