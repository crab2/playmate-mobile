import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class CompanionPersonalSettingsScreen extends StatefulWidget {
  const CompanionPersonalSettingsScreen({super.key});

  @override
  State<CompanionPersonalSettingsScreen> createState() =>
      _CompanionPersonalSettingsScreenState();
}

class _CompanionPersonalSettingsScreenState
    extends State<CompanionPersonalSettingsScreen> {
  TextEditingController? _nicknameController;
  TextEditingController? _gameController;
  TextEditingController? _introController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nicknameController != null) return;
    final state = ClubScope.of(context);
    _nicknameController = TextEditingController(text: state.companionNickname);
    _gameController = TextEditingController(text: state.companionPrimaryGame);
    _introController = TextEditingController(text: state.companionIntroduction);
  }

  @override
  void dispose() {
    _nicknameController?.dispose();
    _gameController?.dispose();
    _introController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '个人资料设置',
      scene: BackdropScene.profile,
      body: SingleChildScrollView(
        padding: pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: CompanionColors.accent.withValues(
                              alpha: .65,
                            ),
                            width: 1.6,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: const OriginMedia(
                            asset: 'assets/companions/ajie.jpg',
                            width: 86,
                            height: 86,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -8,
                        bottom: -8,
                        child: IconButton.filled(
                          tooltip: '更换头像',
                          onPressed: () =>
                              showOriginMessage(context, '演示环境已打开头像选择器'),
                          icon: const Icon(
                            Icons.photo_camera_rounded,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    key: const Key('companion-nickname-field'),
                    controller: _nicknameController,
                    decoration: const InputDecoration(
                      labelText: '昵称',
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _gameController,
                    decoration: const InputDecoration(
                      labelText: '擅长游戏',
                      prefixIcon: Icon(
                        Icons.sports_esports_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _introController,
                    minLines: 4,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: '简介',
                      hintText: '介绍你的服务风格和擅长方向',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('save-companion-profile'),
                      onPressed: _save,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('保存资料'),
                    ),
                  ),
                ],
              ),
            ),
            const TwitchSectionHeader(
              title: '语音名片',
              accent: CompanionColors.accent,
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '建议录制 5-15 秒自我介绍，玩家可在资料页试听。',
                    style: TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              showOriginMessage(context, '开始重新录制语音名片'),
                          icon: const Icon(Icons.mic_rounded),
                          label: const Text('重新录制'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              showOriginMessage(context, '语音名片已清除'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: OriginColors.danger,
                            side: BorderSide(
                              color: OriginColors.danger.withValues(alpha: .5),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('清除'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _save() {
    final nickname = _nicknameController!.text;
    final game = _gameController!.text;
    final intro = _introController!.text;
    if (nickname.trim().isEmpty ||
        game.trim().isEmpty ||
        intro.trim().isEmpty) {
      showOriginMessage(context, '请填写完整资料');
      return;
    }
    ClubScope.of(context).updateCompanionProfile(
      nickname: nickname,
      primaryGame: game,
      introduction: intro,
    );
    showOriginMessage(context, '个人资料已保存');
  }
}
