import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/theme.dart';

enum AceRankBoard {
  ace('王牌榜', '综合战力 · 好评与履约加权'),
  orders('接单榜', '热门接单 · 实战场次领先'),
  rating('好评榜', '口碑臻选 · 玩家高分推荐');

  const AceRankBoard(this.label, this.subtitle);

  final String label;
  final String subtitle;
}

enum RankPeriod {
  daily('日榜', 0.16),
  weekly('周榜', 0.42),
  monthly('月榜', 0.72),
  allTime('总榜', 1.0);

  const RankPeriod(this.label, this.scale);

  final String label;
  final double scale;
}

enum HomePromoAction {
  openAceRanking,
  openTycoonRanking,
  openWallet,
  openCompanions,
}

class HomePromoAd {
  const HomePromoAd({
    required this.id,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.artAsset,
    required this.accentColor,
    required this.secondaryColor,
    required this.action,
    this.imageUrl = '',
    this.liveBanner,
  });

  final String id;
  final String tag;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String artAsset;
  final String imageUrl;
  final Color accentColor;
  final Color secondaryColor;
  final HomePromoAction action;
  final HomeBanner? liveBanner;

  factory HomePromoAd.fromLiveBanner(
    HomeBanner banner,
    int index, {
    String apiBaseUrl = '',
  }) {
    final cta = switch (banner.jumpType) {
      'SERVICE_LIST' => '查看服务',
      'PLAYMATE_LIST' => '查看陪玩',
      'PLAYMATE_PROFILE' => banner.targetId.isNotEmpty ? '查看主页' : '',
      'SERVICE_DETAIL' => banner.targetId.isNotEmpty ? '查看详情' : '',
      'EXTERNAL_URL' => banner.externalUrl.trim().isNotEmpty ? '打开活动' : '',
      _ => '',
    };
    final (accent, secondary) = switch (index % 3) {
      0 => (OriginColors.signal, OriginColors.info),
      1 => (const Color(0xFFFFD86B), const Color(0xFFFF8A3D)),
      _ => (OriginColors.info, OriginColors.accentLight),
    };
    return HomePromoAd(
      id: banner.id,
      tag: banner.tag.trim(),
      title: banner.title.trim(),
      subtitle: banner.content.trim(),
      ctaLabel: cta,
      artAsset: '',
      imageUrl: _resolveBannerImageUrl(banner.imageUrl, apiBaseUrl),
      accentColor: accent,
      secondaryColor: secondary,
      action: HomePromoAction.openCompanions,
      liveBanner: banner,
    );
  }

  static String _resolveBannerImageUrl(String rawUrl, String apiBaseUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('//')) {
      return 'https:$trimmed';
    }
    if (trimmed.startsWith('/') && apiBaseUrl.trim().isNotEmpty) {
      final base = Uri.tryParse(apiBaseUrl.trim());
      if (base != null && base.hasScheme && base.host.isNotEmpty) {
        return base.resolve(trimmed).toString();
      }
    }
    return trimmed;
  }
}

class AceRankEntry {
  const AceRankEntry({
    required this.rank,
    required this.companion,
    required this.aceScore,
    required this.displayOrders,
    required this.metricLabel,
    required this.metricValue,
    required this.badgeLabel,
    required this.rankDelta,
  });

  final int rank;
  final Companion companion;
  final int aceScore;
  final int displayOrders;
  final String metricLabel;
  final String metricValue;
  final String badgeLabel;
  final int rankDelta;
}

class TycoonRankEntry {
  const TycoonRankEntry({
    required this.id,
    required this.rank,
    required this.nickname,
    required this.avatarAsset,
    required this.monogram,
    required this.vipLevel,
    required this.honorTitle,
    required this.contribution,
    required this.favoriteGame,
    required this.signature,
    required this.rankDelta,
    required this.accentColor,
  });

  final String id;
  final int rank;
  final String nickname;
  final String avatarAsset;
  final String monogram;
  final String vipLevel;
  final String honorTitle;
  final int contribution;
  final String favoriteGame;
  final String signature;
  final int rankDelta;
  final Color accentColor;
}

abstract final class HomeArtAssets {
  static const bannerSeasonAce = 'assets/home/banner_season_ace.png';
  static const bannerVipRebate = 'assets/home/banner_vip_rebate.png';
  static const bannerSquadNight = 'assets/home/banner_squad_night.png';
  static const aceRankStage = 'assets/home/ace_rank_stage.png';
  static const tycoonRankStage = 'assets/home/tycoon_rank_stage.png';
  static const emblemAceCrown = 'assets/home/emblem_ace_crown.png';
  static const emblemTycoonCrown = 'assets/home/emblem_tycoon_crown.png';
}

