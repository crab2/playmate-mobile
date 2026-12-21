import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class CompanionOrderSettingsScreen extends StatelessWidget {
  const CompanionOrderSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return DetailScaffold(
      title: '接单设置',
      scene: BackdropScene.profile,
      body: SingleChildScrollView(
        padding: pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              borderColor: state.acceptingPublicOrders
                  ? CompanionColors.accent.withValues(alpha: .55)
                  : TwitchDiscoveryColors.pillBorder,
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '接实时单（公共单池）',
                          style: TextStyle(
                            color: OriginColors.text,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          '关闭后不进入公共单池；指定单与预约单不受影响。',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('settings-public-orders-switch'),
                    value: state.acceptingPublicOrders,
                    activeTrackColor: CompanionColors.accent,
                    activeThumbColor: Colors.white,
                    onChanged: state.setAcceptingPublicOrders,
                  ),
                ],
              ),
            ),
            const TwitchSectionHeader(
              title: '本周可约',
              accent: CompanionColors.accent,
              subtitle: '点击任一天修改可约时间',
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < state.companionSchedule.entries.length; i++)
                    _ScheduleRow(
                      day: state.companionSchedule.entries.elementAt(i).key,
                      availability:
                          state.companionSchedule.entries.elementAt(i).value,
                      showDivider: i < state.companionSchedule.length - 1,
                      onTap: () {
                        final entry =
                            state.companionSchedule.entries.elementAt(i);
                        _editSchedule(context, state, entry.key, entry.value);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const TwitchNoticeBanner(
              message: '平台只会向你展示客服审核通过、且与游戏和档期设置相符的公共订单。',
              tone: CompanionColors.accent,
              icon: Icons.verified_user_outlined,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editSchedule(
    BuildContext context,
    ClubState state,
    String day,
    String current,
  ) async {
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('修改$day可约时间'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '可约时间',
            hintText: '例如 20:00-24:00 或 休息',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !context.mounted) return;
    state.updateCompanionSchedule(day, result);
    showOriginMessage(context, '$day可约时间已更新');
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.day,
    required this.availability,
    required this.onTap,
    this.showDivider = false,
  });

  final String day;
  final String availability;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final resting = availability.contains('休');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: showDivider
            ? const BoxDecoration(
                border: Border(bottom: BorderSide(color: OriginColors.divider)),
              )
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                day,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                availability,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: resting ? OriginColors.muted : OriginColors.text,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.edit_rounded, size: 15, color: OriginColors.muted),
          ],
        ),
      ),
    );
  }
}
