import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'gacha/companion_gacha_carousel.dart';
import 'gacha/companion_gacha_models.dart';
import 'gacha/companion_gacha_painters.dart';
import 'home_dual_screen_deck.dart';

export 'gacha/companion_gacha_models.dart'
    show CompanionGachaCatalog, CompanionGachaPrompt;

/// 首页次屏「心愿匹配」焦点舞台模块：
/// - 去除外层框中框与装饰噪点，以单行轻胶囊心愿条 + 3D 循环焦点人像卡呈现；
/// - 支持左右循环滑动切卡与 3D 景深过渡特效，切换心愿或点击「重新匹配」触发翻牌刷新 3 位高契合陪玩。
class HomeCompanionGachaModule extends StatefulWidget {
  const HomeCompanionGachaModule({
    super.key,
    required this.companions,
    required this.onSelectCompanion,
    this.onReturnToHall,
    this.random,
    this.expandedStage = false,
    this.onWishThemeChanged,
    this.onOrbitChanged,
  });

  final List<Companion> companions;
  final ValueChanged<Companion> onSelectCompanion;
  final VoidCallback? onReturnToHall;
  final math.Random? random;
  final bool expandedStage;
  final void Function(Color primary, Color secondary, {bool pulse})?
  onWishThemeChanged;
  final ValueChanged<double>? onOrbitChanged;

  @override
  State<HomeCompanionGachaModule> createState() =>
      _HomeCompanionGachaModuleState();
}