abstract final class RankingDataProvider {
  static const promoAds = <HomePromoAd>[
    HomePromoAd(
      id: 'ad-season-ace',
      tag: 'S6 王牌冲榜赛',
      title: '王牌打手巅峰榜揭晓',
      subtitle: '严选国服高胜率王牌陪玩，立即围观 TOP 3 实力榜单',
      ctaLabel: '查看王牌榜',
      artAsset: HomeArtAssets.bannerSeasonAce,
      accentColor: OriginColors.signal,
      secondaryColor: OriginColors.info,
      action: HomePromoAction.openAceRanking,
    ),
    HomePromoAd(
      id: 'ad-vip-rebate',
      tag: '黑金荣耀回馈',
      title: '尊享钻石充值加赠',
      subtitle: '冲刺土豪荣耀榜解锁专属黑金徽章与优先匹配特权',
      ctaLabel: '立即去充值',
      artAsset: HomeArtAssets.bannerVipRebate,
      accentColor: Color(0xFFFFD86B),
      secondaryColor: Color(0xFFFF8A3D),
      action: HomePromoAction.openWallet,
    ),
    HomePromoAd(
      id: 'ad-squad-night',
      tag: '极速开黑夜',
      title: '在线陪玩 30 秒极速响应',
      subtitle: 'Apex 英雄 · 三角洲 · 王者荣耀 全时段高能车队就位',
      ctaLabel: '挑选陪玩',
      artAsset: HomeArtAssets.bannerSquadNight,
      accentColor: OriginColors.info,
      secondaryColor: OriginColors.accentLight,
      action: HomePromoAction.openCompanions,
    ),
  ];

  static const _aceBadges = <String>[
    '首席王牌',
    '巅峰战神',
    '无双战术师',
    '高能指挥',
    '稳健核心',
    '人气王牌',
  ];

  static const _aceDeltas = <int>[0, 2, 1, -1, 3, 0, 1, -1, 2];

  /// 根据当前陪玩列表构建打手排行数据（默认王牌榜）。
  static List<AceRankEntry> buildAceRankings(
    List<Companion> companions, {
    AceRankBoard board = AceRankBoard.ace,
    RankPeriod period = RankPeriod.weekly,
  }) {
    if (companions.isEmpty) return const [];

    int computeScore(Companion item) {
      final ratingScore = (item.rating * 1150).round();
      final orderScore = (item.orders * 9 * period.scale).round();
      final onlineBonus = item.availability == CompanionAvailability.online
          ? 240
          : item.availability == CompanionAvailability.busy
          ? 120
          : 0;
      return ratingScore + orderScore + onlineBonus;
    }

    int scaledOrders(Companion item) {
      final value = (item.orders * period.scale).round();
      return value < 12 ? (item.orders > 0 ? item.orders : 18) : value;
    }

    final sorted = List<Companion>.of(companions)
      ..sort((left, right) {
        return switch (board) {
          AceRankBoard.ace => computeScore(right).compareTo(computeScore(left)),
          AceRankBoard.orders =>
            scaledOrders(right).compareTo(scaledOrders(left)),
          AceRankBoard.rating => right.rating != left.rating
              ? right.rating.compareTo(left.rating)
              : right.orders.compareTo(left.orders),
        };
      });

    return List<AceRankEntry>.generate(sorted.length, (index) {
      final companion = sorted[index];
      final score = computeScore(companion);
      final orders = scaledOrders(companion);
      final (metricLabel, metricValue) = switch (board) {
        AceRankBoard.ace => ('王牌战力', '$score'),
        AceRankBoard.orders => ('本期接单', '$orders 单'),
        AceRankBoard.rating => ('玩家好评', '${companion.rating.toStringAsFixed(2)} 分'),
      };
      return AceRankEntry(
        rank: index + 1,
        companion: companion,
        aceScore: score,
        displayOrders: orders,
        metricLabel: metricLabel,
        metricValue: metricValue,
        badgeLabel: _aceBadges[index % _aceBadges.length],
        rankDelta: _aceDeltas[index % _aceDeltas.length],
      );
    });
  }

