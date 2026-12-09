import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/account/account_models.dart';
import '../features/account/avatar_image.dart';
import '../features/account/profile_text.dart';
import '../features/auth/auth_models.dart';
import '../widgets/account/avatar_crop_dialog.dart';
import '../widgets/account/avatar_source_sheet.dart';
import '../widgets/account/birthday_picker_sheet.dart';
import '../widgets/account/favorite_games_selector.dart';
import '../widgets/account/profile_avatar_bar.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

enum ProfileEditMode { edit, onboarding }

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({
    super.key,
    this.profile,
    this.mode = ProfileEditMode.edit,
  });

  final AccountProfile? profile;
  final ProfileEditMode mode;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  AccountProfile? _baseline;
  AccountProfile? _draft;
  bool _profileLoading = false;
  bool _profileLoadFailed = false;

  List<FavoriteGameOption> _favoriteGameOptions = const [];
  bool _favoriteGamesLoading = false;
  bool _favoriteGamesError = false;

  PendingAvatarUpload? _pendingAvatar;
  bool _avatarInspecting = false;
  bool _avatarUploading = false;
  bool _saving = false;
  bool _checking = false;
  String? _saveError;
  Map<String, dynamic>? _unresolved;

  int _generation = 0;
  bool _submitting = false;
  bool _initialized = false;

  bool get _editing => widget.mode == ProfileEditMode.edit;

  bool get _fieldsDisabled => _saving || _checking || _unresolved != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final state = ClubScope.of(context);
    final initial = widget.profile ?? state.playerProfile;
    if (initial != null) {
      _applyInitialProfile(initial);
    } else {
      _loadProfile(state);
    }
    final cachedGames = state.cachedFavoriteGameOptions;
    if (cachedGames != null) {
      _favoriteGameOptions = cachedGames;
    } else {
      _loadFavoriteGames(state);
    }
  }

  @override
  void dispose() {
    _generation++;
    _nameController.dispose();
    _cityController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _applyInitialProfile(AccountProfile profile) {
    _baseline = profile;
    _draft = profile;
    _syncControllersFrom(profile);
  }

  void _syncControllersFrom(AccountProfile profile) {
    _nameController.text = profile.nickname;
    _cityController.text = profile.city;
    _bioController.text = profile.bio;
  }

  Future<void> _loadProfile(ClubState state) async {
    final version = ++_generation;
    setState(() {
      _profileLoading = true;
      _profileLoadFailed = false;
    });
    try {
      final profile = await state.readPlayerProfile();
      if (!mounted || version != _generation) return;
      setState(() {
        _profileLoading = false;
        _profileLoadFailed = false;
        _applyInitialProfile(profile);
      });
    } catch (_) {
      if (!mounted || version != _generation) return;
      setState(() {
        _profileLoading = false;
        _profileLoadFailed = true;
      });
    }
  }

  Future<void> _loadFavoriteGames(ClubState state, {bool force = false}) async {
    final version = _generation;
    setState(() {
      _favoriteGamesLoading = true;
      _favoriteGamesError = false;
    });
    try {
      final options = await state.readFavoriteGameOptions(force: force);
      if (!mounted || version != _generation) return;
      setState(() {
        _favoriteGameOptions = options;
        _favoriteGamesLoading = false;
        _favoriteGamesError = false;
      });
    } catch (_) {
      if (!mounted || version != _generation) return;
      setState(() {
        _favoriteGamesLoading = false;
        _favoriteGamesError = true;
      });
    }
  }

  AccountProfile _currentDraft(AccountProfile draft) => draft.copyWith(
    nickname: _nameController.text,
    city: _cityController.text,
    bio: _bioController.text,
  );

  bool _isBirthdayLocked(ClubState state, AccountProfile baseline) =>
      state.playerProfile?.birthday.isNotEmpty == true ||
      baseline.birthday.isNotEmpty;

  bool _isSexLocked(ClubState state, AccountProfile baseline) =>
      state.profileSexLocked || baseline.playmate;

  String _effectiveBirthday(
    ClubState state,
    AccountProfile baseline,
    AccountProfile draft,
  ) {
    final serverBirthday = state.playerProfile?.birthday ?? baseline.birthday;
    if (_isBirthdayLocked(state, baseline) ||
        draft.birthday == baseline.birthday) {
      return serverBirthday;
    }
    return draft.birthday;
  }

  Map<String, dynamic> _buildPatch(
    ClubState state,
    AccountProfile baseline,
    AccountProfile draft,
  ) {
    final current = _currentDraft(draft);
    final sexLocked = _isSexLocked(state, baseline);
    final birthdayLocked = _isBirthdayLocked(state, baseline);
    final serverBirthday = state.playerProfile?.birthday ?? baseline.birthday;
    final effectiveBase = baseline.copyWith(birthday: serverBirthday);
    final effectiveDraft = current.copyWith(
      birthday: _effectiveBirthday(state, baseline, current),
    );
    return buildAccountProfilePatch(
      effectiveBase,
      effectiveDraft,
      sexLocked: sexLocked,
      birthdayLocked: birthdayLocked,
    );
  }

  void _toggleGame(String code) {
    final draft = _draft;
    if (draft == null || _fieldsDisabled) return;
    final selected = resolveFavoriteGameCodes(draft, _favoriteGameOptions);
    final next = Set<String>.of(selected);
    if (next.contains(code)) {
      next.remove(code);
    } else if (next.length < profileMaxFavoriteGames) {
      next.add(code);
    } else {
      showOriginMessage(context, '常玩游戏最多选择 $profileMaxFavoriteGames 个');
      return;
    }
    setState(() {
      _saveError = null;
      _draft = _currentDraft(draft).copyWith(
        favoriteGameCodes: next.toList(),
        favoriteGames: const [],
      );
    });
  }

  Future<void> _selectGender() async {
    final draft = _draft;
    if (draft == null || _fieldsDisabled) return;
    final selected = await showTwitchOptionSheet<int>(
      context,
      title: '选择性别',
      selected: draft.sex,
      options: const {0: '保密', 1: '男', 2: '女'},
    );
    if (!mounted || selected == null) return;
    setState(() {
      _saveError = null;
      _draft = _currentDraft(draft).copyWith(sex: selected);
    });
  }

  Future<void> _selectBirthday(ClubState state) async {
    final baseline = _baseline;
    final draft = _draft;
    if (baseline == null ||
        draft == null ||
        _fieldsDisabled ||
        _isBirthdayLocked(state, baseline)) {
      return;
    }
    final currentBirthday = _effectiveBirthday(state, baseline, draft);
    final result = await showBirthdayPickerSheet(
      context,
      initialValue: currentBirthday,
    );
    if (!mounted || result == null) return;
    setState(() {
      _saveError = null;
      _draft = _currentDraft(
        draft,
      ).copyWith(birthday: result.cleared ? '' : (result.value ?? ''));
    });
  }

  Future<AvatarImageSource?> _pickAndInspectAvatar(ClubState state) async {
    final picked = await pickAvatarImage(context, state.chatImagePicker);
    if (picked == null || !mounted) return null;
    return inspectAvatarImage(
      bytes: picked.bytes,
      fileName: picked.fileName,
      declaredMimeType: picked.mimeType,
    );
  }

  Future<void> _handleAvatarAction(ClubState state) async {
    if (_fieldsDisabled || _avatarInspecting) return;
    final version = ++_generation;
    AvatarImageSource? source = _pendingAvatar?.source;
    if (source == null) {
      setState(() => _avatarInspecting = true);
      try {
        source = await _pickAndInspectAvatar(state);
      } on AvatarImageValidationException catch (e) {
        if (mounted && version == _generation) {
          showOriginMessage(context, e.message);
        }
        return;
      } catch (_) {
        if (mounted && version == _generation) {
          showOriginMessage(context, '头像图片无法读取，请重新选择');
        }
        return;
      } finally {
        if (mounted && version == _generation) {
          setState(() => _avatarInspecting = false);
        }
      }
    }
    if (!mounted || version != _generation || source == null) return;
    final cropped = await showAvatarCropEditor(
      context,
      initialSource: source,
      onChooseAnother: () => _pickAndInspectAvatar(state),
    );
    if (!mounted || version != _generation || cropped == null) return;
    setState(() {
      _pendingAvatar = cropped;
      _saveError = null;
    });
    showOriginMessage(context, '头像已裁切，请点击“保存资料”后生效');
  }

  bool _isUncertainWriteError(Object error) {
    if (error is! ApiError) return false;
    return error.kind == ApiErrorKind.network ||
        error.kind == ApiErrorKind.timeout ||
        error.kind == ApiErrorKind.protocol ||
        (error.status ?? 0) >= 500;
  }

  Future<void> _save(ClubState state) async {
    final baseline = _baseline;
    final draft = _draft;
    if (baseline == null ||
        draft == null ||
        _submitting ||
        _unresolved != null) {
      return;
    }
    final patch = _buildPatch(state, baseline, draft);
    final hasChanges = patch.isNotEmpty || _pendingAvatar != null;
    if (!hasChanges) return;

    final nicknameChanged = patch.containsKey('nickname');
    if (nicknameChanged && !isProfileNicknameValid(_nameController.text)) {
      setState(() => _saveError = '请检查昵称长度');
      return;
    }
    final cityPatch = patch['city'];
    if (cityPatch is String && cityPatch.length > profileCityMaxLength) {
      setState(() => _saveError = '城市名称最多 $profileCityMaxLength 个字符');
      return;
    }
    final bioPatch = patch['bio'];
    if (bioPatch is String && bioPatch.length > profileBioMaxLength) {
      setState(() => _saveError = '个人简介不能超过 $profileBioMaxLength 字');
      return;
    }
    final birthdayPatch = patch['birthday'];
    if (birthdayPatch is String && !isValidProfileBirthday(birthdayPatch)) {
      setState(() => _saveError = '请选择有效的生日，日期不能早于 1900 年或晚于今天');
      return;
    }

    final version = _generation;
    bool isCurrent() => mounted && version == _generation;
    _submitting = true;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    var patchToSave = Map<String, dynamic>.of(patch);
    var submitted = false;
    try {
      final pending = _pendingAvatar;
      if (pending != null) {
        setState(() => _avatarUploading = true);
        final uploadedUrl = await state.uploadPlayerAvatar(
          bytes: pending.bytes,
          fileName: pending.fileName,
          mimeType: pending.mimeType,
        );
        if (!isCurrent()) return;
        patchToSave = {...patchToSave, 'avatar': uploadedUrl};
        setState(() {
          _draft = _currentDraft(_draft!).copyWith(avatarUrl: uploadedUrl);
          _pendingAvatar = null;
          _avatarUploading = false;
        });
      }
      submitted = true;
      await state.savePlayerProfilePatch(baseline, patchToSave);
      if (!mounted || version != _generation) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!isCurrent()) return;
      if (submitted && _isUncertainWriteError(error)) {
        setState(() {
          _unresolved = patchToSave;
          _saveError = '暂时无法确认资料是否已保存，请先核对结果。';
        });
      } else {
        setState(() {
          _saveError = error is ApiError
              ? error.message
              : '保存个人资料失败，请稍后重试';
        });
      }
    } finally {
      _submitting = false;
      if (isCurrent()) {
        setState(() {
          _saving = false;
          _avatarUploading = false;
        });
      }
    }
  }

  Future<void> _checkSaveResult(ClubState state) async {
    final unresolved = _unresolved;
    final baseline = _baseline;
    if (unresolved == null || baseline == null || _submitting) return;
    final version = _generation;
    _submitting = true;
    setState(() => _checking = true);
    try {
      final latest = await state.readPlayerProfile();
      if (!mounted || version != _generation) return;
      if (unresolved.containsKey('birthday') && !latest.birthdayKnown) {
        setState(() => _saveError = '当前服务未返回生日，暂时无法核对保存结果');
        return;
      }
      final sexLocked = _isSexLocked(state, latest);
      final target = applyAccountProfilePatch(
        latest,
        unresolved,
        options: _favoriteGameOptions,
      );
      final remaining = buildAccountProfilePatch(
        latest,
        target,
        sexLocked: sexLocked,
        birthdayLocked: latest.birthday.isNotEmpty,
      );
      if (remaining.isEmpty) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _baseline = latest;
          _draft = target;
          _syncControllersFrom(target);
          _unresolved = null;
          _saveError = '部分资料还未保存，可以再次提交。';
        });
      }
    } catch (_) {
      if (mounted && version == _generation) {
        setState(() => _saveError = '暂时无法核对资料，请稍后重试。');
      }
    } finally {
      _submitting = false;
      if (mounted && version == _generation) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final title = _editing ? '编辑个人资料' : '完善个人资料';
    final baseline = _baseline;
    final draft = _draft;

    if (!state.authenticated ||
        (baseline != null &&
            state.isLive &&
            state.currentUser?.id != baseline.id)) {
      return DetailScaffold(
        title: title,
        scene: BackdropScene.profile,
        body: const Center(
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

    final rawMobile = baseline != null && baseline.mobile.isNotEmpty
        ? baseline.mobile
        : state.currentUser?.mobile ?? '';
    final maskedMobile = maskAccountMobile(rawMobile);
    final subtitle = maskedMobile.isNotEmpty ? '绑定手机号：$maskedMobile' : '未绑定手机号';

    if (baseline == null || draft == null) {
      return DetailScaffold(
        title: title,
        subtitle: subtitle,
        scene: BackdropScene.profile,
        body: Center(
          child: Padding(
            padding: pagePadding,
            child: TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_profileLoading)
                    const CircularProgressIndicator()
                  else
                    const Icon(
                      Icons.error_outline_rounded,
                      color: OriginColors.warning,
                      size: 30,
                    ),
                  const SizedBox(height: 12),
                  Text(
                    _profileLoading ? '正在加载个人资料…' : '暂时无法加载个人资料',
                    style: const TextStyle(
                      color: OriginColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottom: TwitchBottomActionBar(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(_editing ? '取消' : '暂不填写'),
                ),
              ),
              if (!_profileLoading && _profileLoadFailed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryButton(
                    label: '重新加载',
                    onPressed: () => _loadProfile(state),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final sexLocked = _isSexLocked(state, baseline);
    final birthdayLocked = _isBirthdayLocked(state, baseline);
    final effectiveBirthday = _effectiveBirthday(state, baseline, draft);
    final patch = _buildPatch(state, baseline, draft);
    final nicknameLength = countProfileCharacters(_nameController.text);
    final nicknameChanged = patch.containsKey('nickname');
    final nicknameValid =
        !nicknameChanged || isProfileNicknameValid(_nameController.text);
    final bioLength = _bioController.text.length;
    final bioTooLong = bioLength > profileBioMaxLength;
    final selectedGameCodes = resolveFavoriteGameCodes(
      draft,
      _favoriteGameOptions,
    );
    final hasChanges = patch.isNotEmpty || _pendingAvatar != null;
    final saveDisabled = _fieldsDisabled || _avatarInspecting || !hasChanges;
    final saveLabel = _avatarUploading
        ? '头像上传中…'
        : _saving
        ? '保存中…'
        : _avatarInspecting
        ? '头像读取中…'
        : '保存资料';

    return PopScope(
      canPop: !_saving && !_checking,
      child: DetailScaffold(
        title: title,
        subtitle: subtitle,
        scene: BackdropScene.profile,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            ProfileAvatarBar(
              nickname: _nameController.text,
              avatarUrl: draft.avatarUrl,
              pendingAvatar: _pendingAvatar,
              demoAvatarBytes: state.demoAvatarBytes,
              inspecting: _avatarInspecting,
              disabled: _fieldsDisabled || _avatarInspecting,
              onChangeAvatar: () => _handleAvatarAction(state),
            ),
            const SizedBox(height: 14),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FieldLabel(
                    label: '昵称',
                    trailing: '$nicknameLength/$profileNicknameMaxCharacters',
                    invalid: nicknameChanged && !nicknameValid,
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('profile-nickname-field'),
                    controller: _nameController,
                    enabled: !_fieldsDisabled,
                    inputFormatters: const [ProfileNicknameInputFormatter()],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _saveError = null),
                    decoration: const InputDecoration(
                      hintText:
                          '$profileNicknameMinCharacters–$profileNicknameMaxCharacters 个字符',
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(
                    label: '性别',
                    trailing: sexLocked ? '由俱乐部维护' : null,
                  ),
                  const SizedBox(height: 6),
                  _SelectorBox(
                    key: const Key('profile-gender-field'),
                    value: draft.gender,
                    placeholder: '选择性别',
                    locked: sexLocked,
                    disabled: _fieldsDisabled || sexLocked,
                    onTap: _selectGender,
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel(label: '所在城市'),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('profile-city-field'),
                    controller: _cityController,
                    enabled: !_fieldsDisabled,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _saveError = null),
                    decoration: const InputDecoration(hintText: '输入城市名称'),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(
                    label: '生日',
                    trailing: birthdayLocked ? '修改请联系客服' : null,
                  ),
                  const SizedBox(height: 6),
                  _SelectorBox(
                    key: const Key('profile-birthday-field'),
                    leadingIcon: Icons.calendar_today_outlined,
                    value: effectiveBirthday,
                    placeholder: '选择日期',
                    locked: birthdayLocked,
                    disabled: _fieldsDisabled || birthdayLocked,
                    onTap: () => _selectBirthday(state),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(
                    label: '常玩游戏',
                    trailing:
                        '${selectedGameCodes.length}/$profileMaxFavoriteGames',
                  ),
                  const SizedBox(height: 6),
                  FavoriteGamesSelector(
                    options: _favoriteGameOptions,
                    selectedCodes: selectedGameCodes,
                    loading: _favoriteGamesLoading,
                    hasError: _favoriteGamesError,
                    disabled: _fieldsDisabled,
                    onRetry: () => _loadFavoriteGames(state, force: true),
                    onToggle: _toggleGame,
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(
                    label: '个人简介',
                    trailing: '$bioLength/$profileBioMaxLength',
                    invalid: bioTooLong,
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('profile-bio-field'),
                    controller: _bioController,
                    enabled: !_fieldsDisabled,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: profileBioMaxLength,
                    buildCounter:
                        (
                          _, {
                          required currentLength,
                          required isFocused,
                          required maxLength,
                        }) => null,
                    onChanged: (_) => setState(() => _saveError = null),
                    decoration: const InputDecoration(
                      hintText: '介绍一下自己',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
        bottom: TwitchBottomActionBar(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_saveError != null) ...[
                TwitchNoticeBanner(
                  message: _saveError!,
                  tone: OriginColors.danger,
                  icon: Icons.error_outline_rounded,
                ),
                if (_unresolved != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('profile-confirm-save-btn'),
                    onPressed: _checking ? null : () => _checkSaveResult(state),
                    icon: const Icon(Icons.fact_check_outlined, size: 17),
                    label: Text(_checking ? '正在核对保存结果…' : '核对保存结果'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 42),
                      foregroundColor: OriginColors.signal,
                      side: BorderSide(
                        color: OriginColors.signal.withValues(alpha: .55),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('profile-cancel-btn'),
                      onPressed: _saving || _checking
                          ? null
                          : () => Navigator.pop(context, false),
                      child: Text(_editing ? '取消' : '暂不填写'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                      key: const Key('profile-save-btn'),
                      label: saveLabel,
                      icon: Icons.check_rounded,
                      onPressed: saveDisabled ? null : () => _save(state),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.label,
    this.trailing,
    this.invalid = false,
  });

  final String label;
  final String? trailing;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null && trailing!.isNotEmpty)
          Text(
            trailing!,
            style: TextStyle(
              color: invalid ? OriginColors.danger : OriginColors.muted,
              fontSize: 12,
              fontWeight: invalid ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }
}

class _SelectorBox extends StatelessWidget {
  const _SelectorBox({
    super.key,
    required this.value,
    required this.placeholder,
    required this.locked,
    required this.disabled,
    required this.onTap,
    this.leadingIcon,
  });

  final String value;
  final String placeholder;
  final bool locked;
  final bool disabled;
  final VoidCallback onTap;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final hasValue = value.trim().isNotEmpty;
    return Material(
      color: locked || disabled
          ? OriginColors.raised.withValues(alpha: .7)
          : TwitchDiscoveryColors.pillBg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: locked
                  ? OriginColors.border
                  : TwitchDiscoveryColors.pillBorder,
            ),
          ),
          child: Row(
            children: [
              if (leadingIcon != null) ...[
                Icon(
                  leadingIcon,
                  size: 17,
                  color: locked || disabled
                      ? OriginColors.muted
                      : OriginColors.secondary,
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  hasValue ? value : placeholder,
                  style: TextStyle(
                    color: hasValue
                        ? (locked ? OriginColors.secondary : OriginColors.text)
                        : OriginColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (!locked)
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: disabled ? OriginColors.muted : OriginColors.secondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
