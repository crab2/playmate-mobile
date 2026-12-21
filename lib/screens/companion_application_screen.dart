import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class CompanionApplicationScreen extends StatefulWidget {
  const CompanionApplicationScreen({super.key});

  @override
  State<CompanionApplicationScreen> createState() =>
      _CompanionApplicationScreenState();
}

class _CompanionApplicationScreenState
    extends State<CompanionApplicationScreen> {
  final _gameController = TextEditingController(text: '王者荣耀');
  final _experienceController = TextEditingController();
  bool _agreed = false;

  @override
  void dispose() {
    _gameController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final pending =
        state.companionApplicationStatus == CompanionApplicationStatus.pending;

    return DetailScaffold(
      title: '申请陪玩身份',
      scene: BackdropScene.profile,
      body: SingleChildScrollView(
        padding: pagePadding,
        child: pending
            ? _PendingPanel(onBack: () => Navigator.maybePop(context))
            : state.isLive
            ? const TwitchEmptyState(
                icon: Icons.desktop_windows_rounded,
                title: '请在桌面客户端提交陪玩认证资料',
                subtitle: '审核状态会同步到手机端，审核通过后可在「我的 → 身份」切换陪玩工作区。',
                accent: TwitchDiscoveryColors.supportMint,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TwitchNoticeBanner(
                    title: '申请说明',
                    message:
                        state.companionApplicationStatus ==
                            CompanionApplicationStatus.rejected
                        ? '上次申请未通过，请补充服务经验后重新提交。'
                        : '提交资料后由后台审核。通过后可在「我的」切换到陪玩工作区。',
                    tone:
                        state.companionApplicationStatus ==
                            CompanionApplicationStatus.rejected
                        ? OriginColors.warning
                        : TwitchDiscoveryColors.supportMint,
                    icon: Icons.badge_outlined,
                  ),
                  const TwitchSectionHeader(
                    title: '认证资料',
                    accent: OriginColors.info,
                  ),
                  TwitchCard(
                    backgroundColor: TwitchDiscoveryColors.cardGlass,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _gameController,
                          decoration: const InputDecoration(
                            labelText: '擅长游戏',
                            hintText: '例如 王者荣耀',
                            prefixIcon: Icon(
                              Icons.sports_esports_rounded,
                              size: 19,
                              color: OriginColors.secondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _experienceController,
                          minLines: 5,
                          maxLines: 8,
                          decoration: const InputDecoration(
                            labelText: '游戏与服务经验',
                            hintText: '填写常用位置、游戏经历和擅长的服务方式',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () =>
                              showOriginMessage(context, '演示环境已选择 10 秒语音名片'),
                          icon: const Icon(Icons.mic_rounded),
                          label: const Text('上传语音名片'),
                        ),
                        const SizedBox(height: 4),
                        CheckboxListTile(
                          value: _agreed,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text(
                            '我承诺遵守平台接单、履约、内容与结算规则',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          onChanged: (value) =>
                              setState(() => _agreed = value ?? false),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const Key('submit-companion-application'),
                            onPressed: _agreed ? () => _submit(state) : null,
                            icon: const Icon(Icons.send_rounded),
                            label: const Text('提交申请'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _submit(ClubState state) {
    if (_gameController.text.trim().isEmpty ||
        _experienceController.text.trim().isEmpty) {
      showOriginMessage(context, '请填写完整申请资料');
      return;
    }
    state.submitCompanionApplication();
  }
}

class _PendingPanel extends StatelessWidget {
  const _PendingPanel({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [OriginColors.surface, OriginColors.warningSoft],
        ),
        border: Border.all(color: OriginColors.warningBorder),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: OriginColors.warningSoft,
              shape: BoxShape.circle,
              border: Border.all(color: OriginColors.warningBorder),
            ),
            child: const Icon(
              Icons.hourglass_top_rounded,
              color: OriginColors.warning,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '申请审核中',
            style: TextStyle(
              color: OriginColors.text,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '后台正在核验资料。审核通过后，「我的」页面会出现陪玩工作区切换入口。',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: OriginColors.secondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(onPressed: onBack, child: const Text('返回我的')),
          ),
        ],
      ),
    );
  }
}