  static const _baseTycoons = <TycoonRankEntry>[
    TycoonRankEntry(
      id: 'tycoon-1',
      rank: 1,
      nickname: '夜阑听雨',
      avatarAsset: 'assets/companions/yehangxing.jpg',
      monogram: '夜',
      vipLevel: 'SVIP 9',
      honorTitle: '至尊帝王',
      contribution: 128600,
      favoriteGame: 'Apex 英雄',
      signature: '今晚满编车队，全场由我买单',
      rankDelta: 0,
      accentColor: Color(0xFFFFD86B),
    ),
    TycoonRankEntry(
      id: 'tycoon-2',
      rank: 2,
      nickname: '星河霸主',
      avatarAsset: 'assets/companions/yezhiqiu.jpg',
      monogram: '星',
      vipLevel: 'SVIP 8',
      honorTitle: '荣耀领主',
      contribution: 96400,
      favoriteGame: '三角洲',
      signature: '高强度攻坚队常驻金主',
      rankDelta: 1,
      accentColor: Color(0xFFE3ECFA),
    ),
    TycoonRankEntry(
      id: 'tycoon-3',
      rank: 3,
      nickname: '墨染青衫',
      avatarAsset: 'assets/companions/xingye.jpg',
      monogram: '墨',
      vipLevel: 'SVIP 8',
      honorTitle: '璀璨星爵',
      contribution: 78200,
      favoriteGame: '王者荣耀',
      signature: '快乐五排，只选王牌打手',
      rankDelta: 2,
      accentColor: Color(0xFFF3A76E),
    ),
    TycoonRankEntry(
      id: 'tycoon-4',
      rank: 4,
      nickname: '极昼零度',
      avatarAsset: '',
      monogram: '极',
      vipLevel: 'SVIP 7',
      honorTitle: '黑金公爵',
      contribution: 61500,
      favoriteGame: 'Apex 英雄',
      signature: '每晚八点准时发车冲分',
      rankDelta: -1,
      accentColor: Color(0xFFFFC45C),
    ),
    TycoonRankEntry(
      id: 'tycoon-5',
      rank: 5,
      nickname: '云端漫步',
      avatarAsset: '',
      monogram: '云',
      vipLevel: 'SVIP 7',
      honorTitle: '耀世骑士',
      contribution: 53800,
      favoriteGame: '三角洲',
      signature: '战术复盘爱好者',
      rankDelta: 1,
      accentColor: Color(0xFFFFC45C),
    ),
    TycoonRankEntry(
      id: 'tycoon-6',
      rank: 6,
      nickname: '赤焰逐风',
      avatarAsset: '',
      monogram: '焰',
      vipLevel: 'SVIP 6',
      honorTitle: '黄金勋爵',
      contribution: 44900,
      favoriteGame: '王者荣耀',
      signature: '周末通宵开黑小队',
      rankDelta: 0,
      accentColor: Color(0xFFE8B959),
    ),
    TycoonRankEntry(
      id: 'tycoon-7',
      rank: 7,
      nickname: '沧澜阁主',
      avatarAsset: '',
      monogram: '沧',
      vipLevel: 'SVIP 6',
      honorTitle: '黄金勋爵',
      contribution: 38200,
      favoriteGame: 'Apex 英雄',
      signature: '热衷高分段小队协同',
      rankDelta: 3,
      accentColor: Color(0xFFE8B959),
    ),
    TycoonRankEntry(
      id: 'tycoon-8',
      rank: 8,
      nickname: '霜华映月',
      avatarAsset: '',
      monogram: '霜',
      vipLevel: 'SVIP 5',
      honorTitle: '白金贵宾',
      contribution: 31600,
      favoriteGame: '三角洲',
      signature: '只打高质量撤离局',
      rankDelta: -1,
      accentColor: Color(0xFFD9B26F),
    ),
    TycoonRankEntry(
      id: 'tycoon-9',
      rank: 9,
      nickname: '南城听雪',
      avatarAsset: '',
      monogram: '南',
      vipLevel: 'SVIP 5',
      honorTitle: '白金贵宾',
      contribution: 26400,
      favoriteGame: '王者荣耀',
      signature: '轻松上分，礼貌开麦',
      rankDelta: 1,
      accentColor: Color(0xFFD9B26F),
    ),
    TycoonRankEntry(
      id: 'tycoon-10',
      rank: 10,
      nickname: '凛冬行者',
      avatarAsset: '',
      monogram: '凛',
      vipLevel: 'SVIP 4',
      honorTitle: '尊享会员',
      contribution: 21800,
      favoriteGame: 'Apex 英雄',
      signature: '新赛季冲榜打卡',
      rankDelta: 0,
      accentColor: Color(0xFFC5A46D),
    ),
  ];

  static List<TycoonRankEntry> buildTycoonRankings({
    RankPeriod period = RankPeriod.allTime,
  }) {
    final ordered = List<TycoonRankEntry>.of(_baseTycoons);
    if (period == RankPeriod.daily && ordered.length >= 3) {
      // 日榜微调前排顺位，呈现实时动态感
      final second = ordered[1];
      ordered[1] = ordered[0];
      ordered[0] = second;
    } else if (period == RankPeriod.weekly && ordered.length >= 4) {
      final third = ordered[2];
      ordered[2] = ordered[1];
      ordered[1] = third;
    }

    return List<TycoonRankEntry>.generate(ordered.length, (index) {
      final item = ordered[index];
      final scaledContribution = ((item.contribution * period.scale) / 100)
              .round() *
          100;
      return TycoonRankEntry(
        id: '${item.id}-${period.name}',
        rank: index + 1,
        nickname: item.nickname,
        avatarAsset: item.avatarAsset,
        monogram: item.monogram,
        vipLevel: item.vipLevel,
        honorTitle: item.honorTitle,
        contribution: scaledContribution < 800 ? 800 : scaledContribution,
        favoriteGame: item.favoriteGame,
        signature: item.signature,
        rankDelta: item.rankDelta,
        accentColor: item.accentColor,
      );
    });
  }

  static String formatNumber(int value) {
    final text = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final fromRight = text.length - i;
      if (i > 0 && fromRight % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(text[i]);
    }
    return buffer.toString();
  }
}
