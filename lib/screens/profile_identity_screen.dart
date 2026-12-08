import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'companion_application_screen.dart';
import 'identity_screen.dart';

class ProfileIdentityScreen extends StatelessWidget {
  const ProfileIdentityScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return DetailScaffold(
      title: '身份',
      scene: BackdropScene.profile,
      body: SignedInGate(
        title: '身份',
        subtitle: '查看本人身份',
        safeTop: false,
        transparentBackdrop: true,
        child: ListView(
          padding: pagePadding,
          children: [
            const TwitchSectionHeader(
              title: '实名核验',
              accent: TwitchDiscoveryColors.supportMint,
              padding: EdgeInsets.only(top: 4, bottom: 10),
            ),
            Container(
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.cardGlass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: state.realNameVerified
                      ? TwitchDiscoveryColors.supportMint.withValues(alpha: .48)
                      : OriginColors.warning.withValues(alpha: .48),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ProfileMenuAction(
                icon: Icons.verified_user_rounded,
                title: '实名认证',
                subtitle: state.realNameVerified ? '身份已核验' : '完成核验后可提交需求',
                isLast: true,
                onTap: () => pushScreen(context, const IdentityScreen()),
              ),
            ),
            const TwitchSectionHeader(
              title: '工作区管理',
              accent: TwitchDiscoveryColors.companionViolet,
            ),
            ProfileWorkspacePanel(
              description: switch (state.companionApplicationStatus) {
                CompanionApplicationStatus.approved =>
                  '当前为玩家工作区，陪玩资格已通过，可随时切换。',
                CompanionApplicationStatus.pending => '当前为玩家工作区，陪玩申请正在审核。',
                CompanionApplicationStatus.rejected => '当前为玩家工作区，上次陪玩申请未通过。',
                CompanionApplicationStatus.notApplied =>
                  '注册后默认为玩家身份，也可以申请成为陪玩。',
              },
              selectedWorkspace: UserWorkspace.player,
              onSelectCompanion:
                  state.companionApplicationStatus ==
                      CompanionApplicationStatus.approved
                  ? () async {
                      if (await ensureSignedIn(context) && context.mounted) {
                        if (state.switchToCompanion()) Navigator.pop(context);
                      }
                    }
                  : null,
              companionVerified:
                  state.companionApplicationStatus ==
                  CompanionApplicationStatus.approved,
              companionKey: const Key('switch-to-companion'),
              footer:
                  state.companionApplicationStatus ==
                      CompanionApplicationStatus.approved
                  ? null
                  : OutlinedButton.icon(
                      key: const Key('open-companion-application'),
                      onPressed: () => pushScreen(
                        context,
                        const CompanionApplicationScreen(),
                      ),
                      icon: Icon(
                        state.companionApplicationStatus ==
                                CompanionApplicationStatus.pending
                            ? Icons.hourglass_top_rounded
                            : Icons.badge_outlined,
                      ),
                      label: Text(switch (state.companionApplicationStatus) {
                        CompanionApplicationStatus.pending => '查看审核进度',
                        CompanionApplicationStatus.rejected => '重新申请陪玩',
                        _ => '申请成为陪玩',
                      }),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
