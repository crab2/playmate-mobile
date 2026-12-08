import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/account/account_models.dart';
import '../features/auth/auth_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.profile});
  final AccountProfile profile;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.nickname);
  late final _city = TextEditingController(text: widget.profile.city);
  late final _bio = TextEditingController(text: widget.profile.bio);
  late int _sex = widget.profile.sex;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save(ClubState state) async {
    if (_saving || !_form.currentState!.validate()) return;
    final before = widget.profile;
    final edited = before.editBasics(
      nickname: _name.text,
      city: _city.text,
      bio: _bio.text,
      sex: state.profileSexLocked || before.playmate ? before.sex : _sex,
    );
    if (edited.changesFrom(before).isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await state.savePlayerProfile(before, edited);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final profile = widget.profile;
    if (!state.authenticated || state.playerProfile?.id != profile.id) {
      return const DetailScaffold(
        title: '编辑资料',
        scene: BackdropScene.profile,
        body: Center(
          child: Padding(
            padding: pagePadding,
            child: TwitchEmptyState(
              icon: Icons.switch_account_rounded,
              title: '登录状态已变化，请返回我的页面',
            ),
          ),
        ),
      );
    }
    final sexLocked = state.profileSexLocked || profile.playmate;
    return DetailScaffold(
      title: '编辑资料',
      scene: BackdropScene.profile,
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              borderColor: TwitchDiscoveryColors.violet.withValues(alpha: .42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: TwitchDiscoveryColors.violet.withValues(
                        alpha: .16,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TwitchDiscoveryColors.violet.withValues(
                          alpha: .48,
                        ),
                      ),
                    ),
                    child: const Icon(
                      Icons.badge_outlined,
                      color: TwitchDiscoveryColors.violetText,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '当前账号',
                          style: TextStyle(
                            color: OriginColors.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID ${profile.id}  ·  ${profile.mobile.isEmpty ? '手机未绑定' : maskAccountMobile(profile.mobile)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const TwitchSectionHeader(
              title: '基本资料',
              accent: TwitchDiscoveryColors.companionViolet,
            ),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: '昵称',
                      hintText: '2–10 个字符',
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (input) {
                      final value = input?.trim() ?? '';
                      if (value == profile.nickname) return null;
                      final length = value.characters.length;
                      return length < 2 || length > 10 || value.length > 20
                          ? '请输入 2 至 10 个字符的昵称'
                          : null;
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _sex,
                    isExpanded: true,
                    dropdownColor: TwitchDiscoveryColors.cardBg,
                    decoration: InputDecoration(
                      labelText: '性别',
                      helperText: sexLocked ? '已认证陪玩的性别已锁定' : null,
                      prefixIcon: const Icon(
                        Icons.wc_rounded,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('保密')),
                      DropdownMenuItem(value: 1, child: Text('男')),
                      DropdownMenuItem(value: 2, child: Text('女')),
                    ],
                    onChanged: _saving || sexLocked
                        ? null
                        : (value) => setState(() => _sex = value ?? 0),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _city,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: '所在城市',
                      hintText: '例如：杭州',
                      prefixIcon: Icon(
                        Icons.location_on_outlined,
                        size: 19,
                        color: OriginColors.secondary,
                      ),
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (v) =>
                        (v?.trim().length ?? 0) > 64 ? '城市名称最多 64 个字符' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _bio,
                    enabled: !_saving,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: '个人简介',
                      hintText: '介绍一下你的常玩位置或上线时间…',
                      alignLabelWithHint: true,
                    ),
                    validator: (v) =>
                        (v?.trim().length ?? 0) > 100 ? '个人简介最多 100 个字符' : null,
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              TwitchNoticeBanner(
                message: _error!,
                tone: OriginColors.danger,
                icon: Icons.error_outline_rounded,
              ),
            ],
          ],
        ),
      ),
      bottom: TwitchBottomActionBar(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: PrimaryButton(
          label: _saving ? '正在保存…' : '保存资料',
          icon: Icons.check_rounded,
          onPressed: _saving ? null : () => _save(state),
        ),
      ),
    );
  }
}
