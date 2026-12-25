import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/discovery/catalog_mappers.dart';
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
import '../widgets/player_home_updates.dart';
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

  Future<void> _handleLiveBannerTap(
    BuildContext context,
    ClubState state,
    HomeBanner banner,
  ) async {
    switch (banner.jumpType) {
      case 'SERVICE_LIST':
        final tags = <String>[
          ...banner.targetTags,
          if (banner.targetTag.trim().isNotEmpty &&
              !banner.targetTags.contains(banner.targetTag.trim()))
            banner.targetTag.trim(),
        ];
        if (tags.isNotEmpty && widget.onServiceTags != null) {
          widget.onServiceTags!(tags);
        } else {
          widget.onFind(FindMethod.services);
        }
      case 'PLAYMATE_LIST':
        widget.onFind(FindMethod.companions);
      case 'SERVICE_DETAIL':
        if (banner.targetId.isEmpty) return;
        final matched = state.services
            .where((item) => item.id == banner.targetId)
            .firstOrNull;
        pushScreen(
          context,
          ServiceDetailScreen(
            service:
                matched ??
                mapCatalogService({
                  'id': banner.targetId,
                  'displayName': banner.title,
                }),
          ),
        );
      case 'PLAYMATE_PROFILE':
        if (banner.targetId.isEmpty) return;
        final matched = state.companions
            .where((item) => item.id == banner.targetId)
            .firstOrNull;
        pushScreen(
          context,
          CompanionDetailScreen(
            companion:
                matched ??
                mapPlaymate({
                  'playmateProfileId': banner.targetId,
                  'nickname': banner.title,
                }),
          ),
        );
      case 'EXTERNAL_URL':
        final uri = Uri.tryParse(banner.externalUrl.trim());
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https')) {
          showOriginMessage(context, '活动链接暂不可用');
          return;
        }
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!ok && context.mounted) {
          showOriginMessage(context, '未能打开活动链接');
        }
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
      child: LayoutBuilder(
        builder: (context, viewportConstraints) {
          final tightHeader = viewportConstraints.maxHeight < 630;
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  tightHeader ? 4 : 8,
                  8,
                  tightHeader ? 4 : 6,
                ),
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
                    SizedBox(height: tightHeader ? 6 : 10),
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
          );
        },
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
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final layout = HomePrimaryLayoutMetrics.resolve(
                    topWidth: topWidth,
                    topHeight: topHeight,
                    hasMultipleServices: services.length > 1,
                    textScale: textScale,
                  );

                  final liveBanners = state.banners
                      .where(
                        (b) =>
                            b.title.trim().isNotEmpty ||
                            b.content.trim().isNotEmpty ||
                            b.imageUrl.trim().isNotEmpty,
                      )
                      .toList();
                  final showLiveBanner =
                      state.isLive &&
                      (liveBanners.isNotEmpty || state.catalogLoading);
                  final showLiveRanking = state.isLive && state.authenticated;

                  final blocks = <Widget>[
                    if (showLiveBanner)
                      HomeCascadeSlideBlock(
                        topOrder: 0,
                        bottomOrder: 5,
                        child: liveBanners.isNotEmpty
                            ? HomePromoBannerCarousel(
                                height: layout.bannerHeight,
                                autoPlayActive:
                                    widget.isActive && _activeScreen == 0,
                                ads: [
                                  for (var i = 0; i < liveBanners.length; i++)
                                    HomePromoAd.fromLiveBanner(
                                      liveBanners[i],
                                      i,
                                      apiBaseUrl: state.apiBaseUrl,
                                    ),
                                ],
                                onTapAd: (ad) {
                                  final banner = ad.liveBanner;
                                  if (banner != null) {
                                    _handleLiveBannerTap(
                                      context,
                                      state,
                                      banner,
                                    );
                                  }
                                },
                              )
                            : SizedBox(
                                height: layout.bannerHeight,
                                width: double.infinity,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAEEF4),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                      ),
                    if (!state.isLive)
                      HomeCascadeSlideBlock(
                        topOrder: 0,
                        bottomOrder: 5,
                        child: HomePromoBannerCarousel(
                          height: layout.bannerHeight,
                          ads: RankingDataProvider.promoAds,
                          onTapAd: (ad) async {
                            switch (ad.action) {
                              case HomePromoAction.openAceRanking:
                                pushScreen(context, const AceRankingScreen());
                              case HomePromoAction.openTycoonRanking:
                                pushScreen(
                                  context,
                                  const TycoonRankingScreen(),
                                );
                              case HomePromoAction.openWallet:
                                if (await ensureSignedIn(context) &&
                                    context.mounted) {
                                  pushScreen(
                                    context,
                                    const WalletDetailScreen(),
                                  );
                                }
                              case HomePromoAction.openCompanions:
                                widget.onFind(FindMethod.companions);
                            }
                          },
                        ),
                      ),
                    if (showLiveRanking)
                      HomeCascadeSlideBlock(
                        topOrder: 1,
                        bottomOrder: 4,
                        child: PlayerHomeUpdates(
                          key: ValueKey((
                            state.tenantCode,
                            state.noticeSession,
                            state.authenticated,
                          )),
                          state: state,
                          height: layout.rankingHeight,
                        ),
                      ),
                    if (!state.isLive)
                      HomeCascadeSlideBlock(
                        topOrder: 1,
                        bottomOrder: 4,
                        child: HomeRankingDualRow(
                          key: const Key('home-ranking-dual-row'),
                          height: layout.rankingHeight,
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
                        compact: layout.quickEntryCompact,
                        height: layout.quickEntryHeight,
                        onSelect: _handleQuickEntry,
                      ),
                    ),
                    HomeCascadeSlideBlock(
                      topOrder: 3,
                      bottomOrder: 2,
                      child: HomeServiceTypeTagBar(
                        compact: layout.tagBarCompact,
                        height: layout.tagBarHeight,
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
                            bottomPadding: layout.titleBottomPadding,
                            rowHeight: layout.titleRowHeight,
                            compact: layout.titleCompact,
                          ),
                          state.catalogLoading && services.isEmpty
                              ? SizedBox(
                                  height: layout.serviceCardHeight,
                                  child: const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              : state.catalogError != null && services.isEmpty
                              ? SizedBox(
                                  height: layout.serviceCardHeight,
                                  child: SingleChildScrollView(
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
                                  cardHeight: layout.serviceCardHeight,
                                  dotsGap: layout.dotsGap,
                                  compact: layout.serviceCardCompact,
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

                  final sparseLiveLayout =
                      state.isLive && (!showLiveBanner || !showLiveRanking);
                  if (layout.needsScroll || sparseLiveLayout) {
                    return SingleChildScrollView(
                      key: const PageStorageKey('home-scroll'),
                      physics: const ClampingScrollPhysics(),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          layout.topPad,
                          16,
                          layout.bottomPad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < blocks.length; i++) ...[
                              if (i > 0)
                                SizedBox(
                                  height: sparseLiveLayout
                                      ? 10
                                      : layout.fallbackGap,
                                ),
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
                      padding: EdgeInsets.fromLTRB(
                        16,
                        layout.topPad,
                        16,
                        layout.bottomPad,
                      ),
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
    this.rowHeight = 32,
    this.compact = false,
  });

  final String title;
  final Color accent;
  final String? subtitle;
  final String action;
  final VoidCallback onAction;
  final double topPadding;
  final double bottomPadding;
  final double rowHeight;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: rowHeight),
        child: Row(
          children: [
            Container(
              width: 4,
              height: compact ? 14 : 16,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: compact ? 15.5 : 16.5,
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
                minimumSize: Size(44, rowHeight),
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
      ),
    );
  }
}

/// 首页首屏一屏铺满自适应布局参数计算器：
/// - 覆盖从 360×640 / 375×667（含系统安全区）到 430×932 / 1280×900 的全部竖屏手机与宽屏视口，
///   通过分段线性插值动态分配各模块高度，确保首屏一屏铺满、不产生内部纵向滚动，上滑直接切换至「心愿匹配」；
/// - 仅在极端非竖屏超矮视口（可用内容区低于物理安全底线）时启用滚动兜底以避免 RenderFlex 溢出。
class HomePrimaryLayoutMetrics {
  const HomePrimaryLayoutMetrics({
    required this.needsScroll,
    required this.bannerHeight,
    required this.rankingHeight,
    required this.quickEntryHeight,
    required this.quickEntryCompact,
    required this.tagBarHeight,
    required this.tagBarCompact,
    required this.titleRowHeight,
    required this.titleBottomPadding,
    required this.titleCompact,
    required this.serviceCardHeight,
    required this.serviceCardCompact,
    required this.dotsGap,
    required this.topPad,
    required this.bottomPad,
    required this.fallbackGap,
  });

  final bool needsScroll;
  final double bannerHeight;
  final double rankingHeight;
  final double quickEntryHeight;
  final bool quickEntryCompact;
  final double tagBarHeight;
  final bool tagBarCompact;
  final double titleRowHeight;
  final double titleBottomPadding;
  final bool titleCompact;
  final double serviceCardHeight;
  final bool serviceCardCompact;
  final double dotsGap;
  final double topPad;
  final double bottomPad;
  final double fallbackGap;

  static const _stops = <_HomeLayoutStop>[
    _HomeLayoutStop(
      height: 388,
      banner: 74,
      ranking: 78,
      quickEntry: 48,
      tagBar: 28,
      titleRow: 26,
      titleBottom: 2,
      serviceCard: 89,
      dotsGap: 2,
      topPad: 3,
      bottomPad: 4,
    ),
    _HomeLayoutStop(
      height: 444,
      banner: 84,
      ranking: 88,
      quickEntry: 54,
      tagBar: 28,
      titleRow: 28,
      titleBottom: 3,
      serviceCard: 105,
      dotsGap: 3,
      topPad: 4,
      bottomPad: 6,
    ),
    _HomeLayoutStop(
      height: 512,
      banner: 98,
      ranking: 102,
      quickEntry: 58,
      tagBar: 28,
      titleRow: 30,
      titleBottom: 4,
      serviceCard: 127,
      dotsGap: 4,
      topPad: 5,
      bottomPad: 8,
    ),
    _HomeLayoutStop(
      height: 544,
      banner: 104,
      ranking: 106,
      quickEntry: 62,
      tagBar: 29,
      titleRow: 32,
      titleBottom: 5,
      serviceCard: 134,
      dotsGap: 5,
      topPad: 6,
      bottomPad: 10,
    ),
    _HomeLayoutStop(
      height: 625,
      banner: 122,
      ranking: 116,
      quickEntry: 68,
      tagBar: 30,
      titleRow: 32,
      titleBottom: 7,
      serviceCard: 154,
      dotsGap: 6,
      topPad: 11,
      bottomPad: 14,
    ),
  ];

  static HomePrimaryLayoutMetrics resolve({
    required double topWidth,
    required double topHeight,
    required bool hasMultipleServices,
    required double textScale,
  }) {
    final narrowWidth = (topWidth - 32.0) < 336.0;
    final compactWidth = topWidth < 350.0;
    final extraScale = (textScale - 1.0).clamp(0.0, 1.0);
    final extraBanner = (extraScale * 10.0).clamp(0.0, 10.0);
    final extraRanking = (extraScale * 8.0).clamp(0.0, 8.0);
    final extraTag = (extraScale * 12.0).clamp(0.0, 10.0);
    final extraTitle = (extraScale * 10.0).clamp(0.0, 10.0);
    final extraCard = (extraScale * 14.0).clamp(0.0, 14.0);
    final totalTextExtra =
        extraBanner + extraRanking + extraTag + extraTitle + extraCard;
    final effectiveHeight = topHeight - totalTextExtra;

    late double bannerHeight;
    late double rankingHeight;
    late double quickEntryHeight;
    late double tagBarHeight;
    late double titleRowHeight;
    late double titleBottomPadding;
    late double serviceCardHeight;
    late double dotsGap;
    late double topPad;
    late double bottomPad;

    if (effectiveHeight <= _stops.first.height) {
      final s = _stops.first;
      bannerHeight = s.banner;
      rankingHeight = s.ranking;
      quickEntryHeight = s.quickEntry;
      tagBarHeight = s.tagBar;
      titleRowHeight = s.titleRow;
      titleBottomPadding = s.titleBottom;
      serviceCardHeight = s.serviceCard;
      dotsGap = s.dotsGap;
      topPad = s.topPad;
      bottomPad = s.bottomPad;
    } else if (effectiveHeight >= _stops.last.height) {
      final s = _stops.last;
      final extra = effectiveHeight - s.height;
      bannerHeight = s.banner + (extra * 0.24).clamp(0.0, 18.0);
      rankingHeight = s.ranking;
      quickEntryHeight = s.quickEntry;
      tagBarHeight = s.tagBar;
      titleRowHeight = s.titleRow;
      titleBottomPadding = s.titleBottom + (extra * 0.03).clamp(0.0, 1.5);
      serviceCardHeight = s.serviceCard + (extra * 0.28).clamp(0.0, 20.0);
      dotsGap = s.dotsGap;
      topPad = (s.topPad + extra * 0.08).clamp(s.topPad, 18.0);
      bottomPad = (s.bottomPad + extra * 0.12).clamp(s.bottomPad, 22.0);
    } else {
      var low = _stops.first;
      var high = _stops.last;
      for (var i = 0; i < _stops.length - 1; i++) {
        if (effectiveHeight <= _stops[i + 1].height) {
          low = _stops[i];
          high = _stops[i + 1];
          break;
        }
      }
      final t = ((effectiveHeight - low.height) / (high.height - low.height))
          .clamp(0.0, 1.0);
      double lerp(double a, double b) => a + (b - a) * t;
      bannerHeight = lerp(low.banner, high.banner);
      rankingHeight = lerp(low.ranking, high.ranking);
      quickEntryHeight = lerp(low.quickEntry, high.quickEntry);
      tagBarHeight = lerp(low.tagBar, high.tagBar);
      titleRowHeight = lerp(low.titleRow, high.titleRow);
      titleBottomPadding = lerp(low.titleBottom, high.titleBottom);
      serviceCardHeight = lerp(low.serviceCard, high.serviceCard);
      dotsGap = lerp(low.dotsGap, high.dotsGap);
      topPad = lerp(low.topPad, high.topPad);
      bottomPad = lerp(low.bottomPad, high.bottomPad);
    }

    bannerHeight += extraBanner;
    rankingHeight += extraRanking;
    tagBarHeight += extraTag;
    titleRowHeight += extraTitle;
    serviceCardHeight += extraCard;

    if (narrowWidth) {
      rankingHeight = math.min(rankingHeight, 106.0 + extraRanking);
    }

    final maxServiceCardHeight = 174.0 + extraCard;
    if (!hasMultipleServices) {
      final freedDots = dotsGap + 14.0;
      serviceCardHeight = math.min(
        maxServiceCardHeight,
        serviceCardHeight + freedDots * 0.45,
      );
    }

    final actualDotsHeight = hasMultipleServices ? (dotsGap + 14.0) : 0.0;
    final fixedTotal =
        topPad +
        bottomPad +
        bannerHeight +
        rankingHeight +
        quickEntryHeight +
        tagBarHeight +
        titleRowHeight +
        titleBottomPadding +
        serviceCardHeight +
        actualDotsHeight;

    const minSafeGap = 4.0;
    final needsScroll = topHeight < fixedTotal + minSafeGap * 4;

    return HomePrimaryLayoutMetrics(
      needsScroll: needsScroll,
      bannerHeight: bannerHeight,
      rankingHeight: rankingHeight,
      quickEntryHeight: quickEntryHeight,
      quickEntryCompact: compactWidth || quickEntryHeight < 64.0,
      tagBarHeight: tagBarHeight,
      tagBarCompact: compactWidth || tagBarHeight < 29.5,
      titleRowHeight: titleRowHeight,
      titleBottomPadding: titleBottomPadding,
      titleCompact: compactWidth || titleRowHeight < 31.0,
      serviceCardHeight: serviceCardHeight,
      serviceCardCompact: compactWidth || serviceCardHeight < 140.0,
      dotsGap: dotsGap,
      topPad: topPad,
      bottomPad: bottomPad,
      fallbackGap: 6.0,
    );
  }
}

class _HomeLayoutStop {
  const _HomeLayoutStop({
    required this.height,
    required this.banner,
    required this.ranking,
    required this.quickEntry,
    required this.tagBar,
    required this.titleRow,
    required this.titleBottom,
    required this.serviceCard,
    required this.dotsGap,
    required this.topPad,
    required this.bottomPad,
  });

  final double height;
  final double banner;
  final double ranking;
  final double quickEntry;
  final double tagBar;
  final double titleRow;
  final double titleBottom;
  final double serviceCard;
  final double dotsGap;
  final double topPad;
  final double bottomPad;
}
