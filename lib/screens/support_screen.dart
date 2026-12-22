import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_client.dart';
import '../core/api/api_error.dart';
import '../core/app_state.dart';
import 'identity_screen.dart';
import '../core/theme.dart';
import '../features/reception/reception_repository.dart';
import '../features/reception/reception_state.dart';
import '../widgets/find_channel_refresh.dart';
import '../widgets/discovery_interactions.dart';
import '../widgets/origin_ui.dart';
import '../widgets/support_agent_card.dart';
import '../widgets/support_agent_picker_sheet.dart';
import '../widgets/support_guided_matcher.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'support_chat_screen.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({
    super.key,
    this.embedded = false,
    this.onBrowseServices,
    this.random,
    this.scrollToTopSignal,
  });

  final bool embedded;
  final VoidCallback? onBrowseServices;
  final math.Random? random;
  final Listenable? scrollToTopSignal;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final body = SignedInGate(
      title: '客服接待',
      subtitle: '请客服帮你找陪玩',
      safeTop: !embedded,
      scene: BackdropScene.find,
      transparentBackdrop: embedded,
      child: _SupportLobby(
        key: ObjectKey(state.currentUser),
        state: state,
        embedded: embedded,
        onBrowseServices: onBrowseServices,
        random: random,
        scrollToTopSignal: scrollToTopSignal,
      ),
    );
    if (embedded) return body;
    return Material(type: MaterialType.transparency, child: body);
  }
}

class _SupportLobby extends StatefulWidget {
  const _SupportLobby({
    super.key,
    required this.state,
    required this.embedded,
    this.onBrowseServices,
    this.random,
    this.scrollToTopSignal,
  });

  final ClubState state;
  final bool embedded;
  final VoidCallback? onBrowseServices;
  final math.Random? random;
  final Listenable? scrollToTopSignal;

  @override
  State<_SupportLobby> createState() => _SupportLobbyState();
}

class _SupportLobbyState extends State<_SupportLobby> {
  final ScrollController _scrollController = ScrollController();
  int page = 1;
  int _revealEpoch = 0;
  bool busy = false;
  final requests = <String, String>{};
  ({ActiveReception source, SupportAgent target})? pendingSwitch;
  late final owner = widget.state.currentUser;
  bool get isCurrent => mounted && identical(owner, widget.state.currentUser);
  late Future<PageResult<SupportAgent>> directory = _agents();
  late Future<ActiveReception?> current = _current();

  String _selectedScene = SupportGuidedMatcher.scenes.first;
  final Set<String> _selectedPrefs = <String>{};
  int _glintToken = 0;

  void _handleScrollToTop() {
    if (!mounted) return;
    animateScrollControllerToTop(context, _scrollController);
  }

  @override
  void initState() {
    super.initState();
    widget.scrollToTopSignal?.addListener(_handleScrollToTop);
  }

