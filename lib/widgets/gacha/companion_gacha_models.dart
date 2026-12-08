import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/theme.dart';
import '../twitch_discovery_ui.dart';

/// 首页「在线陪玩」随机抽卡提示词配置。
class CompanionGachaPrompt {
  const CompanionGachaPrompt({
    required this.id,
    required this.label,
    required this.tagline,
    required this.badge,
    required this.icon,
    required this.accentColor,
    required this.secondaryColor,
    required this.keywords,
  });

  final String id;
  final String label;
  final String tagline;
  final String badge;
  final IconData icon;
  final Color accentColor;
  final Color secondaryColor;
  final List<String> keywords;
}

/// 提示词池与抽卡匹配策略。
abstract final class CompanionGachaCatalog {
  static const int visiblePromptCount = 4;
  static const int drawCardCount = 3;

  static const prompts = <CompanionGachaPrompt>[
    CompanionGachaPrompt(
      id: 'beauty',
      label: '美女陪玩',
      tagline: '甜美开麦 · 氛围拉满',
      badge: '心动严选',
      icon: Icons.auto_awesome_rounded,
      accentColor: Color(0xFFFF5C9A),
      secondaryColor: TwitchDiscoveryColors.violet,
      keywords: ['轻松', '陪伴', '语音', '温柔', '友好'],
    ),
    CompanionGachaPrompt(
      id: 'mentor',
      label: '萌新导师',
      tagline: '耐心教学 · 拒绝压力',
      badge: '导师认证',
      icon: Icons.school_rounded,
      accentColor: OriginColors.info,
      secondaryColor: OriginColors.cyan,
      keywords: ['耐心', '新手', '复盘', '教学', '拆解', '指导'],
    ),
    CompanionGachaPrompt(
      id: 'voice',
      label: '声控福利',
      tagline: '质感声线 · 沉浸连麦',
      badge: '声线暴击',
      icon: Icons.graphic_eq_rounded,
      accentColor: Color(0xFFC49BFF),
      secondaryColor: Color(0xFFFF5C9A),
      keywords: ['语音', '报点', '沟通', '节奏', '陪伴'],
    ),
    CompanionGachaPrompt(
      id: 'commander',
      label: '战术指挥',
      tagline: '精准报点 · 掌控全局',
      badge: '王牌指挥',
      icon: Icons.radar_rounded,
      accentColor: OriginColors.signal,
      secondaryColor: OriginColors.info,
      keywords: ['落点', '转点', '路线', '决策', '攻防', '战术'],
    ),
    CompanionGachaPrompt(
      id: 'carry',
      label: '上分大腿',
      tagline: '火力全开 · 稳健带飞',
      badge: '巅峰战力',
      icon: Icons.bolt_rounded,
      accentColor: Color(0xFFFFD86B),
      secondaryColor: Color(0xFFFF8A3D),
      keywords: ['高强度', '进阶', '核心', '实战', '协同'],
    ),
    CompanionGachaPrompt(
      id: 'night_chat',
      label: '深夜唠嗑',
      tagline: '治愈连麦 · 轻松开局',
      badge: '夜色限定',
      icon: Icons.nights_stay_rounded,
      accentColor: Color(0xFF63C5FF),
      secondaryColor: TwitchDiscoveryColors.violet,
      keywords: ['轻松', '陪伴', '耐心', '友好'],
    ),
    CompanionGachaPrompt(
      id: 'funny',
      label: '幽默整活',
      tagline: '快乐加倍 · 绝不冷场',
      badge: '气氛担当',
      icon: Icons.celebration_rounded,
      accentColor: Color(0xFFFF8A5B),
      secondaryColor: Color(0xFFFFD86B),
      keywords: ['轻松', '好友', '组队', '陪伴'],
    ),
    CompanionGachaPrompt(
      id: 'marksman',
      label: '枪法野王',
      tagline: '操作拉满 · 高光时刻',
      badge: '极致火力',
      icon: Icons.gps_fixed_rounded,
      accentColor: OriginColors.signal,
      secondaryColor: Color(0xFF58BFFF),
      keywords: ['Apex', '三角洲', '攻防', '撤离', '交战'],
    ),
    CompanionGachaPrompt(
      id: 'support',
      label: '温柔辅助',
      tagline: '情绪价值 · 贴心守护',
      badge: '暖心搭子',
      icon: Icons.favorite_rounded,
      accentColor: Color(0xFFFF7EB6),
      secondaryColor: Color(0xFFC49BFF),
      keywords: ['耐心', '协作', '阵容', '分路', '轻松'],
    ),
    CompanionGachaPrompt(
      id: 'quick_squad',
      label: '极速开黑',
      tagline: '秒接秒开 · 即刻发车',
      badge: '极速响应',
      icon: Icons.flash_on_rounded,
      accentColor: OriginColors.info,
      secondaryColor: OriginColors.signal,
      keywords: ['小队', '组队', '实战', '报点'],
    ),
    CompanionGachaPrompt(
      id: 'coach',
      label: '复盘大师',
      tagline: '细节拆解 · 实力进阶',
      badge: '深度复盘',
      icon: Icons.insights_rounded,
      accentColor: Color(0xFF58BFFF),
      secondaryColor: OriginColors.info,
      keywords: ['复盘', '录屏', '路线', '地图', '资源'],
    ),
    CompanionGachaPrompt(
      id: 'five_stack',
      label: '五排车头',
      tagline: '默契组队 · 节奏稳健',
      badge: '金牌车头',
      icon: Icons.groups_rounded,
      accentColor: Color(0xFFFFC45C),
      secondaryColor: Color(0xFFFF5C9A),
      keywords: ['王者', '阵容', '小队', '协同', '节奏'],
    ),
  ];

