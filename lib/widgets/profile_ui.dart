import 'package:flutter/material.dart';

import '../core/companion_workspace_models.dart';
import '../core/models.dart';
import '../core/theme.dart';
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: .12),
            TwitchDiscoveryColors.cardGlass,
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: .42)),
        boxShadow: [
          const BoxShadow(
            color: Color(0x5204090D),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
          BoxShadow(color: accent.withValues(alpha: .10), blurRadius: 18),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: accent.withValues(alpha: .65), width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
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
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: TwitchDiscoveryColors.pillBg,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: TwitchDiscoveryColors.pillBorder),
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
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accent.withValues(alpha: .4)),
                ),
                child: Icon(Icons.swap_horiz_rounded, color: accent, size: 19),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '身份与工作区',
                  style: TextStyle(
                    color: Colors.white,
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
              color: TwitchDiscoveryColors.deckBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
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
    final accent = switch (workspace) {
      UserWorkspace.player => OriginColors.signal,
      UserWorkspace.companion => CompanionColors.accent,
    };
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: BorderRadius.circular(5),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? OriginColors.bgDeep
                      : onTap == null
                      ? OriginColors.muted
                      : accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (showVerified) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.verified_rounded,
                  color: selected ? OriginColors.bgDeep : accent,
                  size: 15,
                ),
              ],
            ],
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardGlass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: .52)),
        boxShadow: [
          const BoxShadow(
            color: Color(0x5204090D),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
          BoxShadow(color: accent.withValues(alpha: .12), blurRadius: 18),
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
              color: Colors.white,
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
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? badge;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : const Border(
                  bottom: BorderSide(color: TwitchDiscoveryColors.pillBorder),
                ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.pillBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: TwitchDiscoveryColors.pillBorder),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OriginColors.muted,
                      fontSize: 11,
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
              const Icon(
                Icons.chevron_right_rounded,
                color: OriginColors.muted,
              ),
          ],
        ),
      ),
    );
  }
}
