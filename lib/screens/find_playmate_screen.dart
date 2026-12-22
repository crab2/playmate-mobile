import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companions_screen.dart';
import 'services_screen.dart';
import 'support_screen.dart';

enum FindMethod {
  support('客服'),
  services('服务'),
  companions('陪玩');

  const FindMethod(this.label);
  final String label;
}

class FindPlaymateScreen extends StatefulWidget {
  const FindPlaymateScreen({
    super.key,
    required this.method,
    required this.onSelect,
    this.serviceTags = const [],
    this.serviceCategoryKeyword = '',
    this.catalogEntry = 0,
    this.isActive = true,
  });

  final FindMethod method;
  final List<String> serviceTags;
  final String serviceCategoryKeyword;
  final int catalogEntry;
  final ValueChanged<FindMethod> onSelect;
  final bool isActive;

  @override
  State<FindPlaymateScreen> createState() => _FindPlaymateScreenState();
}

class _FindPlaymateScreenState extends State<FindPlaymateScreen> {
  late final PageController _pageController = PageController(
    initialPage: widget.method.index,
  );
  late final Map<FindMethod, ValueNotifier<int>> _scrollToTopSignals = {
    for (final method in FindMethod.values) method: ValueNotifier<int>(0),
  };
  FindMethod? _swipeTarget;

  @override
  void didUpdateWidget(FindPlaymateScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.method == widget.method) return;
    if (_swipeTarget == widget.method) {
      _swipeTarget = null;
      return;
    }
    _swipeTarget = null;
    if (!_pageController.hasClients) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _pageController.jumpToPage(widget.method.index);
    } else {
      _pageController.animateToPage(
        widget.method.index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final signal in _scrollToTopSignals.values) {
      signal.dispose();
    }
    super.dispose();
  }

  List<TwitchChannelItem<FindMethod>> _channels(ClubState state) {
    final onlineCount = state.companions
        .where((item) => item.availability == CompanionAvailability.online)
        .length;
    final serviceCount = state.services.length;
    return [
      const TwitchChannelItem(
        value: FindMethod.support,
        buttonKey: Key('find-support'),
        label: '客服',
        subtitle: '在线接待',
        icon: Icons.headset_mic_rounded,
        accent: TwitchDiscoveryColors.supportMint,
        highlightColor: TwitchDiscoveryColors.supportHighlight,
        showLiveDot: true,
      ),
      TwitchChannelItem(
        value: FindMethod.services,
        buttonKey: const Key('find-services'),
        label: '服务',
        subtitle: serviceCount > 0 ? '$serviceCount 项精选' : '严选服务',
        icon: Icons.grid_view_rounded,
        accent: TwitchDiscoveryColors.serviceLime,
        highlightColor: TwitchDiscoveryColors.serviceHighlight,
        badgeText: serviceCount > 0 ? '$serviceCount' : null,
      ),
      TwitchChannelItem(
        value: FindMethod.companions,
        buttonKey: const Key('find-companions'),
        label: '陪玩',
        subtitle: onlineCount > 0 ? '$onlineCount 人可约' : '陪玩大厅',
        icon: Icons.sports_esports_rounded,
        accent: TwitchDiscoveryColors.companionViolet,
        highlightColor: TwitchDiscoveryColors.companionHighlight,
        badgeText: onlineCount > 0 ? '$onlineCount' : null,
        showLiveDot: onlineCount > 0,
      ),
    ];
  }

  Widget _channelBody(FindMethod method) {
    final child = switch (method) {
      FindMethod.support => SupportScreen(
        embedded: true,
        onBrowseServices: () => widget.onSelect(FindMethod.services),
        scrollToTopSignal: _scrollToTopSignals[FindMethod.support],
      ),
      FindMethod.services => ServicesScreen(
        key: ValueKey(widget.catalogEntry),
        initialTags: widget.serviceTags,
        initialCategoryKeyword: widget.serviceCategoryKeyword,
        embedded: true,
        scrollToTopSignal: _scrollToTopSignals[FindMethod.services],
      ),
      FindMethod.companions => CompanionsScreen(
        embedded: true,
        scrollToTopSignal: _scrollToTopSignals[FindMethod.companions],
      ),
    };
    return _KeepAliveChannelPage(key: ValueKey(method), child: child);
  }

  Widget _buildAnimatedChannelPage(BuildContext context, int index) {
    final method = FindMethod.values[index];
    final body = _channelBody(method);

    // 保持外层包装节点结构恒定，避免滑动起止瞬间触发子页面卸载重建（reload）
    return AnimatedBuilder(
      key: ValueKey(method),
      animation: _pageController,
      child: body,
      builder: (context, child) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        final currentPage =
            (_pageController.hasClients &&
                _pageController.position.haveDimensions)
            ? (_pageController.page ?? widget.method.index.toDouble())
            : widget.method.index.toDouble();
        final delta = (index - currentPage).clamp(-1.0, 1.0);
        final absDelta = delta.abs();
        final offscreen = (index - currentPage).abs() >= 0.999;
        final animate = !disableAnimations && absDelta >= 0.002 && !offscreen;

        final scale = animate
            ? math.max(0.92, 1.0 - absDelta * 0.048)
            : 1.0;
        final opacity = animate
            ? (1.0 - absDelta * 0.26).clamp(0.74, 1.0)
            : 1.0;
        final tilt = animate ? delta * 0.055 : 0.0;
        final parallaxX = animate ? -delta * 10.0 : 0.0;
        final matrix = animate
            ? (Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..rotateY(tilt))
            : Matrix4.identity();

        return Offstage(
          offstage: offscreen,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(parallaxX, 0),
              child: Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return AppBackdrop(
      scene: BackdropScene.find,
      safeTop: false,
      pageProgress: _pageController,
      initialChannel: widget.method.index,
      isActive: widget.isActive,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: TwitchChannelSwitcher<FindMethod>(
              items: _channels(state),
              selected: widget.method,
              pageProgress: _pageController,
              onSelect: (method) {
                if (method == widget.method) return;
                widget.onSelect(method);
              },
              onReselect: (method) {
                final signal = _scrollToTopSignals[method];
                if (signal != null) signal.value++;
              },
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              allowImplicitScrolling: true,
              itemCount: FindMethod.values.length,
              onPageChanged: (index) {
                final next = FindMethod.values[index];
                if (next == widget.method) return;
                if (next == FindMethod.support &&
                    state.isLive &&
                    !state.authenticated) {
                  final fallbackIndex = widget.method == FindMethod.support
                      ? FindMethod.services.index
                      : widget.method.index;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_pageController.hasClients) return;
                    if (MediaQuery.disableAnimationsOf(context)) {
                      _pageController.jumpToPage(fallbackIndex);
                    } else {
                      _pageController.animateToPage(
                        fallbackIndex,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  });
                  widget.onSelect(next);
                  return;
                }
                _swipeTarget = next;
                widget.onSelect(next);
              },
              itemBuilder: _buildAnimatedChannelPage,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeepAliveChannelPage extends StatefulWidget {
  const _KeepAliveChannelPage({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAliveChannelPage> createState() => _KeepAliveChannelPageState();
}

class _KeepAliveChannelPageState extends State<_KeepAliveChannelPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