class _HomeCompanionGachaModuleState extends State<HomeCompanionGachaModule>
    with TickerProviderStateMixin {
  late final math.Random _random;
  late final AnimationController _drawController;
  late final AnimationController _shuffleSpinController;

  late List<CompanionGachaPrompt> _visiblePrompts;
  CompanionGachaPrompt? _activePrompt;
  List<Companion> _drawnCompanions = const [];
  int _carouselResetToken = 0;
  int _promptGeneration = 0;
  bool _hasDrawn = false;
  final List<Timer> _hapticTimers = <Timer>[];

  CompanionGachaPrompt get _themePrompt =>
      _activePrompt ?? _visiblePrompts.first;

  @override
  void initState() {
    super.initState();
    _random = widget.random ?? math.Random();
    _visiblePrompts = CompanionGachaCatalog.initialPrompts();
    _activePrompt = _visiblePrompts.first;

    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 920),
    );
    _shuffleSpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    if (widget.companions.isNotEmpty) {
      _drawnCompanions = CompanionGachaCatalog.drawCompanions(
        companions: widget.companions,
        prompt: _themePrompt,
        previousIds: const {},
        random: _random,
      );
      _hasDrawn = _drawnCompanions.isNotEmpty;
      if (_hasDrawn) {
        _drawController.value = 1.0;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prompt = _themePrompt;
      widget.onWishThemeChanged?.call(
        prompt.accentColor,
        prompt.secondaryColor,
        pulse: false,
      );
    });
  }

  @override
  void didUpdateWidget(HomeCompanionGachaModule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.companions.isNotEmpty && _drawnCompanions.isEmpty) {
      _drawnCompanions = CompanionGachaCatalog.drawCompanions(
        companions: widget.companions,
        prompt: _themePrompt,
        previousIds: const {},
        random: _random,
      );
      _carouselResetToken += 1;
      _hasDrawn = _drawnCompanions.isNotEmpty;
      if (_hasDrawn) {
        _drawController.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _cancelHapticTimers();
    _drawController.dispose();
    _shuffleSpinController.dispose();
    super.dispose();
  }

  void _cancelHapticTimers() {
    for (final timer in _hapticTimers) {
      timer.cancel();
    }
    _hapticTimers.clear();
  }

  void _scheduleCardFlipHaptics({required bool disableAnimations}) {
    _cancelHapticTimers();
    HapticFeedback.selectionClick();
    if (disableAnimations) {
      HapticFeedback.mediumImpact();
      return;
    }

    _hapticTimers.addAll([
      Timer(const Duration(milliseconds: 280), () {
        if (mounted) HapticFeedback.lightImpact();
      }),
      Timer(const Duration(milliseconds: 420), () {
        if (mounted) HapticFeedback.lightImpact();
      }),
      Timer(const Duration(milliseconds: 580), () {
        if (mounted) HapticFeedback.mediumImpact();
      }),
    ]);
  }

  void _handleSelectPrompt(CompanionGachaPrompt prompt) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final previousIds = _drawnCompanions.map((item) => item.id).toSet();
    final nextCompanions = CompanionGachaCatalog.drawCompanions(
      companions: widget.companions,
      prompt: prompt,
      previousIds: previousIds,
      random: _random,
    );
    final nextPrompts = CompanionGachaCatalog.rotatePromptsKeepingActive(
      current: _visiblePrompts,
      active: prompt,
      random: _random,
    );

    _scheduleCardFlipHaptics(disableAnimations: disableAnimations);

    setState(() {
      _activePrompt = prompt;
      _drawnCompanions = nextCompanions;
      _carouselResetToken += 1;
      _visiblePrompts = nextPrompts;
      _promptGeneration += 1;
      _hasDrawn = true;
    });

    if (disableAnimations) {
      _drawController.value = 1.0;
    } else {
      _drawController.forward(from: 0);
      _shuffleSpinController.forward(from: 0);
    }
    widget.onWishThemeChanged?.call(
      prompt.accentColor,
      prompt.secondaryColor,
      pulse: true,
    );
  }

  void _handleRedrawCurrent() {
    final targetPrompt = _activePrompt ?? _visiblePrompts.first;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final previousIds = _drawnCompanions.map((item) => item.id).toSet();
    final nextCompanions = CompanionGachaCatalog.drawCompanions(
      companions: widget.companions,
      prompt: targetPrompt,
      previousIds: previousIds,
      random: _random,
    );

    _scheduleCardFlipHaptics(disableAnimations: disableAnimations);

    setState(() {
      _activePrompt = targetPrompt;
      _drawnCompanions = nextCompanions;
      _carouselResetToken += 1;
      _hasDrawn = true;
    });

    if (disableAnimations) {
      _drawController.value = 1.0;
    } else {
      _drawController.forward(from: 0);
    }
    widget.onWishThemeChanged?.call(
      targetPrompt.accentColor,
      targetPrompt.secondaryColor,
      pulse: true,
    );
  }

  void _handleManualRotatePrompts() {
    HapticFeedback.selectionClick();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final active = _themePrompt;
    final nextPrompts = CompanionGachaCatalog.rotatePromptsKeepingActive(
      current: _visiblePrompts,
      active: active,
      random: _random,
    );
    setState(() {
      _visiblePrompts = nextPrompts;
      _promptGeneration += 1;
    });
    if (!disableAnimations) {
      _shuffleSpinController.forward(from: 0);
    }
  }

  void _handleTapMysteryDeck() {
    if (_visiblePrompts.isEmpty) return;
    final picked = _visiblePrompts[_random.nextInt(_visiblePrompts.length)];
    _handleSelectPrompt(picked);
  }

  @override
  Widget build(BuildContext context) {
    final themePrompt = _themePrompt;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final backdropOpacity = widget.expandedStage
        ? cascadeStageBackdropOpacity(context)
        : 1.0;
    final showBottomActions =
        _drawnCompanions.isNotEmpty || widget.onReturnToHall != null;

    final content = widget.expandedStage
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeCascadeSlideBlock(
                topOrder: 0,
                bottomOrder: 2,
                child: _buildWishPillRow(disableAnimations),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: HomeCascadeSlideBlock(
                  topOrder: 1,
                  bottomOrder: 1,
                  child: _buildSpotlightStage(
                    themePrompt,
                    disableAnimations: disableAnimations,
                  ),
                ),
              ),
              if (showBottomActions) ...[
                const SizedBox(height: 10),
                HomeCascadeSlideBlock(
                  topOrder: 2,
                  bottomOrder: 0,
                  child: _buildBottomActions(themePrompt),
                ),
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildWishPillRow(disableAnimations),
              const SizedBox(height: 12),
              SizedBox(
                height: 310,
                child: _buildSpotlightStage(
                  themePrompt,
                  disableAnimations: disableAnimations,
                ),
              ),
              if ((_hasDrawn && _drawnCompanions.isNotEmpty) ||
                  widget.onReturnToHall != null) ...[
                const SizedBox(height: 12),
                _buildBottomActions(themePrompt),
              ],
            ],
          );

    return Stack(
      key: const Key('home-companion-gacha-module'),
      clipBehavior: Clip.none,
      children: [
        if (!widget.expandedStage)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: backdropOpacity,
                child: CustomPaint(
                  painter: GachaStageBackdropPainter(
                    accentColor: themePrompt.accentColor,
                    secondaryColor: themePrompt.secondaryColor,
                  ),
                ),
              ),
            ),
          ),
        content,
      ],
    );
  }

  /// 单行轻胶囊心愿选择栏 + 右侧极简刷新圆标。
  Widget _buildWishPillRow(bool disableAnimations) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Expanded(
              child: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.90, 1.0],
                ).createShader(bounds),
                blendMode: BlendMode.dstIn,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    children: [
                      for (var i = 0; i < _visiblePrompts.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        AnimatedSwitcher(
                          duration: disableAnimations
                              ? Duration.zero
                              : Duration(milliseconds: 220 + i * 35),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeIn,
                          child: _WishPillChip(
                            key: ValueKey(
                              'wish-$i-${_visiblePrompts[i].id}-$_promptGeneration',
                            ),
                            chipKey: Key('gacha-prompt-chip-$i'),
                            prompt: _visiblePrompts[i],
                            selected:
                                _activePrompt?.id == _visiblePrompts[i].id,
                            onTap: () =>
                                _handleSelectPrompt(_visiblePrompts[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: '换一批心愿',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('gacha-shuffle-prompts'),
                  onTap: _handleManualRotatePrompts,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: OriginColors.raised,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: OriginColors.border,
                        width: 0.9,
                      ),
                    ),
                    child: Center(
                      child: RotationTransition(
                        turns: _shuffleSpinController,
                        child: const Icon(
                          Icons.autorenew_rounded,
                          size: 16,
                          color: OriginColors.secondary,
                        ),
                      ),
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

  /// 3D 循环焦点人像舞台 + 底部指示器。
  Widget _buildSpotlightStage(
    CompanionGachaPrompt themePrompt, {
    required bool disableAnimations,
  }) {
    if (widget.companions.isEmpty) {
      return const Center(
        child: Text(
          '暂无在线陪玩',
          style: TextStyle(color: OriginColors.secondary, fontSize: 13),
        ),
      );
    }

    final slotCount = _hasDrawn
        ? _drawnCompanions.length
        : math.min(
            CompanionGachaCatalog.drawCardCount,
            widget.companions.length,
          );

    return CompanionGachaSpotlightCarousel(
      companions: _drawnCompanions,
      slotCount: slotCount,
      prompt: themePrompt,
      drawAnimation: _drawController,
      isRevealed: _hasDrawn,
      resetToken: _carouselResetToken,
      disableAnimations: disableAnimations,
      onSelectCompanion: widget.onSelectCompanion,
      onTapMystery: _handleTapMysteryDeck,
      onOrbitChanged: widget.onOrbitChanged,
    );
  }

  /// 底部居中主操作按钮 + 弱化「返回大厅」次操作按钮。
  Widget _buildBottomActions(CompanionGachaPrompt themePrompt) {
    final hasRedraw = _drawnCompanions.isNotEmpty;
    final onReturnToHall = widget.onReturnToHall;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasRedraw)
          Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('gacha-redraw-button'),
                onTap: _handleRedrawCurrent,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xFFD6C2FF),
                        Color(0xFFE2FF7A),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD6C2FF).withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(-4, 4),
                      ),
                      BoxShadow(
                        color: OriginColors.signal.withValues(alpha: 0.24),
                        blurRadius: 18,
                        offset: const Offset(4, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.autorenew_rounded,
                        size: 17,
                        color: OriginColors.bgDeep,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '重新匹配',
                        style: TextStyle(
                          color: OriginColors.bgDeep,
                          fontSize: 14.5,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (onReturnToHall != null) ...[
          if (hasRedraw) const SizedBox(height: 8),
          Center(
            child: Semantics(
              button: true,
              label: '返回大厅',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('gacha-return-hall-button'),
                  onTap: onReturnToHall,
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 16,
                          color: OriginColors.secondary.withValues(alpha: 0.68),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '返回大厅',
                          style: TextStyle(
                            color: OriginColors.secondary.withValues(
                              alpha: 0.78,
                            ),
                            fontSize: 12.5,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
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

/// 单行轻胶囊心愿词选项（无图标盒、无副标题、无尾部星标）。
class _WishPillChip extends StatefulWidget {
  const _WishPillChip({
    super.key,
    required this.chipKey,
    required this.prompt,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final CompanionGachaPrompt prompt;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_WishPillChip> createState() => _WishPillChipState();
}

class _WishPillChipState extends State<_WishPillChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final prompt = widget.prompt;
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 100),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: widget.chipKey,
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            if (_pressed != value) setState(() => _pressed = value);
          },
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: widget.selected
                  ? prompt.accentColor.withValues(alpha: 0.16)
                  : OriginColors.raised,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: widget.selected
                    ? prompt.accentColor.withValues(alpha: 0.78)
                    : OriginColors.border,
                width: widget.selected ? 1.15 : 0.9,
              ),
            ),
            child: Text(
              prompt.label,
              maxLines: 1,
              style: TextStyle(
                color: widget.selected ? Colors.white : OriginColors.secondary,
                fontSize: 12.5,
                height: 1.1,
                fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
