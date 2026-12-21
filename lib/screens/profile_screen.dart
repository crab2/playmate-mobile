import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'identity_screen.dart';
import 'login_screen.dart';
import 'messages_screen.dart';
import 'player_account_overview.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.onOrders,
    required this.onSupport,
    this.isActive = true,
  });

  final VoidCallback onOrders, onSupport;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return AppBackdrop(
      scene: BackdropScene.profile,
      isActive: isActive,
      child: state.authenticated
          ? PlayerAccountOverview(
              key: ObjectKey(state.currentUser),
              state: state,
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeading(title: '我的服务'),
                  _ProfileCardGroup(
                    children: [
                      ProfileMenuAction(
                        icon: Icons.receipt_long_rounded,
                        title: '我的订单',
                        subtitle: '查看服务安排与处理进度',
                        onTap: onOrders,
                      ),
                      ProfileMenuAction(
                        icon: Icons.notifications_rounded,
                        title: '消息中心',
                        subtitle: state.unreadCount == null
                            ? '私聊、群聊与系统通知'
                            : '${state.unreadCount} 条未读消息',
                        badge: state.unreadCount,
                        onTap: () async {
                          if (await ensureSignedIn(context) &&
                              context.mounted) {
                            pushScreen(context, const MessagesScreen());
                          }
                        },
                        isLast: true,
                      ),
                    ],
                  ),
                  const SectionHeading(title: '账户与支持'),
                  _ProfileCardGroup(
                    children: [
                      ProfileMenuAction(
                        icon: Icons.rule_rounded,
                        title: '服务与取消规则',
                        subtitle: '价格、服务边界与退款约定',
                        onTap: () => _showRules(context),
                      ),
                      ProfileMenuAction(
                        icon: Icons.headset_mic_rounded,
                        title: '联系客服',
                        subtitle: '请客服帮你找陪玩',
                        onTap: onSupport,
                        isLast: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmSignOut(context, state),
                      icon: const Icon(Icons.logout_rounded),
                      label: Text(state.isLive ? '退出登录' : '退出当前身份'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: OriginColors.danger,
                        backgroundColor: OriginColors.dangerSoft,
                        side: const BorderSide(
                          color: OriginColors.dangerBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeading(title: '我的', subtitle: '个人资料与会员账户'),
                  if (state.isLive)
                    _LoginPanel(
                      onLogin: () => pushScreen(context, const LoginScreen()),
                    )
                  else
                    _BindingPanel(onBind: state.bindIdentity),
                ],
              ),
            ),
    );
  }

  Future<void> _showRules(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('服务与取消规则'),
        content: const Text('玩家本人全程参与，不提供账号密码。最终报价确认后再支付；取消、改期与退款按订单阶段处理。'),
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
        content: Text(
          state.isLive ? '退出后需要重新登录才能查看订单和账户。' : '演示环境将退出当前本地身份。再次绑定后可继续使用。',
        ),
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
    if (confirmed == true) await state.signOut();
  }
}

class _ProfileCardGroup extends StatelessWidget {
  const _ProfileCardGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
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

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('登录俱乐部账号', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
            '登录后查看会员等级、账户余额与会员卡',
            style: TextStyle(color: OriginColors.secondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: '登录 / 注册',
            icon: Icons.login_rounded,
            onPressed: onLogin,
          ),
        ],
      ),
    );
  }
}

class _BindingPanel extends StatefulWidget {
  const _BindingPanel({required this.onBind});

  final VoidCallback onBind;

  @override
  State<_BindingPanel> createState() => _BindingPanelState();
}

class _BindingPanelState extends State<_BindingPanel> {
  bool agreed = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [OriginColors.limeWash, OriginColors.surface],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OriginColors.limeSoftBorder),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          const AssetPlate(asset: 'assets/icons/account.png', size: 62),
          const SizedBox(height: 13),
          Text('绑定俱乐部身份', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text('绑定后才能提交需求、查看个人订单和售后记录', textAlign: TextAlign.center),
          const SizedBox(height: 18),
          const TextField(decoration: InputDecoration(labelText: '玩家昵称')),
          const SizedBox(height: 11),
          const TextField(
            decoration: InputDecoration(labelText: '手机号'),
            keyboardType: TextInputType.phone,
          ),
          CheckboxListTile(
            value: agreed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              '我已阅读并同意隐私保护指引与服务规则',
              style: TextStyle(fontSize: 12),
            ),
            onChanged: (value) => setState(() => agreed = value ?? false),
          ),
          PrimaryButton(
            label: '绑定身份',
            icon: Icons.verified_user_rounded,
            onPressed: agreed ? widget.onBind : null,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => pushScreen(context, const IdentityScreen()),
            child: const Text('查看实名认证说明'),
          ),
        ],
      ),
    );
  }
}
