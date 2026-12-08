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
    return '你好，我想$selectedScene$prefPart，麻烦帮我推荐合适方案或队友。';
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
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardGlass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: mint.withValues(alpha: selectedPrefs.isNotEmpty ? .58 : .34),
        ),
        boxShadow: [
          BoxShadow(
            color: mint.withValues(alpha: .08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 15,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '点选偏好 · 一键生成开场白',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey('${selectedScene}_${selectedPrefs.length}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: mint.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: mint.withValues(alpha: .42)),
                  ),
                  child: Text(
                    selectedPrefs.isEmpty
                        ? '推荐引导'
                        : '已选 ${selectedPrefs.length} 项',
                    style: const TextStyle(
                      color: mint,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SupportStepRail(activeStep: stepIndex),
          const SizedBox(height: 11),
          EdgeFadedFilterStrip(
            height: 36,
            children: [
              for (var i = 0; i < scenes.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                TactileFilterPill(
                  pillKey: Key('support-scene-$i'),
                  label: scenes[i],
                  selected: selectedScene == scenes[i],
                  selectedColor: mint,
                  selectedTextColor: OriginColors.bgDeep,
                  onTap: () => onSelectScene(scenes[i]),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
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
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1219),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: mint.withValues(alpha: .30)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1.5),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 14,
                    color: OriginColors.signal,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    child: Text(
                      prompt,
                      key: ValueKey(prompt),
                      style: const TextStyle(
                        color: Color(0xFFDCE7E4),
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          if (hasAvailableSeat || hasActiveReception)
            ShimmerActionButton(
              buttonKey: const Key('support-guided-cta'),
              label: hasActiveReception
                  ? '带偏好进入当前会话'
                  : (selectedPrefs.isEmpty ? '一键连线专属客服' : '带着需求立即派单'),
              icon: Icons.bolt_rounded,
              glintToken: glintToken,
              gradientColors: const [mint, OriginColors.signal],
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
                        foregroundColor: OriginColors.signal,
                        side: BorderSide(
                          color: OriginColors.signal.withValues(alpha: .55),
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

  static const _steps = ['1. 选偏好', '2. 连线客服', '3. 精准推荐'];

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
                height: 1.5,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: i <= activeStep
                    ? mint.withValues(alpha: .72)
                    : OriginColors.border,
              ),
            ),
          Flexible(
            flex: 0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: i <= activeStep
                    ? mint.withValues(alpha: .16)
                    : TwitchDiscoveryColors.pillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: i <= activeStep
                      ? mint.withValues(alpha: .58)
                      : TwitchDiscoveryColors.pillBorder,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _steps[i],
                  maxLines: 1,
                  style: TextStyle(
                    color: i <= activeStep ? mint : OriginColors.muted,
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: i <= activeStep
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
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
    const accent = OriginColors.signal;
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
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: .15)
                  : TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? accent.withValues(alpha: .82)
                    : TwitchDiscoveryColors.pillBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? Icons.check_rounded : Icons.add_rounded,
                  size: 13,
                  color: selected ? accent : OriginColors.muted,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : OriginColors.secondary,
                    fontSize: 11.5,
                    height: 1.1,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
