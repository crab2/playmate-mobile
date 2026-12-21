import 'package:flutter/material.dart';

import '../core/companion_workspace_models.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

class ProfileIdentityCard extends StatelessWidget {
  const ProfileIdentityCard({
    super.key,
    required this.avatar,
    required this.name,
    required this.idLabel,
    required this.statusLabel,
    required this.statusTone,
  });

  final Widget avatar;
  final String name;
  final String idLabel;
  final String statusLabel;
  final OrderTone statusTone;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isPlayerLime
              ? const [OriginColors.limeWash, OriginColors.surface]
              : const [OriginColors.mintWash, OriginColors.surface],
        ),
        border: Border.all(
          color: isPlayerLime
              ? OriginColors.limeSoftBorder
              : CompanionColors.softBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPlayerLime
                    ? OriginColors.signal
                    : CompanionColors.accent,
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: avatar,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: OriginColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: OriginColors.border),
                  ),
                  child: Text(
                    idLabel,
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          StatusPill(label: statusLabel, tone: statusTone),
        ],
      ),
    );
  }
}

class ProfileWorkspacePanel extends StatelessWidget {
  const ProfileWorkspacePanel({
    super.key,
    required this.description,
    required this.selectedWorkspace,
    this.onSelectPlayer,
    this.onSelectCompanion,
    this.companionVerified = false,
    this.footer,
    this.playerKey,
    this.companionKey,
  });

  final String description;
  final UserWorkspace selectedWorkspace;
  final VoidCallback? onSelectPlayer;
  final VoidCallback? onSelectCompanion;
  final bool companionVerified;
  final Widget? footer;
  final Key? playerKey;
  final Key? companionKey;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TwitchCard(
      backgroundColor: TwitchDiscoveryColors.cardGlass,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent == OriginColors.accent
                      ? OriginColors.limeSoft
                      : CompanionColors.soft,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: accent == OriginColors.accent
                        ? OriginColors.limeSoftBorder
                        : CompanionColors.softBorder,
                  ),
                ),
                child: Icon(
                  Icons.swap_horiz_rounded,
                  color: accent == OriginColors.accent
                      ? OriginColors.accentDeep
                      : CompanionColors.accentDeep,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '身份与工作区',
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: OriginColors.deck,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: OriginColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _WorkspaceOption(
                    key: playerKey,
                    label: '玩家',
                    workspace: UserWorkspace.player,
                    selected: selectedWorkspace == UserWorkspace.player,
                    onTap: onSelectPlayer,
                  ),
                ),
                Expanded(
                  child: _WorkspaceOption(
                    key: companionKey,
                    label: '陪玩',
                    workspace: UserWorkspace.companion,
                    selected: selectedWorkspace == UserWorkspace.companion,
                    onTap: onSelectCompanion,
                    showVerified: companionVerified,
                  ),
                ),
              ],
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: footer!),
          ],
        ],
      ),
    );
  }
}

class _WorkspaceOption extends StatelessWidget {
  const _WorkspaceOption({
    super.key,
    required this.label,
    required this.workspace,
    required this.selected,
    this.onTap,
    this.showVerified = false,
  });

  final String label;
  final UserWorkspace workspace;
  final bool selected;
  final VoidCallback? onTap;
  final bool showVerified;

  @override
  Widget build(BuildContext context) {
    final (fill, onFill, textTint) = switch (workspace) {
      UserWorkspace.player => (
        OriginColors.signal,
        OriginColors.ink,
        OriginColors.accent,
      ),
      UserWorkspace.companion => (
        CompanionColors.accent,
        Colors.white,
        CompanionColors.accentDeep,
      ),
    };
    return Semantics(
      button: true,
      selected: selected,
      child: TactilePressScale(
        pressedScale: 0.96,
        enabled: !selected && onTap != null,
        child: InkWell(
          onTap: selected ? null : onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? fill : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: selected && workspace == UserWorkspace.player
                  ? Border.all(color: OriginColors.limeBorder)
                  : null,
            ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? onFill
                      : onTap == null
                      ? OriginColors.muted
                      : textTint,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (showVerified) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.verified_rounded,
                  color: selected ? onFill : textTint,
                  size: 15,
                ),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class ProfileAccountPanel extends StatelessWidget {
  const ProfileAccountPanel({
    super.key,
    required this.title,
    required this.balance,
    required this.description,
    required this.icon,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  final String title;
  final int balance;
  final String description;
  final IconData icon;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPlayerLime
              ? OriginColors.limeSoftBorder
              : CompanionColors.softBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(icon, color: accent, size: 25),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '$balance',
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 34,
              height: 1.05,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: const TextStyle(color: OriginColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 19),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMenuAction extends StatelessWidget {
  const ProfileMenuAction({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.isLast = false,
    this.flat = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? badge;
  final bool isLast;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isPlayerLime = accent == OriginColors.accent;
    final iconColor = isPlayerLime
        ? OriginColors.accent
        : CompanionColors.accentDeep;
    final dividerColor = flat
        ? const Color(0xFFE3E8EF)
        : TwitchDiscoveryColors.pillBorder;
    return Material(
      type: flat ? MaterialType.transparency : MaterialType.canvas,
      color: flat ? null : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: flat ? BorderRadius.circular(10) : null,
        splashColor: flat ? accent.withValues(alpha: 0.06) : null,
        highlightColor: flat
            ? OriginColors.pressed.withValues(alpha: 0.35)
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: BoxConstraints(minHeight: flat ? 60 : 72),
              padding: EdgeInsets.symmetric(
                horizontal: flat ? 2 : 14,
                vertical: flat ? 12 : 11,
              ),
              decoration: flat || isLast
                  ? null
                  : BoxDecoration(
                      border: Border(bottom: BorderSide(color: dividerColor)),
                    ),
              child: Row(
                children: [
                  if (flat)
                    SizedBox(
                      width: 24,
                      child: Icon(icon, color: iconColor, size: 21),
                    )
                  else
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isPlayerLime
                            ? OriginColors.limeSoft
                            : CompanionColors.soft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isPlayerLime
                              ? OriginColors.limeSoftBorder
                              : CompanionColors.softBorder,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: isPlayerLime
                            ? OriginColors.accentDeep
                            : CompanionColors.accentDeep,
                        size: 20,
                      ),
                    ),
                  SizedBox(width: flat ? 11 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: OriginColors.text,
                            fontSize: flat ? 14.5 : 14,
                            fontWeight: flat ? FontWeight.w700 : FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: OriginColors.muted,
                            fontSize: flat ? 12 : 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (badge != null && badge! > 0)
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: OriginColors.hot,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        '$badge',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: flat ? 20 : 24,
                      color: flat
                          ? OriginColors.borderStrong
                          : OriginColors.muted,
                    ),
                ],
              ),
            ),
            if (flat && !isLast)
              Divider(
                height: 1,
                thickness: 0.85,
                indent: 37,
                endIndent: 2,
                color: dividerColor,
              ),
          ],
        ),
      ),
    );
  }
}
