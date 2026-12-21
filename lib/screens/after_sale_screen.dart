import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/order_status_style.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class AfterSaleScreen extends StatefulWidget {
  const AfterSaleScreen({super.key, required this.order});

  final ClubOrder order;

  @override
  State<AfterSaleScreen> createState() => _AfterSaleScreenState();
}

class _AfterSaleScreenState extends State<AfterSaleScreen> {
  static const _reasons = ['服务时长不足', '服务中断', '与约定内容不符', '其他问题'];

  String reason = '服务时长不足';
  final descriptionController = TextEditingController();
  bool evidenceAdded = false;
  bool submitting = false;

  @override
  void dispose() {
    descriptionController.dispose();
    super.dispose();
  }

  String get _reasonCode => switch (reason) {
    '服务时长不足' => 'DURATION_SHORTAGE',
    '服务中断' => 'SERVICE_QUALITY',
    '与约定内容不符' => 'CONTENT_MISMATCH',
    _ => 'OTHER',
  };

  OrderTone _afterSaleTone(ClubOrder order) {
    final status = order.afterSaleStatus;
    if (status.contains('完成') ||
        status.contains('解决') ||
        status.contains('通过') ||
        status.contains('退款')) {
      return OrderTone.success;
    }
    if (status.contains('驳回') || status.contains('拒绝')) {
      return OrderTone.danger;
    }
    return order.status == '已完成' && status.isEmpty
        ? OrderTone.success
        : OrderTone.warning;
  }

  Future<void> _submit(ClubState state, ClubOrder order) async {
    if (descriptionController.text.trim().length < 8) {
      showOriginMessage(context, '请具体描述服务问题');
      return;
    }
    if (state.isLive) {
      if (!order.canSubmitAfterSale) {
        showOriginMessage(context, '当前订单状态暂不支持提交售后');
        return;
      }
      setState(() => submitting = true);
      try {
        await state.submitRemoteAfterSale(
          order,
          reasonCode: _reasonCode,
          remark: descriptionController.text.trim(),
        );
        if (!mounted) return;
        showOriginMessage(context, '售后申请已提交');
        Navigator.pop(context);
      } on ApiError catch (error) {
        if (mounted) showOriginMessage(context, error.message);
      } catch (_) {
        if (mounted) showOriginMessage(context, '网络异常，请检查您的网络');
      } finally {
        if (mounted) setState(() => submitting = false);
      }
      return;
    }
    showOriginMessage(context, '服务问题已提交，客服将在 24 小时内处理');
    descriptionController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final order = state.orderById(widget.order.id) ?? widget.order;
    final currency = order.fundName.isNotEmpty
        ? order.fundName
        : state.playerCurrencyName;
    final hasCase = order.afterSaleNo.isNotEmpty ||
        (!state.isLive &&
            (order.status == '服务中' || order.status == '已完成'));
    final liveBlocked = state.isLive && !order.canSubmitAfterSale;

    return DetailScaffold(
      title: '售后与支持',
      scene: BackdropScene.orders,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.supportMint.withValues(
                      alpha: .14,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: TwitchDiscoveryColors.supportMint.withValues(
                        alpha: .48,
                      ),
                    ),
                  ),
                  child: const Icon(
                    Icons.headset_mic_rounded,
                    color: TwitchDiscoveryColors.supportMint,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.serviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        order.number,
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OrderStatusBadge(label: order.status, tone: order.tone),
              ],
            ),
          ),
          if (hasCase) ...[
            const TwitchSectionHeader(
              title: '处理进度',
              accent: OriginColors.warning,
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              borderColor: OriginColors.warning.withValues(alpha: .52),
              glowColor: OriginColors.warning,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          order.afterSaleNo.isNotEmpty
                              ? '售后单 ${order.afterSaleNo}'
                              : '服务异常记录',
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      StatusPill(
                        label: order.afterSaleStatus.isNotEmpty
                            ? order.afterSaleStatus
                            : (order.status == '已完成' ? '已解决' : '审核中'),
                        tone: _afterSaleTone(order),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    order.afterSaleRemark.isNotEmpty
                        ? order.afterSaleRemark
                        : order.status == '已完成'
                        ? '实际服务时长不足，30 $currency 部分退款已退回余额。'
                        : '服务中断记录已受理，客服正在核对服务时间与沟通记录。',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  if (!state.isLive) ...[
                    const Divider(height: 22),
                    const Text(
                      '演示记录 · 审核进度同步展示',
                      style: TextStyle(
                        color: OriginColors.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const TwitchSectionHeader(
            title: '提交服务问题',
            accent: OriginColors.accent,
          ),
          if (liveBlocked) ...[
            const TwitchNoticeBanner(
              title: '暂不支持提交售后',
              message: '当前订单阶段尚未开放售后申请，如有疑问可直接联系俱乐部在线客服处理。',
              tone: OriginColors.warning,
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 12),
          ],
          TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardGlass,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '问题类型',
                  style: TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in _reasons)
                      TwitchCategoryPill(
                        label: item,
                        selected: reason == item,
                        selectedColor: OriginColors.signal,
                        selectedTextColor: OriginColors.ink,
                        onTap: liveBlocked
                            ? () {}
                            : () => setState(() => reason = item),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  enabled: !submitting && !liveBlocked,
                  maxLines: 5,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: '问题描述',
                    hintText: '说明发生时间、实际情况和希望的处理方式（至少 8 个字）',
                    alignLabelWithHint: true,
                  ),
                ),
                if (!state.isLive) ...[
                  const SizedBox(height: 12),
                  TwitchCard(
                    backgroundColor: TwitchDiscoveryColors.pillBg,
                    borderColor: evidenceAdded
                        ? TwitchDiscoveryColors.supportMint.withValues(
                            alpha: .55,
                          )
                        : TwitchDiscoveryColors.pillBorder,
                    padding: const EdgeInsets.all(12),
                    onTap: () => setState(() => evidenceAdded = !evidenceAdded),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: (evidenceAdded
                                    ? OriginColors.success
                                    : TwitchDiscoveryColors.supportMint)
                                .withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            evidenceAdded
                                ? Icons.check_circle_rounded
                                : Icons.upload_file_rounded,
                            color: evidenceAdded
                                ? OriginColors.success
                                : TwitchDiscoveryColors.supportMint,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                evidenceAdded ? '证据截图已添加' : '添加截图或录屏',
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                evidenceAdded
                                    ? '点击可移除当前模拟文件'
                                    : '最多 6 个文件，单个不超过 20 MB',
                                style: const TextStyle(
                                  color: OriginColors.muted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          evidenceAdded
                              ? Icons.delete_outline_rounded
                              : Icons.add_rounded,
                          color: evidenceAdded
                              ? OriginColors.danger
                              : OriginColors.accent,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottom: TwitchBottomActionBar(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: PrimaryButton(
          label: submitting ? '正在提交...' : '提交问题',
          icon: Icons.send_rounded,
          onPressed: submitting || liveBlocked
              ? null
              : () => _submit(state, order),
        ),
      ),
    );
  }
}