  static List<CompanionGachaPrompt> initialPrompts() =>
      prompts.take(visiblePromptCount).toList();

  /// 点击某个提示词或手动换一批后，随机轮换出全新一组 4 个提示词。
  static List<CompanionGachaPrompt> rotatePrompts({
    required List<CompanionGachaPrompt> current,
    CompanionGachaPrompt? exclude,
    required math.Random random,
  }) {
    final currentIds = current.map((item) => item.id).toSet();
    final fresh = prompts
        .where(
          (item) =>
              item.id != exclude?.id && !currentIds.contains(item.id),
        )
        .toList()
      ..shuffle(random);

    final fallback = prompts
        .where(
          (item) =>
              item.id != exclude?.id && currentIds.contains(item.id),
        )
        .toList()
      ..shuffle(random);

    final next = <CompanionGachaPrompt>[];
    for (final item in [...fresh, ...fallback]) {
      if (next.length >= visiblePromptCount) break;
      next.add(item);
    }
    return next;
  }

  /// 保留当前选中的 [active] 心愿在首位，并将其余候选槽位轮换为全新的心愿词。
  static List<CompanionGachaPrompt> rotatePromptsKeepingActive({
    required List<CompanionGachaPrompt> current,
    required CompanionGachaPrompt active,
    required math.Random random,
  }) {
    final rotatedOthers = rotatePrompts(
      current: current,
      exclude: active,
      random: random,
    );
    return <CompanionGachaPrompt>[
      active,
      ...rotatedOthers.take(visiblePromptCount - 1),
    ];
  }

  /// 根据提示词偏好与随机权重抽取最多 3 位不重复的陪玩卡片。
  static List<Companion> drawCompanions({
    required List<Companion> companions,
    required CompanionGachaPrompt prompt,
    required Set<String> previousIds,
    required math.Random random,
  }) {
    if (companions.isEmpty) return const [];
    final count = math.min(drawCardCount, companions.length);

    final scored = <(Companion, double)>[];
    for (final companion in companions) {
      var score = random.nextDouble() * 4.8;
      if (companion.availability == CompanionAvailability.online) {
        score += 1.65;
      } else if (companion.availability == CompanionAvailability.busy) {
        score += 0.45;
      }

      if (!previousIds.contains(companion.id)) {
        score += 1.4;
      }

      final profileText =
          '${companion.name} ${companion.intro} ${companion.specialties.join(' ')} ${companion.games.join(' ')}';
      for (final keyword in prompt.keywords) {
        if (profileText.contains(keyword)) {
          score += 0.85;
        }
      }
      scored.add((companion, score));
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(count).map((item) => item.$1).toList();
  }

  /// 为抽中的第 [index] 张卡片生成一个趣味契合度百分比（94%–99%）。
  static int matchPercentFor(Companion companion, int index) {
    final base = 95 + (companion.rating * 10).round() % 4;
    final bonus = index == 1 ? 1 : 0;
    return (base + bonus).clamp(94, 99);
  }
}
