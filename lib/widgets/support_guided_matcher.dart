import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'discovery_interactions.dart';
import 'twitch_discovery_ui.dart';

/// 客服子模块「操作诱导交互」面板：
/// - 通过 3 步状态导轨（选偏好 → 连线客服 → 极速配对）降低首句开口门槛；
/// - 点选场景与游戏偏好标签时实时拼装对话气泡并触发主按钮流光暗示，自然引导玩家一键发起连线。
class SupportGuidedMatcher extends StatelessWidget {
  const SupportGuidedMatcher({
    super.key,
    required this.selectedScene,
    required this.selectedPrefs,
    required this.onSelectScene,
    required this.onTogglePref,
    required this.onSubmit,
    required this.glintToken,
    required this.busy,
    required this.hasAvailableSeat,
    required this.hasActiveReception,
    this.onBrowseServices,
  });

  static const scenes = <String>['上分搞物资', '颜值陪玩', '唠嗑娱乐', '网红达人'];

  static const preferences = <String>[
    '三角洲',
    '王者荣耀',
    '无畏契约',
    'Apex 英雄',
    '绝地求生',
    '永劫无间',
  ];

  final String selectedScene;
  final Set<String> selectedPrefs;
  final ValueChanged<String> onSelectScene;
  final ValueChanged<String> onTogglePref;
  final ValueChanged<String> onSubmit;
  final int glintToken;
  final bool busy;
  final bool hasAvailableSeat;
  final bool hasActiveReception;
  final VoidCallback? onBrowseServices;

  String composePrompt() {
    final prefPart = selectedPrefs.isEmpty
        ? ''
        : '，偏爱「${selectedPrefs.join(' · ')}」';
    return '你好，我想$selectedScene$prefPart，麻烦帮我推荐合适方案或陪玩。';
  }

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    final prompt = composePrompt();
    final stepIndex = hasActiveReception
        ? 2
        : (selectedPrefs.isNotEmpty ? 1 : 0);

    return Container(
      key: const Key('support-guided-matcher'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selectedPrefs.isNotEmpty
              ? OriginColors.infoBorder
              : OriginColors.border,
        ),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '点选偏好 · 一键生成开场白',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey('${selectedScene}_${selectedPrefs.length}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: OriginColors.infoSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: OriginColors.infoBorder),
                  ),
                  child: Text(
                    selectedPrefs.isEmpty
                        ? '推荐引导'
                        : '已选 ${selectedPrefs.length} 项',
                    style: const TextStyle(
                      color: mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SupportStepRail(activeStep: stepIndex),
          const SizedBox(height: 12),
          EdgeFadedFilterStrip(
            height: 34,
            children: [
              for (var i = 0; i < scenes.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                _SceneChip(
                  chipKey: Key('support-scene-$i'),
                  label: scenes[i],
                  selected: selectedScene == scenes[i],
                  onTap: () => onSelectScene(scenes[i]),
                ),
              ],
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (var i = 0; i < preferences.length; i++)
                _QuickPrefTag(
                  tagKey: Key('support-pref-$i'),
                  label: preferences[i],
                  selected: selectedPrefs.contains(preferences[i]),
                  onTap: () => onTogglePref(preferences[i]),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: OriginColors.mintWash,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: OriginColors.infoBorder),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              child: Text(
                prompt,
                key: ValueKey(prompt),
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 12.5,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (hasAvailableSeat || hasActiveReception)
            ShimmerActionButton(
              buttonKey: const Key('support-guided-cta'),
              label: hasActiveReception
                  ? '带偏好进入当前会话'
                  : (selectedPrefs.isEmpty ? '一键连线专属客服' : '带着需求立即派单'),
              glintToken: glintToken,
              height: 48,
              gradientColors: const [mint, Color(0xFF14B8A6)],
              foregroundColor: Colors.white,
              onPressed: busy ? null : () => onSubmit(prompt),
            )
          else
            Row(
              children: [
                Expanded(
                  child: ShimmerActionButton(
                    buttonKey: const Key('support-guided-cta'),
                    label: '当前席位忙碌 · 稍后重试',
                    icon: Icons.schedule_rounded,
                    glintToken: glintToken,
                    onPressed: null,
                  ),
                ),
                if (onBrowseServices != null) ...[
                  const SizedBox(width: 8),
                  TactilePressScale(
                    child: OutlinedButton(
                      onPressed: onBrowseServices,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(84, 46),
                        foregroundColor: OriginColors.accent,
                        side: BorderSide(
                          color: OriginColors.accent.withValues(alpha: .48),
                        ),
                      ),
                      child: const Text('先看服务'),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _SupportStepRail extends StatelessWidget {
  const _SupportStepRail({required this.activeStep});

  final int activeStep;

  static const _steps = ['选偏好', '连线客服', '极速配对'];

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: i <= activeStep
                    ? mint.withValues(alpha: .55)
                    : TwitchDiscoveryColors.pillBorder,
              ),
            ),
          Flexible(
            flex: 0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i <= activeStep ? mint : TwitchDiscoveryColors.pillBg,
                    shape: BoxShape.circle,
                    border: i <= activeStep
                        ? null
                        : Border.all(color: TwitchDiscoveryColors.pillBorder),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: i <= activeStep
                          ? Colors.white
                          : OriginColors.secondary,
                      fontSize: 10,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  _steps[i],
                  maxLines: 1,
                  style: TextStyle(
                    color: i <= activeStep ? mint : OriginColors.muted,
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: i <= activeStep
                        ? FontWeight.w700
                        : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SceneChip extends StatelessWidget {
  const _SceneChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return TactilePressScale(
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: chipKey,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6.5),
            decoration: BoxDecoration(
              color: selected ? mint : OriginColors.raised,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? mint : OriginColors.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : OriginColors.secondary,
                fontSize: 12,
                height: 1.15,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickPrefTag extends StatelessWidget {
  const _QuickPrefTag({
    required this.tagKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tagKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return TactilePressScale(
      pressedScale: 0.93,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: tagKey,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 11.5, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? OriginColors.infoSoft : OriginColors.raised,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? OriginColors.infoBorder : OriginColors.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? mint : OriginColors.secondary,
                fontSize: 12,
                height: 1.15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
