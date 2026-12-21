import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import '../widgets/game_backdrop.dart';
import '../widgets/home_art_modules.dart';
import '../widgets/home_companion_gacha.dart';
import '../widgets/home_dual_screen_deck.dart';
import '../widgets/home_quick_entry_row.dart';
import '../widgets/home_service_cover_carousel.dart';
import '../widgets/home_support_entry.dart';
import '../widgets/origin_brand_mark.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'ace_ranking_screen.dart';
import 'auth_gate.dart';
import 'companion_detail_screen.dart';
import 'find_playmate_screen.dart';
import 'messages_screen.dart';
import 'service_detail_screen.dart';
import 'tycoon_ranking_screen.dart';
import 'wallet_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onFind,
    this.onServiceTags,
    this.onServiceCategory,
    this.isActive = true,
  });

  final ValueChanged<FindMethod> onFind;
  final ValueChanged<List<String>>? onServiceTags;
  final ValueChanged<String>? onServiceCategory;
  final bool isActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeBackdropController _backdropController = HomeBackdropController();
  int _activeScreen = 0;
  Map<String, String> _remoteServiceCategories = const {};
  bool _loadedRemoteCategories = false;
  int _categoryFilterGen = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = ClubScope.of(context);
    if (state.isLive && !_loadedRemoteCategories) {
      _loadedRemoteCategories = true;
      _loadRemoteCategories(state);
    }
  }

  Future<void> _loadRemoteCategories(ClubState state) async {
    final token = ++_categoryFilterGen;
    try {
      final options = await state.serviceFilters();
      if (mounted && token == _categoryFilterGen) {
        setState(() => _remoteServiceCategories = options.categories);
      }
    } catch (_) {
      // 首页快捷标签加载失败时静默降级为本地已加载服务分类，不阻塞首页首屏展示
    }
  }

  Map<String, String> _resolveServiceCategories(List<ClubService> services) {
    if (_remoteServiceCategories.isNotEmpty) {
      return _remoteServiceCategories;
    }
    return {
      for (final s in services)
        if (s.category.trim().isNotEmpty) s.category.trim(): s.category.trim(),
    };
  }

  void _handleServiceCategorySelect(String categoryKey) {
    if (categoryKey.trim().isEmpty) {
      widget.onFind(FindMethod.services);
      return;
    }
    if (widget.onServiceCategory != null) {
      widget.onServiceCategory!(categoryKey);
    } else {
      widget.onFind(FindMethod.services);
    }
  }

  @override
  void dispose() {
    _backdropController.dispose();
    super.dispose();
  }

  void _setActiveScreen(int index) {
    final next = index.clamp(0, 1);
    if (next == _activeScreen) return;
    setState(() => _activeScreen = next);
  }

  void _handleQuickEntry(HomeQuickEntryType type) {
    switch (type) {
      case HomeQuickEntryType.beauty:
        widget.onFind(FindMethod.companions);
      case HomeQuickEntryType.tech:
        if (widget.onServiceCategory != null) {
          widget.onServiceCategory!('技术');
        } else {
          widget.onFind(FindMethod.services);
        }
      case HomeQuickEntryType.supply:
        if (widget.onServiceCategory != null) {
          widget.onServiceCategory!('物资');
        } else {
          widget.onFind(FindMethod.services);
        }
      case HomeQuickEntryType.custom:
        widget.onFind(FindMethod.support);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final services = state.services;
    final companions = state.companions;
    final onlineCount = companions
        .where((item) => item.availability == CompanionAvailability.online)
        .length;
    final signedIn = !state.isLive || state.authenticated;
    final availableBalance = signedIn ? state.playerAvailableBalance : null;
    final aceRankings = RankingDataProvider.buildAceRankings(
      companions,
      board: AceRankBoard.ace,
      period: RankPeriod.weekly,
    );
    final tycoonRankings = RankingDataProvider.buildTycoonRankings(
      period: RankPeriod.allTime,
    );

    return AppBackdrop(
      scene: BackdropScene.home,
      phaseIndex: _activeScreen,
      isActive: widget.isActive,
      homeController: _backdropController,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 6),
            child: Column(
              children: [
                _BrandHeader(
                  unreadCount: state.unreadCount ?? 0,
                  onlineCount: onlineCount,
                  balance: availableBalance,
                  currencyName: state.playerCurrencyName,
                  signedIn: signedIn,
                  onBalance: () async {
                    if (await ensureSignedIn(context) && context.mounted) {
                      pushScreen(context, const WalletDetailScreen());
                    }
                  },
                  onMessages: () async {
                    if (await ensureSignedIn(context) && context.mounted) {
                      pushScreen(context, const MessagesScreen());
                    }
                  },
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: HomeScreenPageIndicator(
                    activeIndex: _activeScreen,
                    onlineCount: onlineCount,
                    onSelect: _setActiveScreen,
                    onOpenAllCompanions: () =>
                        widget.onFind(FindMethod.companions),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: HomeDualScreenDeck(
              key: const Key('home-dual-screen-deck'),
              activeIndex: _activeScreen,
              isActive: widget.isActive,
              hudPolicy: state.homeSwipeHud,
              onActiveIndexChanged: _setActiveScreen,
              onStageVisualChanged: (morph, dragTension) =>
                  _backdropController.updateStageTransition(
                    morph: morph,
                    dragTension: dragTension,
                  ),
              primaryScreen: _buildPrimaryOverviewScreen(
                context: context,
                state: state,
                services: services,
                aceRankings: aceRankings,
                tycoonRankings: tycoonRankings,
                onlineCount: onlineCount,
              ),
              secondaryScreen: _buildSecondaryGachaScreen(
                context: context,
                companions: companions,
                onlineCount: onlineCount,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryOverviewScreen({
    required BuildContext context,
    required ClubState state,
    required List<ClubService> services,
    required List<AceRankEntry> aceRankings,
    required List<TycoonRankEntry> tycoonRankings,
    required int onlineCount,
  }) {
    return LayoutBuilder(
      key: const Key('home-primary-screen'),
      builder: (context, constraints) {
        final supportCompact =
            constraints.maxHeight < 560 || constraints.maxWidth < 350;
        final serviceCategories = _resolveServiceCategories(services);

        return Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, topConstraints) {
                  final topHeight = topConstraints.maxHeight;
                  final topWidth = topConstraints.maxWidth;
                  final compact = topHeight < 500 || topWidth < 350;
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final extraTextHeight =
                      ((textScale - 1.0).clamp(0.0, 1.0)) * 28.0;

                  final baseBannerHeight = compact ? 102.0 : 114.0;
                  final rankingHeight = (topWidth - 32) < 336 ? 106.0 : 116.0;
                  final quickEntryHeight = compact ? 62.0 : 68.0;
                  final tagBarHeight = compact ? 28.0 : 30.0;
                  final baseTitleBottomPadding = compact ? 5.0 : 6.0;
                  final sectionTitleHeight = 32.0 + baseTitleBottomPadding;
                  final baseServiceCardHeight = compact ? 128.0 : 144.0;
                  final dotsHeight =
                      services.length > 1 ? (compact ? 19.0 : 20.0) : 0.0;
                  final minGap = compact ? 8.0 : 10.0;
                  final minTopPad = compact ? 4.0 : 6.0;
                  final minBottomPad = compact ? 6.0 : 8.0;

                  final minTotalHeight =
                      minTopPad +
                      baseBannerHeight +
                      rankingHeight +
                      quickEntryHeight +
                      tagBarHeight +
                      sectionTitleHeight +
                      baseServiceCardHeight +
                      dotsHeight +
                      minGap * 4 +
                      minBottomPad +
                      extraTextHeight;

                  final needsScroll = topHeight < minTotalHeight;
                  final extra = needsScroll ? 0.0 : (topHeight - minTotalHeight);

                  final bannerBonus = needsScroll
                      ? 0.0
                      : (extra * 0.22).clamp(0.0, compact ? 14.0 : 24.0);
                  final serviceBonus = needsScroll
                      ? 0.0
                      : (extra * 0.34).clamp(0.0, compact ? 18.0 : 30.0);
                  final titleGapBonus = needsScroll
                      ? 0.0
                      : (extra * 0.05).clamp(0.0, 4.0);

                  final bannerHeight = baseBannerHeight + bannerBonus;
                  final serviceCardHeight =
                      baseServiceCardHeight + serviceBonus;
                  final titleBottomPadding =
                      baseTitleBottomPadding + titleGapBonus;

                  final remainingSpace =
                      (extra - bannerBonus - serviceBonus - titleGapBonus)
                          .clamp(0.0, double.infinity);
                  final unitSpace = remainingSpace / 5.5;
                  final topPad = (minTopPad + unitSpace * 0.6).clamp(
                    minTopPad,
                    20.0,
                  );
                  final bottomPad = (minBottomPad + unitSpace * 0.9).clamp(
                    minBottomPad,
                    24.0,
                  );

                  final blocks = <Widget>[
                    HomeCascadeSlideBlock(
                      topOrder: 0,
                      bottomOrder: 5,
                      child: HomePromoBannerCarousel(
                        height: bannerHeight,
                        ads: RankingDataProvider.promoAds,
                        onTapAd: (ad) async {
                          switch (ad.action) {
                            case HomePromoAction.openAceRanking:
                              pushScreen(context, const AceRankingScreen());
                            case HomePromoAction.openTycoonRanking:
                              pushScreen(context, const TycoonRankingScreen());
                            case HomePromoAction.openWallet:
                              if (await ensureSignedIn(context) &&
                                  context.mounted) {
                                pushScreen(context, const WalletDetailScreen());
                              }
                            case HomePromoAction.openCompanions:
                              widget.onFind(FindMethod.companions);
                          }
                        },
                      ),
                    ),
                    HomeCascadeSlideBlock(
                      topOrder: 1,
                      bottomOrder: 4,
                      child: HomeRankingDualRow(
                        key: const Key('home-ranking-dual-row'),
                        aceEntries: aceRankings,
                        tycoonEntries: tycoonRankings,
                        currencyName: state.playerCurrencyName,
                        onOpenAce: () =>
                            pushScreen(context, const AceRankingScreen()),
                        onOpenTycoon: () =>
                            pushScreen(context, const TycoonRankingScreen()),
                      ),
                    ),
                    HomeCascadeSlideBlock(
                      topOrder: 2,
                      bottomOrder: 3,
                      child: HomeQuickEntryRow(
                        compact: compact,
                        onSelect: _handleQuickEntry,
                      ),
                    ),
                    HomeCascadeSlideBlock(
                      topOrder: 3,
                      bottomOrder: 2,
                      child: HomeServiceTypeTagBar(
                        compact: compact,
                        categories: serviceCategories,
                        onSelectCategory: _handleServiceCategorySelect,
                      ),
                    ),
                    HomeCascadeSlideBlock(
                      topOrder: 4,
                      bottomOrder: 1,
                      child: Column(
                        key: const Key('home-recommend-section'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionTitle(
                            title: '推荐服务',
                            accent: TwitchDiscoveryColors.serviceLime,
                            subtitle: '热门实战上分',
                            action: '全部服务',
                            onAction: () => widget.onFind(FindMethod.services),
                            topPadding: 0,
                            bottomPadding: titleBottomPadding,
                          ),
                          state.catalogLoading && services.isEmpty
                              ? SizedBox(
                                  height: serviceCardHeight,
                                  child: const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              : state.catalogError != null && services.isEmpty
                              ? SizedBox(
                                  height: serviceCardHeight,
                                  child: Center(
                                    child: Surface(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(state.catalogError!),
                                          const SizedBox(height: 10),
                                          TextButton(
                                            onPressed: state.loadCatalog,
                                            child: const Text('重新加载'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              : HomeServiceCoverCarousel(
                                  services: services,
                                  currencyName: state.playerCurrencyName,
                                  cardHeight: serviceCardHeight,
                                  compact: compact,
                                  autoPlayActive:
                                      widget.isActive && _activeScreen == 0,
                                  onTapService: (service) => pushScreen(
                                    context,
                                    ServiceDetailScreen(service: service),
                                  ),
                                ),
                        ],
                      ),
                    ),
                  ];

                  if (needsScroll) {
                    return SingleChildScrollView(
                      key: const PageStorageKey('home-scroll'),
                      physics: const ClampingScrollPhysics(),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          minTopPad,
                          16,
                          minBottomPad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < blocks.length; i++) ...[
                              if (i > 0) SizedBox(height: minGap),
                              blocks[i],
                            ],
                          ],
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: topHeight,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, topPad, 16, bottomPad),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: blocks,
                      ),
                    ),
                  );
                },
              ),
            ),
            HomeCascadeSlideBlock(
              topOrder: 5,
              bottomOrder: 0,
              child: HomeSupportEntryCard(
                key: const Key('home-support-entry-card'),
                compact: supportCompact,
                docked: true,
                onTap: () => widget.onFind(FindMethod.support),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSecondaryGachaScreen({
    required BuildContext context,
    required List<Companion> companions,
    required int onlineCount,
  }) {
    return LayoutBuilder(
      key: const Key('home-secondary-screen'),
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight;
        final needsScroll = availableHeight < 440;
        final effectiveHeight = needsScroll ? 480.0 : availableHeight;
        final compact = effectiveHeight < 580 || constraints.maxWidth < 350;

        final content = SizedBox(
          height: effectiveHeight,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              0,
              compact ? 4 : 8,
              0,
              compact ? 8 : 12,
            ),
            child: HomeCompanionGachaModule(
              companions: companions,
              expandedStage: true,
              onReturnToHall: () => _setActiveScreen(0),
              onWishThemeChanged: (primary, secondary, {bool pulse = false}) =>
                  _backdropController.updateWishTheme(
                    primary: primary,
                    secondary: secondary,
                    pulse: pulse,
                  ),
              onOrbitChanged: _backdropController.updateWishCarouselDrift,
              onSelectCompanion: (companion) => pushScreen(
                context,
                CompanionDetailScreen(companion: companion),
              ),
            ),
          ),
        );

        if (needsScroll) {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: content,
          );
        }
        return content;
      },
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.unreadCount,
    required this.onlineCount,
    required this.balance,
    required this.currencyName,
    required this.signedIn,
    required this.onBalance,
    required this.onMessages,
  });

  /// 与首页纯平中性背景（scene_home_art.dart `#F2F2F7`）一致，用于未读角标镂空描边。
  static const _canvasColor = Color(0xFFF2F2F7);
  static const _dividerColor = Color(0xFFD1D5DB);
  static const _onlineBg = Color(0xFFE0F2E9);
  static const _onlineDot = Color(0xFF16A34A);
  static const _onlineText = Color(0xFF166534);

  final int unreadCount;
  final int onlineCount;
  final int? balance;
  final String currencyName;
  final bool signedIn;
  final VoidCallback onBalance;
  final VoidCallback onMessages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const OriginBrandMark(size: 40),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ORIGIN ESPORTS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: OriginColors.accentDeep,
                    fontSize: 9.5,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.65,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '起源电竞',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: OriginColors.ink,
                          fontSize: 18,
                          height: 1.12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                    if (onlineCount > 0) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5.5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _onlineBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: _onlineDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '$onlineCount 在线',
                              maxLines: 1,
                              style: const TextStyle(
                                color: _onlineText,
                                fontSize: 9.5,
                                height: 1.05,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _HeaderBalanceEntry(
            key: const Key('home-balance-entry'),
            balance: balance,
            currencyName: currencyName,
            signedIn: signedIn,
            onTap: onBalance,
          ),
          const SizedBox(width: 6),
          Container(width: 1, height: 22, color: _dividerColor),
          const SizedBox(width: 2),
          _HeaderBellAction(
            unreadCount: unreadCount,
            badgeCutoutColor: _canvasColor,
            onPressed: onMessages,
          ),
        ],
      ),
    );
  }
}

/// 首页顶部无边框原石余额入口：去掉按钮外框与箭头，以清晰的图标 + 标签 + 等宽数字呈现。
class _HeaderBalanceEntry extends StatelessWidget {
  const _HeaderBalanceEntry({
    super.key,
    required this.balance,
    required this.currencyName,
    required this.signedIn,
    required this.onTap,
  });

  final int? balance;
  final String currencyName;
  final bool signedIn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = signedIn && balance != null;
    final balanceText = hasValue ? '$balance' : '--';
    return Semantics(
      button: true,
      label: '$currencyName余额 ${signedIn ? balanceText : '未登录'}，点击查看详情并充值',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 80),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.diamond_rounded,
                        color: OriginColors.accent,
                        size: 12.5,
                      ),
                      const SizedBox(width: 2.5),
                      Flexible(
                        child: Text(
                          '$currencyName余额',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 10,
                            height: 1.15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    balanceText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasValue ? OriginColors.ink : OriginColors.muted,
                      fontSize: 16,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 首页顶部无边框消息铃铛：去掉方形按钮底框，未读角标使用与画布同色的浅色镂空描边。
class _HeaderBellAction extends StatelessWidget {
  const _HeaderBellAction({
    required this.unreadCount,
    required this.badgeCutoutColor,
    required this.onPressed,
  });

  final int unreadCount;
  final Color badgeCutoutColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: unreadCount > 0 ? '消息，$unreadCount 条未读' : '消息',
      child: SizedBox(
        width: 38,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            IconButton(
              onPressed: onPressed,
              tooltip: '消息',
              padding: EdgeInsets.zero,
              iconSize: 23,
              constraints: const BoxConstraints.tightFor(width: 38, height: 44),
              splashRadius: 20,
              color: OriginColors.ink,
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            if (unreadCount > 0)
              Positioned(
                top: 5,
                right: 1,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: OriginColors.hot,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: badgeCutoutColor, width: 1.6),
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.accent,
    this.subtitle,
    required this.action,
    required this.onAction,
    this.topPadding = 22,
    this.bottomPadding = 10,
  });

  final String title;
  final Color accent;
  final String? subtitle;
  final String action;
  final VoidCallback onAction;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else
            const Spacer(),
          TextButton.icon(
            onPressed: onAction,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right_rounded, size: 17),
            label: Text(action),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: OriginColors.secondary,
              padding: const EdgeInsets.only(left: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
