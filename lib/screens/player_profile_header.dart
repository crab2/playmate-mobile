import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/account/account_models.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/membership_models.dart';
import '../widgets/member_level_widgets.dart';
import '../widgets/origin_ui.dart';
import 'profile_edit_screen.dart';
import 'profile_identity_screen.dart';

class PlayerProfileHeader extends StatelessWidget {
  const PlayerProfileHeader({
    super.key,
    required this.profile,
    required this.onRetry,
    this.member,
  });

  final Future<AccountProfile> profile;
  final VoidCallback onRetry;
  final Future<MemberBenefits>? member;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return FutureBuilder<AccountProfile>(
      future: profile,
      builder: (context, snapshot) {
        final info = state.playerProfile;
        final name = state.playerDisplayName;
        final avatar = state.playerAvatarUrl;
        final demoAvatarBytes = state.demoAvatarBytes;
        final id = info?.id ?? state.currentUser?.id ?? '';
        final mobile = maskAccountMobile(
          info != null && info.mobile.isNotEmpty
              ? info.mobile
              : state.currentUser?.mobile ?? '',
        );
        final verified = state.realNameVerified;
        final accent = Theme.of(context).colorScheme.primary;
        final canEditProfile =
            info != null && snapshot.connectionState == ConnectionState.done;
        Future<void> openProfileEditor() async {
          if (!canEditProfile) return;
          final saved = await pushScreen<bool>(
            context,
            ProfileEditScreen(profile: info),
          );
          if (saved == true && context.mounted) {
            showOriginMessage(context, '个人资料已保存');
          }
        }
        final metaParts = [
          verified ? '已实名' : '待实名',
          if (mobile.isNotEmpty) mobile,
          if (info != null) info.gender,
          if (info != null && info.city.isNotEmpty) info.city,
          if (info != null && info.birthday.isNotEmpty) info.birthday,
        ].join('  ·  ');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [OriginColors.signal, OriginColors.accent],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '我的',
                    style: TextStyle(
                      color: OriginColors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                _HeaderActionLink(
                  icon: Icons.edit_outlined,
                  label: '编辑资料',
                  accent: OriginColors.accent,
                  onTap: canEditProfile ? openProfileEditor : null,
                ),
                const SizedBox(width: 4),
                _HeaderActionLink(
                  icon: verified
                      ? Icons.verified_user_outlined
                      : Icons.badge_outlined,
                  label: '身份',
                  accent: OriginColors.infoDeep,
                  onTap: () =>
                      pushScreen(context, const ProfileIdentityScreen()),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Semantics(
                      button: canEditProfile,
                      label: '编辑头像与个人资料',
                      child: GestureDetector(
                        onTap: canEditProfile ? openProfileEditor : null,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: verified
                                      ? OriginColors.accent
                                      : OriginColors.borderInput,
                                  width: 1.6,
                                ),
                              ),
                              child: ClipOval(
                                child: demoAvatarBytes != null
                                    ? Image.memory(
                                        demoAvatarBytes,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        gaplessPlayback: true,
                                        semanticLabel: '用户头像',
                                      )
                                    : avatar.startsWith('http://') ||
                                          avatar.startsWith('https://')
                                    ? OriginMedia(
                                        url: avatar,
                                        width: 60,
                                        height: 60,
                                        placeholderIcon: Icons.person_outline,
                                        semanticLabel: '用户头像',
                                      )
                                    : Container(
                                        alignment: Alignment.center,
                                        color: accent.withValues(alpha: .12),
                                        child: Text(
                                          name.characters.first,
                                          style: TextStyle(
                                            fontSize: 24,
                                            color: accent,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            if (canEditProfile)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: OriginColors.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: OriginColors.border,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera_outlined,
                                    size: 12,
                                    color: OriginColors.text,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OriginColors.text,
                                    fontSize: 21,
                                    height: 1.2,
                                    letterSpacing: -0.3,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              if (verified) ...[
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 17,
                                  color: OriginColors.info,
                                ),
                              ],
                              if (member case final memberFuture?)
                                FutureBuilder<MemberBenefits>(
                                  future: memberFuture,
                                  builder: (context, memberSnap) {
                                    final data = memberSnap.data;
                                    if (data == null || data.levelCode <= 0) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(left: 6),
                                      child: MemberBadge(
                                        member: data.summaryIdentity,
                                        iconSize: 20,
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (id.isNotEmpty)
                                Text(
                                  'ID $id',
                                  style: const TextStyle(
                                    color: OriginColors.muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6.5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: verified
                                      ? OriginColors.infoSoft
                                      : OriginColors.warningSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  verified ? '实名认证' : '待实名',
                                  style: TextStyle(
                                    color: verified
                                        ? OriginColors.infoDeep
                                        : OriginColors.warning,
                                    fontSize: 10.5,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        metaParts,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (info != null) ...[
                        if (info.favoriteGames.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '常玩 · ${info.favoriteGames.join('、')}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OriginColors.accentDeep,
                                fontSize: 12,
                                height: 1.35,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          info.bio.isEmpty ? '暂未填写个人简介' : info.bio,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: info.bio.isEmpty
                                ? OriginColors.muted
                                : OriginColors.secondary,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (snapshot.connectionState != ConnectionState.done &&
                    info == null) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ] else if (snapshot.hasError) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${snapshot.error}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton(onPressed: onRetry, child: const Text('重试')),
                    ],
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HeaderActionLink extends StatelessWidget {
  const _HeaderActionLink({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        splashColor: accent.withValues(alpha: 0.08),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: enabled ? accent : OriginColors.muted,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: enabled ? OriginColors.text : OriginColors.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