  @override
  void didUpdateWidget(_SupportLobby oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopSignal != widget.scrollToTopSignal) {
      oldWidget.scrollToTopSignal?.removeListener(_handleScrollToTop);
      widget.scrollToTopSignal?.addListener(_handleScrollToTop);
    }
  }

  @override
  void dispose() {
    widget.scrollToTopSignal?.removeListener(_handleScrollToTop);
    _scrollController.dispose();
    super.dispose();
  }

  Future<ActiveReception?> _current() async =>
      widget.state.reception?.current();

  Future<PageResult<SupportAgent>> _agents() async =>
      widget.state.reception?.agents(page) ??
      Future.value(
        const PageResult(
          list: [SupportAgent('demo', '演示客服', '在本机体验文字咨询流程', '演示', true)],
          total: 1,
        ),
      );

  void _refresh([int? next]) => setState(() {
    page = next ?? page;
    _revealEpoch++;
    directory = _agents();
    current = _current();
  });

  Future<void> _pullRefresh() async {
    final nextDirectory = _agents();
    final nextCurrent = _current();
    setState(() {
      _revealEpoch++;
      directory = nextDirectory;
      current = nextCurrent;
    });
    try {
      await Future.wait<Object?>([nextDirectory, nextCurrent]);
    } catch (_) {
      // 错误状态由对应 FutureBuilder 渲染提示横幅
    }
  }

  Future<String?> _chooseOther(
    ActiveReception source,
    SupportAgent target,
  ) async {
    final retrying = pendingSwitch != null;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(retrying ? '重试切换客服？' : '改由${target.name}接待？'),
        content: Text(
          retrying ? '确认上次改选${target.name}的结果。' : '你正在等待${source.agentName}接入。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('查看当前咨询'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(retrying ? '重试切换' : '确认切换客服'),
          ),
        ],
      ),
    );
    if (!isCurrent || confirm == null) return null;
    final actual = await _current();
    if (!mounted || !isCurrent) return null;
    if (!confirm) return actual?.roomId;
    final request = source.round.request!;
    if (!retrying &&
        (actual?.roomId != source.roomId ||
            actual?.agentId != source.agentId ||
            actual?.round.request != request ||
            actual?.canSwitch != true)) {
      showOriginMessage(context, '接待状态已变化，请查看当前咨询');
      return null;
    }
    pendingSwitch = (source: source, target: target);
    try {
      final roomId = await widget.state.reception!.switchWaiting(
        source.roomId,
        request,
        target.id,
      );
      pendingSwitch = null;
      return roomId;
    } on ApiError catch (error) {
      // Only a definitive rejection releases this command. A lost receipt is replayed verbatim.
      if (const {
        400,
        403,
        404,
        1002015009,
        1002015022,
        1002015025,
        1002015028,
        1002015029,
      }.contains(error.code)) {
        pendingSwitch = null;
      }
      rethrow;
    }
  }

  Future<void> _contact({
    SupportAgent? agent,
    String initialDraft = '',
    bool preferCurrentActive = false,
  }) async {
    if (busy) return;
    final state = widget.state;
    if (state.isLive && !state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    setState(() => busy = true);
    try {
      final active = await _current();
      if (!mounted || !isCurrent) return;
      if (active != null) requests.remove(active.agentId);
      // The current read may prove a switch whose response never reached this phone.
      final unresolved = pendingSwitch;
      if (unresolved != null &&
          active != null &&
          active.agentId == unresolved.target.id &&
          active.roomId != unresolved.source.roomId &&
          active.round.request?.id != unresolved.source.round.request?.id &&
          (active.round.request != null || active.round.workStatus == 2)) {
        pendingSwitch = null;
      }
      String? roomId;
      final attempt = pendingSwitch;
      if (agent != null && attempt != null) {
        if (agent.id != attempt.target.id) {
          showOriginMessage(context, '请先确认上次切换客服的结果');
          return;
        }
        roomId = await _chooseOther(attempt.source, attempt.target);
      } else if (active != null) {
        if (!preferCurrentActive &&
            agent != null &&
            active.agentId != agent.id) {
          if (!active.canSwitch || !agent.canContact) {
            showOriginMessage(context, active.switchDisabledReason);
            return;
          }
          roomId = await _chooseOther(active, agent);
        } else {
          roomId = active.roomId;
        }
      } else if (agent == null) {
        showOriginMessage(context, '本轮接待已结束');
        return;
      } else {
        final requestNo = requests.putIfAbsent(
          agent.id,
          () => const Uuid().v4(),
        );
        roomId = await state.reception?.start(agent.id, requestNo) ?? 'demo';
        requests.remove(agent.id);
      }
      if (!mounted || !isCurrent || roomId == null) return;
      await pushScreen(
        context,
        SupportChatScreen(
          roomId: roomId,
          owner: owner,
          initialDraft: initialDraft,
        ),
      );
    } catch (error) {
      if (mounted && isCurrent) {
        showOriginMessage(
          context,
          error is ApiError ? error.message : '接待状态暂不可用，请重试',
        );
      }
    } finally {
      if (isCurrent) {
        setState(() {
          busy = false;
          current = _current();
        });
      }
    }
  }

  Future<void> _dispatchGuidedPrompt(
    String prompt,
    List<SupportAgent> loadedAgents, {
    required bool hasActiveReception,
  }) async {
    if (busy) return;
    final state = widget.state;
    if (state.isLive && !state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    if (hasActiveReception) {
      await _contact(initialDraft: prompt, preferCurrentActive: true);
      return;
    }
    var agents = loadedAgents;
    if (agents.isEmpty) {
      try {
        agents = (await directory).list;
      } catch (_) {
        agents = const [];
      }
    }
    if (!mounted || !isCurrent) return;
    final hasAvailable = agents.any((seat) => seat.canContact);
    if (!hasAvailable) {
      showOriginMessage(context, '当前暂无可连线的在线客服');
      return;
    }
    final picked = await showSupportAgentPickerSheet(
      context,
      agents: agents,
      promptPreview: prompt,
      random: widget.random,
    );
    if (!mounted || !isCurrent || picked == null) return;
    await _contact(
      agent: picked,
      initialDraft: prompt,
      preferCurrentActive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<PageResult<SupportAgent>>(
      future: directory,
      builder: (context, dirSnapshot) {
        final agents = dirSnapshot.data?.list ?? const <SupportAgent>[];
        final hasAvailableSeat = agents.any((item) => item.canContact);

        return FindChannelPullToRefresh(
          channel: FindRefreshChannel.support,
          onRefresh: _pullRefresh,
          child: CustomScrollView(
            key: const PageStorageKey('support-scroll'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SupportTopBar(
                        busy: busy,
                        onRefresh: () {
                          HapticFeedback.selectionClick();
                          _refresh();
                        },
                      ),
                      const SizedBox(height: 12),
                      if (pendingSwitch case final attempt?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _SupportNoticeBanner(
                            title: '切换至${attempt.target.name}的结果待确认',
                            actionLabel: '重试切换',
                            tone: OriginColors.warning,
                            onPressed: busy
                                ? null
                                : () => _contact(agent: attempt.target),
                          ),
                        ),
                      FutureBuilder<ActiveReception?>(
                        future: current,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _SupportNoticeBanner(
                                title: '${snapshot.error}',
                                actionLabel: '重试',
                                tone: OriginColors.danger,
                                onPressed: _refresh,
                              ),
                            );
                          }
                          final active = snapshot.data;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (active != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: ActiveReceptionCard(
                                    active: active,
                                    busy: busy,
                                    onResume: () => _contact(),
                                  ),
                                ),
                              SupportGuidedMatcher(
                                selectedScene: _selectedScene,
                                selectedPrefs: _selectedPrefs,
                                onSelectScene: (scene) {
                                  setState(() {
                                    _selectedScene = scene;
                                    _glintToken++;
                                  });
                                },
                                onTogglePref: (pref) {
                                  setState(() {
                                    if (!_selectedPrefs.add(pref)) {
                                      _selectedPrefs.remove(pref);
                                    }
                                    _glintToken++;
                                  });
                                },
                                onSubmit: (prompt) => _dispatchGuidedPrompt(
                                  prompt,
                                  agents,
                                  hasActiveReception: active != null,
                                ),
                                glintToken: _glintToken,
                                busy: busy,
                                hasAvailableSeat:
                                    dirSnapshot.connectionState !=
                                        ConnectionState.done ||
                                    hasAvailableSeat,
                                hasActiveReception: active != null,
                                onBrowseServices: widget.onBrowseServices,
                              ),
                              const SizedBox(height: 14),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (dirSnapshot.connectionState != ConnectionState.done)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (dirSnapshot.hasError)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverToBoxAdapter(
                    child: _SupportNoticeBanner(
                      title: '${dirSnapshot.error}',
                      actionLabel: '重试',
                      tone: OriginColors.danger,
                      onPressed: _refresh,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: _buildAgentSliver(dirSnapshot.requireData),
                ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return content;
    return AppBackdrop(scene: BackdropScene.find, child: content);
  }

  Widget _buildAgentSliver(PageResult<SupportAgent> result) {
    final firstAvailableId = result.list
        .where((item) => item.canContact)
        .map((item) => item.id)
        .firstOrNull;

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result.list.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 17,
                    decoration: BoxDecoration(
                      color: TwitchDiscoveryColors.supportMint,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    '在线接待席位',
                    style: TextStyle(
                      color: OriginColors.text,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: TwitchDiscoveryColors.pillBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    child: Text(
                      '${result.total} 位',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    '点击卡片直接连线',
                    style: TextStyle(
                      color: OriginColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          if (result.list.isEmpty)
            TwitchEmptyState(
              icon: Icons.headset_off_rounded,
              title: '暂无客服在线',
              subtitle: '可先浏览服务项目或陪玩大厅挑选心仪陪玩',
              accent: TwitchDiscoveryColors.supportMint,
              actionLabel: widget.onBrowseServices != null ? '去逛逛服务' : null,
              onAction: widget.onBrowseServices,
            ),
          for (var i = 0; i < result.list.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StaggeredRevealItem(
                index: i,
                epoch: _revealEpoch,
                child: SupportAgentCard(
                  agent: result.list[i],
                  busy: busy,
                  recommended: result.list[i].id == firstAvailableId,
                  onContact: () => _contact(agent: result.list[i]),
                ),
              ),
            ),
          if (page > 1 || page * 20 < result.total)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TactilePressScale(
                  enabled: page > 1,
                  child: TextButton(
                    onPressed: page > 1 ? () => _refresh(page - 1) : null,
                    child: const Text('上一页'),
                  ),
                ),
                Text(
                  '第 $page 页',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TactilePressScale(
                  enabled: page * 20 < result.total,
                  child: TextButton(
                    onPressed: page * 20 < result.total
                        ? () => _refresh(page + 1)
                        : null,
                    child: const Text('下一页'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SupportTopBar extends StatelessWidget {
  const _SupportTopBar({required this.busy, required this.onRefresh});

  final bool busy;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    const mint = TwitchDiscoveryColors.supportMint;
    return Row(
      children: [
        Container(
          width: 4,
          height: 17,
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 9),
        const Text(
          '客服接待',
          style: TextStyle(
            color: OriginColors.text,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: mint.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: mint.withValues(alpha: .38)),
          ),
          child: const Text(
            '1 对 1 极速配对',
            style: TextStyle(
              color: mint,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const Spacer(),
        TactilePressScale(
          enabled: !busy,
          child: SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              tooltip: '刷新客服',
              onPressed: busy ? null : onRefresh,
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.refresh_rounded,
                size: 18,
                color: OriginColors.secondary,
              ),
              style: IconButton.styleFrom(
                backgroundColor: TwitchDiscoveryColors.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                  side: const BorderSide(
                    color: TwitchDiscoveryColors.pillBorder,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SupportNoticeBanner extends StatelessWidget {
  const _SupportNoticeBanner({
    required this.title,
    required this.actionLabel,
    required this.tone,
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final Color tone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: .5)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: tone, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: OriginColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(onPressed: onPressed, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
