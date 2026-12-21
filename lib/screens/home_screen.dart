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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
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
                const SizedBox(height: 6),
                HomeScreenPageIndicator(
                  activeIndex: _activeScreen,
                  onlineCount: onlineCount,
                  onSelect: _setActiveScreen,
                  onOpenAllCompanions: () =>
                      widget.onFind(FindMethod.companions),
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
        final availableHeight = constraints.maxHeight;
        final compact = availableHeight < 560 || constraints.maxWidth < 350;
        final bannerHeight = (availableHeight * 0.165).clamp(100.0, 114.0);
        final quickEntryHeight = compact ? 60.0 : 64.0;
        final tagBarHeight = compact ? 28.0 : 30.0;
        final serviceCardHeight = (availableHeight * 0.22).clamp(124.0, 142.0);
        final sectionGap = compact ? 6.0 : 8.0;
        final serviceCategories = _resolveServiceCategories(services);

        final topBlocks = Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, compact ? 6 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeCascadeSlideBlock(
                topOrder: 0,
                bottomOrder: 6,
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
              SizedBox(height: sectionGap),
              HomeCascadeSlideBlock(
                topOrder: 1,
                bottomOrder: 5,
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
              SizedBox(height: sectionGap),
              HomeCascadeSlideBlock(
                topOrder: 2,
                bottomOrder: 4,
                child: HomeQuickEntryRow(
                  compact: compact,
                  onSelect: _handleQuickEntry,
                ),
              ),
              SizedBox(height: sectionGap),
              HomeCascadeSlideBlock(
                topOrder: 3,
                bottomOrder: 3,
                child: HomeServiceTypeTagBar(
                  compact: compact,
                  categories: serviceCategories,
                  onSelectCategory: _handleServiceCategorySelect,
                ),
              ),
              SizedBox(height: sectionGap),
              HomeCascadeSlideBlock(
                topOrder: 4,
                bottomOrder: 2,
                child: _SectionTitle(
                  title: '推荐服务',
                  accent: TwitchDiscoveryColors.serviceLime,
                  subtitle: '热门实战上分',
                  action: '全部服务',
                  onAction: () => widget.onFind(FindMethod.services),
                  topPadding: 0,
                  bottomPadding: compact ? 4 : 6,
                ),
              ),
              HomeCascadeSlideBlock(
                topOrder: 5,
                bottomOrder: 1,
                child: state.catalogLoading && services.isEmpty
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
                        autoPlayActive: widget.isActive && _activeScreen == 0,
                        onTapService: (service) => pushScreen(
                          context,
                          ServiceDetailScreen(service: service),
                        ),
                      ),
              ),
            ],
          ),
        );

        return Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, topConstraints) {
                  final estimatedTopHeight =
                      bannerHeight +
                      sectionGap +
                      (compact ? 106.0 : 116.0) +
                      sectionGap +
                      quickEntryHeight +
                      sectionGap +
                      tagBarHeight +
                      sectionGap +
                      30.0 +
                      serviceCardHeight +
                      22.0 +
                      (compact ? 10.0 : 12.0);
                  if (topConstraints.maxHeight < estimatedTopHeight) {
                    return SingleChildScrollView(
                      key: const PageStorageKey('home-scroll'),
                      physics: const ClampingScrollPhysics(),
                      child: topBlocks,
                    );
                  }
                  return topBlocks;
                },
              ),
            ),
            HomeCascadeSlideBlock(
              topOrder: 6,
              bottomOrder: 0,
              child: HomeSupportEntryCard(
                key: const Key('home-support-entry-card'),
                compact: compact,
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
            padding: EdgeInsets.fromLTRB(0, compact ? 4 : 8, 0, compact ? 8 : 12),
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
      height: 52,
      child: Row(
        children: [
          const OriginBrandMark(size: 44),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'ORIGIN ESPORTS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: OriginColors.signal,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (onlineCount > 0) ...[
                      const SizedBox(width: 5),
                      Flexible(
                        flex: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: TwitchDiscoveryColors.violet.withValues(
                              alpha: .22,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: TwitchDiscoveryColors.liveHot,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$onlineCount 在线',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: TwitchDiscoveryColors.violetText,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  '起源电竞',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _HeaderBalancePill(
            key: const Key('home-balance-entry'),
            balance: balance,
            currencyName: currencyName,
            signedIn: signedIn,
            onTap: onBalance,
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: unreadCount > 0 ? '消息，$unreadCount 条未读' : '消息',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _SquareIconButton(
                  icon: Icons.notifications_none_rounded,
                  tooltip: '消息',
                  size: 44,
                  onPressed: onMessages,
                ),
                if (unreadCount > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: OriginColors.hot,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: OriginColors.bgDeep,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBalancePill extends StatelessWidget {
  const _HeaderBalancePill({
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
    final balanceText = signedIn && balance != null ? '$balance' : '--';
    return Semantics(
      button: true,
      label: '$currencyName余额 ${signedIn ? balanceText : '未登录'}，点击查看详情并充值',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            height: 44,
            padding: const EdgeInsets.fromLTRB(8, 0, 5, 0),
            decoration: BoxDecoration(
              color: TwitchDiscoveryColors.pillBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: OriginColors.signal.withValues(alpha: .38),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.diamond_rounded,
                  color: OriginColors.signal,
                  size: 15,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 66),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$currencyName余额',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 9.5,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        balanceText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 1),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: OriginColors.secondary,
                  size: 14,
                ),
              ],
            ),
          ),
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
                  color: TwitchDiscoveryColors.violetText,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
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

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 22),
        color: OriginColors.text,
        style: IconButton.styleFrom(
          backgroundColor: TwitchDiscoveryColors.pillBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
          ),
        ),
      ),
    );
  }
}
