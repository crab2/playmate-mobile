import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/companion_ui.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_order_settings_screen.dart';
import 'companion_personal_settings_screen.dart';
import 'identity_screen.dart';
import 'messages_screen.dart';
import 'support_screen.dart';

class CompanionProfileScreen extends StatelessWidget {
  const CompanionProfileScreen({super.key, required this.onSwitchTab});

  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return AppBackdrop(
      scene: BackdropScene.profile,
      child: SingleChildScrollView(
        key: const PageStorageKey('companion-profile-scroll'),
        padding: pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CompanionPageHeader(
              title: '我的',
              subtitle: state.isLive ? '陪玩身份与账户' : '陪玩身份、收入账户与工作设置',
            ),
            ProfileIdentityCard(
              avatar: OriginMedia(
                asset: state.isLive ? '' : 'assets/companions/ajie.jpg',
                url: state.playerAvatarUrl,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                semanticLabel: '陪玩头像',
              ),
              name: state.isLive
                  ? state.playerDisplayName
                  : state.companionNickname,
              idLabel: state.isLive ? state.playerIdLabel : '陪玩 ID PW-2608',
              statusLabel: '已认证',
              statusTone: OrderTone.success,
            ),
            const SizedBox(height: 12),
            ProfileWorkspacePanel(
              description: state.isLive
                  ? '请在桌面客户端接单、履约和查看收入。'
                  : '当前为陪玩工作区，可随时切回玩家区查看订单与钻石。',
              selectedWorkspace: UserWorkspace.companion,
              onSelectPlayer: state.switchToPlayer,
              companionVerified: true,
              playerKey: const Key('switch-to-player-profile'),
            ),
            const SizedBox(height: 12),
            if (!state.isLive) ...[
              ProfileAccountPanel(
                title: '收入账户',
                balance: state.companionBalance,
                description: '服务收入确认后进入账户，可提现或转为钻石',
                icon: Icons.account_balance_wallet_rounded,
                actionLabel: '管理收入',
                actionIcon: Icons.payments_rounded,
                onAction: () => onSwitchTab(2),
              ),
              const TwitchSectionHeader(
                title: '我的工作',
                accent: CompanionColors.accent,
              ),
              _CompanionCardGroup(
                children: [
                  ProfileMenuAction(
                    icon: Icons.assignment_rounded,
                    title: '履约订单',
                    subtitle: '查看待开始、服务中与已完成订单',
                    onTap: () => onSwitchTab(1),
                  ),
                  ProfileMenuAction(
                    icon: Icons.payments_rounded,
                    title: '收入明细',
                    subtitle: '服务收入、提现与账户调整流水',
                    onTap: () => onSwitchTab(2),
                  ),
                  ProfileMenuAction(
                    key: const Key('companion-personal-settings'),
                    icon: Icons.person_outline_rounded,
                    title: '个人资料设置',
                    subtitle: '头像、照片、昵称、语音名片与简介',
                    onTap: () => pushScreen(
                      context,
                      const CompanionPersonalSettingsScreen(),
                    ),
                  ),
                  ProfileMenuAction(
                    icon: Icons.notifications_rounded,
                    title: '消息中心',
                    subtitle: '${state.unreadCount} 条未读消息',
                    badge: state.unreadCount,
                    isLast: true,
                    onTap: () => pushScreen(context, const MessagesScreen()),
                  ),
                ],
              ),
            ],
            const TwitchSectionHeader(
              title: '账户与支持',
              accent: CompanionColors.accent,
            ),
            _CompanionCardGroup(
              children: [
                ProfileMenuAction(
                  icon: Icons.verified_user_rounded,
                  title: '实名认证',
                  subtitle: state.realNameVerified ? '身份已核验' : '完成核验后可进入工作区',
                  onTap: () => pushScreen(context, const IdentityScreen()),
                ),
                if (!state.isLive)
                  ProfileMenuAction(
                    key: const Key('companion-order-settings'),
                    icon: Icons.tune_rounded,
                    title: '接单设置',
                    subtitle: '公共单池开关与每周可约时间',
                    onTap: () => pushScreen(
                      context,
                      const CompanionOrderSettingsScreen(),
                    ),
                  ),
                if (state.isLive)
                  ProfileMenuAction(
                    icon: Icons.notifications_rounded,
                    title: '消息中心',
                    subtitle: state.unreadCount == null
                        ? '私聊、群聊与系统通知'
                        : '${state.unreadCount} 条未读消息',
                    badge: state.unreadCount,
                    onTap: () => pushScreen(context, const MessagesScreen()),
                  ),
                ProfileMenuAction(
                  icon: Icons.rule_rounded,
                  title: '服务与履约规则',
                  subtitle: '接单边界、服务要求与异常处理',
                  onTap: () => _showRules(context),
                ),
                ProfileMenuAction(
                  icon: Icons.headset_mic_rounded,
                  title: '联系客服',
                  subtitle: state.isLive ? '查看俱乐部客服' : '服务时间 10:00-24:00',
                  isLast: true,
                  onTap: state.isLive
                      ? () => pushScreen(context, const SupportScreen())
                      : () => showOriginMessage(context, '客服服务时间 10:00-24:00'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmSignOut(context, state),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('退出当前身份'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: OriginColors.danger,
                  backgroundColor: OriginColors.dangerSoft,
                  side: const BorderSide(color: OriginColors.dangerBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRules(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('服务与履约规则'),
        content: const Text(
          '陪玩需按确认档期提供本人服务，不得代打、转单或索取玩家账号密码。改期、取消、申诉与结算按订单阶段处理。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, ClubState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(state.isLive ? '退出登录' : '解除当前身份'),
        content: Text(state.isLive ? '确定退出当前账号？' : '演示环境将退出当前本地身份。再次绑定后可继续使用。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              state.isLive ? '确认退出' : '确认解除',
              style: const TextStyle(color: OriginColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) state.signOut();
  }
}

class _CompanionCardGroup extends StatelessWidget {
  const _CompanionCardGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: OriginColors.border),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
