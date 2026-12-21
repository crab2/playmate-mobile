import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/account/account_models.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/membership_models.dart';
import '../widgets/member_level_widgets.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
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
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _HeaderActionPill(
                  icon: Icons.edit_outlined,
                  label: '编辑资料',
                  accent: OriginColors.accent,
                  onTap: canEditProfile ? openProfileEditor : null,
                ),
                const SizedBox(width: 6),
                _HeaderActionPill(
                  icon: verified
                      ? Icons.verified_user_outlined
                      : Icons.badge_outlined,
                  label: '身份',
                  accent: TwitchDiscoveryColors.supportMint,
                  onTap: () =>
                      pushScreen(context, const ProfileIdentityScreen()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF3FCD6), OriginColors.surface],
                ),
                border: Border.all(color: OriginColors.limeSoftBorder),
                boxShadow: const [
                  BoxShadow(
                    color: OriginColors.cardShadow,
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                  BoxShadow(
                    color: OriginColors.cardShadowSoft,
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                                width: 56,
                                height: 56,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: verified
                                        ? OriginColors.accentLight
                                        : OriginColors.borderStrong,
                                    width: 2.0,
                                  ),
                                  boxShadow: verified
                                      ? const [
                                          BoxShadow(
                                            color: OriginColors.limeGlow,
                                            blurRadius: 12,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: ClipOval(
                                  child: demoAvatarBytes != null
                                      ? Image.memory(
                                          demoAvatarBytes,
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                          semanticLabel: '用户头像',
                                        )
                                      : avatar.startsWith('http://') ||
                                            avatar.startsWith('https://')
                                      ? OriginMedia(
                                          url: avatar,
                                          width: 52,
                                          height: 52,
                                          placeholderIcon: Icons.person_outline,
                                          semanticLabel: '用户头像',
                                        )
                                      : Container(
                                          alignment: Alignment.center,
                                          color: accent.withValues(alpha: .16),
                                          child: Text(
                                            name.characters.first,
                                            style: TextStyle(
                                              fontSize: 22,
                                              color: accent,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              if (canEditProfile)
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: TwitchDiscoveryColors.cardBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: TwitchDiscoveryColors.pillBorder,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 11,
                                      color: OriginColors.text,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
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
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                if (verified) ...[
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                    color: OriginColors.info,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (id.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: OriginColors.surface,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: TwitchDiscoveryColors.pillBorder,
                                      ),
                                    ),
                                    child: Text(
                                      'ID $id',
                                      style: const TextStyle(
                                        color: OriginColors.secondary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: verified
                                        ? OriginColors.infoSoft
                                        : OriginColors.warningSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: verified
                                          ? OriginColors.infoBorder
                                          : OriginColors.warningBorder,
                                    ),
                                  ),
                                  child: Text(
                                    verified ? '实名认证' : '待实名',
                                    style: TextStyle(
                                      color: verified
                                          ? OriginColors.infoDeep
                                          : OriginColors.warning,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (member case final memberFuture?)
                                  FutureBuilder<MemberBenefits>(
                                    future: memberFuture,
                                    builder: (context, memberSnap) {
                                      final data = memberSnap.data;
                                      if (data == null || data.levelCode <= 0) {
                                        return const SizedBox.shrink();
                                      }
                                      return MemberBadge(
                                        member: data.summaryIdentity,
                                        iconSize: 20,
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: OriginColors.surface.withValues(alpha: .88),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: OriginColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metaParts,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 11.5,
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
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            info.bio.isEmpty ? '暂未填写个人简介' : info.bio,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.muted,
                              fontSize: 12,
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
            ),
          ],
        );
      },
    );
  }
}

class _HeaderActionPill extends StatelessWidget {
  const _HeaderActionPill({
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
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: enabled
                  ? TwitchDiscoveryColors.pillBorder
                  : OriginColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: enabled ? accent : OriginColors.muted,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: enabled ? OriginColors.text : OriginColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
