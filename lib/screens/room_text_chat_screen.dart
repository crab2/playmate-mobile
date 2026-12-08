import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/api/api_error.dart';
import '../core/api/json_codec.dart';
import '../core/api/realtime_socket.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/discovery/catalog_mappers.dart';
import '../features/orders/room_models.dart';
import '../features/orders/room_repository.dart';
import '../features/orders/voice_call_state.dart';
import '../features/reception/reception_state.dart';
import '../widgets/chat_voice_bar.dart';
import '../widgets/origin_ui.dart';
import '../widgets/support_reception_status.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'service_detail_screen.dart';
import 'support_chat_screen.dart';

Future<void> openChatVoiceRoom(
  BuildContext context,
  ClubState state, {
  required String roomId,
  required bool support,
  Companion? companion,
}) async {
  if (roomId.isEmpty) return;
  if (support) {
    await pushScreen(
      context,
      SupportChatScreen(owner: state.currentUser, roomId: roomId),
    );
    return;
  }
  await pushScreen(
    context,
    RoomTextChatScreen(
      owner: state.currentUser,
      roomId: roomId,
      companion: companion,
      isSupportChat: false,
    ),
  );
}

Future<void> openCompanionChat(
  BuildContext context,
  Companion companion,
) async {
  if (!await ensureSignedIn(context) || !context.mounted) return;
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final state = ClubScope.of(context);
  if (state.isOwnCompanion(companion)) {
    showOriginMessage(context, '不能与自己的陪玩身份聊天');
    return;
  }
  if (state.isLive && !state.realNameVerified) {
    showOriginMessage(context, '请先在「我的 → 身份」完成实名认证');
    return;
  }
  await pushScreen(
    context,
    RoomTextChatScreen(owner: state.currentUser, companion: companion),
  );
}

class RoomTextChatScreen extends StatefulWidget {
  const RoomTextChatScreen({
    super.key,
    required this.owner,
    this.roomId,
    this.companion,
    this.isSupportChat,
    this.initialDraft = '',
  }) : assert(roomId != null || companion != null);
  final CurrentAccount? owner;
  final String? roomId;
  final Companion? companion;
  final bool? isSupportChat;
  final String initialDraft;
  @override
  State<RoomTextChatScreen> createState() => _RoomTextChatState();
}

class _RoomTextChatState extends State<RoomTextChatScreen> {
  final draft = TextEditingController();
  final startId = const Uuid().v4();
  String? roomId, pendingSendId, error;
  OrderRoomSnapshot? room;
  ReceptionRound? _supportRound;
  List<RoomChatMessage> messages = [];
  bool loading = true, sending = false;
  int refreshNumber = 0;
  late ClubState state;
  StreamSubscription<RealtimeEnvelope>? events;
  StreamSubscription<RealtimeSocketStatus>? connection;
  String subscribed = '';
  bool get current => mounted && identical(state.currentUser, widget.owner);
  OrderRoomSnapshot? get currentRoom =>
      (room != null ? state.chatVoiceRooms[room!.id] : null) ?? room;
  bool get isSupportChat =>
      widget.isSupportChat ??
      (widget.companion == null &&
          (currentRoom == null || !currentRoom!.isOneOnOneChatRoom));
  bool get _supportWaiting =>
      isSupportChat &&
      state.isLive &&
      (_supportRound?.waiting != null ||
          (_supportRound != null && _supportRound!.workStatus == 1));
  bool get _supportEnded =>
      isSupportChat &&
      state.isLive &&
      (_supportRound != null &&
          (_supportRound!.workStatus == 3 || _supportRound!.workStatus == 4));
  bool get canSend =>
      !state.isLive ||
      (currentRoom?.status != 'CLOSED' &&
          currentRoom?.availableActions.contains('SEND_MESSAGE') == true);
  bool get canStartVoice =>
      error == null &&
      !loading &&
      currentRoom != null &&
      !currentRoom!.isClosed &&
      canSend &&
      !_supportWaiting &&
      !_supportEnded;
  String get title =>
      widget.companion?.name ??
      (!isSupportChat &&
              currentRoom != null &&
              currentRoom!.name.isNotEmpty
          ? currentRoom!.name
          : '客服咨询');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    state = ClubScope.of(context);
    if (!current) _unsubscribe();
  }

  @override
  void initState() {
    super.initState();
    roomId = widget.roomId;
    if (widget.initialDraft.isNotEmpty) {
      draft.text = widget.initialDraft;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (roomId != null &&
          state.isChatVoiceRoom(roomId!) &&
          state.voiceRoomMinimized) {
        state.expandVoiceRoom();
      }
      _load();
    });
  }

  @override
  void dispose() {
    _unsubscribe();
    draft.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!current) return;
    setState(() {
      loading = true;
      error = null;
      room = null;
      refreshNumber++;
    });
    _unsubscribe();
    try {
      final target = widget.companion;
      if (!state.isLive) {
        final demoRoomId = target != null
            ? 'demo-chat-${target.id}'
            : (roomId ?? 'demo-support');
        roomId ??= demoRoomId;
        if (target != null) {
          messages = state.demoCompanionChats[target.id] ?? [];
        }
        final demoRoom = OrderRoomSnapshot(
          id: demoRoomId,
          name: target?.name ?? '在线客服',
          chatRoomId: demoRoomId,
          roomPurpose:
              isSupportChat ? 'CUSTOMER_SERVICE' : 'PLAYMATE_PRIVATE',
          members: [
            OrderRoomMember(
              userId: target?.id ?? 'demo-cs',
              name: target?.name ?? '客服专员',
              role: isSupportChat ? '客服' : '陪玩',
              avatarUrl: target?.avatarUrl ?? '',
              userType: isSupportChat ? 1 : 2,
            ),
          ],
        );
        state.cacheChatRoomSnapshot(demoRoom);
        room = demoRoom;
        return;
      }
      final repository = state.rooms!;
      roomId ??= await repository.openCompanionChat(target!.id, startId);
      if (!current) return;
      final detail = await repository.get(roomId!);
      if (!current) return;
      if (detail.id != roomId || detail.chatRoomId.isEmpty) {
        throw const ApiError('文字会话暂不可用，请重试', kind: ApiErrorKind.protocol);
      }
      if (detail.canReadMessages == false) {
        throw const ApiError('当前没有查看此会话的权限', kind: ApiErrorKind.forbidden);
      }
      final history = await repository.messages(detail.chatRoomId);
      if (!current) return;
      state.cacheChatRoomSnapshot(detail);
      setState(() {
        room = detail;
        messages = history
            .where((m) => m.roomId.isEmpty || m.roomId == detail.chatRoomId)
            .toList();
      });
      _subscribe(detail.chatRoomId);
    } catch (failure) {
      if (current) {
        setState(() {
          error = failure is ApiError ? failure.message : '读取会话失败，请重试';
          messages = [];
        });
      }
    } finally {
      if (current) setState(() => loading = false);
    }
  }

  void _subscribe(String id) {
    final socket = state.chatSocket;
    if (socket == null) return;
    subscribed = id;
    void join() {
      if (!current ||
          subscribed != id ||
          socket.status != RealtimeSocketStatus.open) {
        return;
      }
      socket.send(event: 'chat.room.join', data: {'roomId': id});
      final seq = messages.lastOrNull?.messageSeq ?? '';
      socket.send(
        event: 'chat.sync',
        data: {'roomId': id, if (seq.isNotEmpty) 'lastMessageSeq': seq},
      );
    }

    events = socket.messages.listen((event) {
      if (!current || subscribed != id) return;
      final data = asJsonMap(event.data);
      if (asId(data['roomId'], asId(data['chatRoomId'])) != id) return;
      if (event.event == 'chat.message.created') {
        _merge(mapRoomChatMessage(data));
      }
      if (event.event == 'chat.sync' && data['messages'] is List) {
        for (final row in (data['messages'] as List).whereType<Map>()) {
          _merge(mapRoomChatMessage(asJsonMap(row)));
        }
      }
    });
    connection = socket.statuses.listen((status) {
      if (status == RealtimeSocketStatus.open) join();
    });
    join();
  }

  void _unsubscribe() {
    events?.cancel();
    connection?.cancel();
    final socket = state.chatSocket;
    if (subscribed.isNotEmpty &&
        identical(state.currentUser, widget.owner) &&
        socket?.status == RealtimeSocketStatus.open &&
        state.activeVoiceRoom?.chatRoomId != subscribed) {
      socket!.send(event: 'chat.room.leave', data: {'roomId': subscribed});
    }
    subscribed = '';
  }

  void _merge(RoomChatMessage message) {
    if ((message.id.isEmpty && message.clientMessageId.isEmpty) ||
        (message.roomId.isNotEmpty && message.roomId != room?.chatRoomId)) {
      return;
    }
    final index = messages.indexWhere(
      (m) =>
          (message.id.isNotEmpty && m.id == message.id) ||
          (message.clientMessageId.isNotEmpty &&
              m.clientMessageId == message.clientMessageId),
    );
    setState(() {
      if (index < 0) {
        messages = [...messages, message];
      } else {
        messages = [...messages]..[index] = message;
      }
    });
  }

  Future<void> _send() async {
    final text = draft.text.trim();
    if (!current || loading || sending || !canSend || text.isEmpty) return;
    final id = pendingSendId ??= const Uuid().v4();
    setState(() => sending = true);
    try {
      final receipt = state.isLive
          ? await state.rooms!.sendMessage(
              chatRoomId: room!.chatRoomId,
              content: text,
              clientMessageId: id,
            )
          : RoomChatMessage(id: id, content: text, senderName: '我', mine: true);
      if (!current) return;
      if (receipt.id.isEmpty ||
          (receipt.roomId.isNotEmpty && receipt.roomId != room?.chatRoomId)) {
        throw const ApiError('消息回执异常，请重试', kind: ApiErrorKind.protocol);
      }
      _merge(receipt);
      if (!state.isLive && widget.companion != null) {
        state.demoCompanionChats[widget.companion!.id] = messages;
      }
      draft.clear();
      pendingSendId = null;
    } catch (failure) {
      if (mounted && current) {
        showOriginMessage(
          context,
          failure is ApiError ? failure.message : '发送失败，请重试',
        );
      }
    } finally {
      if (current) setState(() => sending = false);
    }
  }

  Future<void> _startVoice() async {
    final targetRoom = currentRoom;
    if (!current || targetRoom == null) return;
    await state.startChatVoice(
      room: targetRoom,
      companion: widget.companion,
      support: isSupportChat,
      receptionWorkStatus: _supportRound?.workStatus,
    );
  }

  Future<void> _acceptIncoming(VoiceCall call) async {
    if (!current) return;
    try {
      final updated = await state.acceptIncomingVoiceCall(
        call,
        companion: widget.companion,
      );
      if (mounted && current && updated != null) {
        setState(() => room = updated);
      }
    } on ApiError catch (failure) {
      if (mounted && current) showOriginMessage(context, failure.message);
    } catch (_) {
      if (mounted && current) showOriginMessage(context, '接听语音失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!current) {
      return DetailScaffold(
        title: title,
        scene: BackdropScene.find,
        body: const Center(
          child: Padding(
            padding: pagePadding,
            child: TwitchEmptyState(
              icon: Icons.switch_account_rounded,
              title: '账号已切换，请重新进入',
            ),
          ),
        ),
      );
    }
    final activeRoom = currentRoom;
    final accent = isSupportChat
        ? TwitchDiscoveryColors.supportMint
        : TwitchDiscoveryColors.companionViolet;
    final channelLabel = isSupportChat
        ? (state.isLive ? '接待记录' : '本地演示咨询')
        : (state.isLive ? '一对一私聊' : '本地演示私聊');

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        final rId = activeRoom?.id ?? '';
        if (didPop && rId.isNotEmpty && state.isChatVoiceRoom(rId)) {
          state.minimizeVoiceRoom();
        }
      },
      child: DetailScaffold(
        title: title,
        subtitle: channelLabel,
        scene: BackdropScene.find,
        actions: [
          if (activeRoom != null && error == null && !loading)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _HeaderVoiceButton(
                state: state,
                room: activeRoom,
                canStartVoice: canStartVoice,
                supportWaiting: _supportWaiting,
                accent: accent,
                onStart: _startVoice,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              onPressed: loading || sending ? null : _load,
              tooltip: '刷新消息',
              icon: const Icon(Icons.refresh, size: 20),
              style: IconButton.styleFrom(
                minimumSize: const Size(38, 38),
                backgroundColor: TwitchDiscoveryColors.pillBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(
                    color: TwitchDiscoveryColors.pillBorder,
                  ),
                ),
              ),
            ),
          ),
        ],
        body: Column(
          children: [
            if (loading || sending)
              const LinearProgressIndicator(minHeight: 2),
            if (isSupportChat && state.isLive && activeRoom != null)
              SupportReceptionStatus(
                key: ValueKey(refreshNumber),
                roomId: activeRoom.id,
                state: state,
                onStatusUpdated: (round) {
                  if (mounted &&
                      (_supportRound?.workStatus != round.workStatus ||
                          (_supportRound?.waiting == null) !=
                              (round.waiting == null))) {
                    setState(() => _supportRound = round);
                  }
                },
              ),
            if (activeRoom != null && error == null && !loading)
              ChatVoiceBar(
                state: state,
                room: activeRoom,
                canInitiateCall: canStartVoice,
                onStartVoice: _startVoice,
                onAcceptIncoming: _acceptIncoming,
                onRejectIncoming: state.rejectIncomingVoiceCall,
              ),
            Expanded(
              child: error != null
                  ? Center(
                      child: Padding(
                        padding: pagePadding,
                        child: TwitchEmptyState(
                          icon: Icons.wifi_off_rounded,
                          title: '会话读取失败',
                          subtitle: error!,
                          accent: OriginColors.danger,
                          actionLabel: '重试',
                          onAction: _load,
                        ),
                      ),
                    )
                  : messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: pagePadding,
                        child: loading
                            ? const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 12),
                                  Text(
                                    '正在加载',
                                    style: TextStyle(
                                      color: OriginColors.secondary,
                                    ),
                                  ),
                                ],
                              )
                            : TwitchEmptyState(
                                icon: isSupportChat
                                    ? Icons.headset_mic_rounded
                                    : Icons.chat_bubble_outline_rounded,
                                title: '暂无消息',
                                subtitle: isSupportChat
                                    ? '发送你想玩的游戏、时间与预算，客服将为你定制推荐。'
                                    : '打个招呼吧，可随时沟通游戏习惯或发起实时语音。',
                                accent: accent,
                              ),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[messages.length - 1 - index];
                        final service = message.serviceRecommendation;
                        if (isSupportChat && service != null) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: _RecommendedServiceCard(
                              name: service.name,
                              onTap: () => pushScreen(
                                context,
                                ServiceDetailScreen(
                                  initialSkuId: service.skuId,
                                  recommendationMessageId: message.id,
                                  service: mapCatalogService({
                                    'id': service.id,
                                    'displayName': service.name,
                                    'minimumPriceSkuId': service.skuId,
                                  }),
                                ),
                              ),
                            ),
                          );
                        }
                        return _ChatBubble(
                          message: message,
                          accent: accent,
                        );
                      },
                    ),
            ),
            if (error == null && !loading && canSend)
              TwitchBottomActionBar(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: draft,
                        enabled: !sending,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        onChanged: (_) => pendingSendId = null,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: isSupportChat ? '描述你的陪玩需求…' : '输入消息…',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: const BorderSide(
                              color: TwitchDiscoveryColors.pillBorder,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: const BorderSide(
                              color: TwitchDiscoveryColors.pillBorder,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(color: accent, width: 1.4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: FilledButton(
                        onPressed: sending ? null : _send,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          backgroundColor: OriginColors.signal,
                          foregroundColor: OriginColors.bgDeep,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        child: const Text('发送'),
                      ),
                    ),
                  ],
                ),
              )
            else if (!loading && error == null)
              TwitchBottomActionBar(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: OriginColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isSupportChat ? '当前接待仅可查看记录' : '当前会话仅可查看记录',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecommendedServiceCard extends StatelessWidget {
  const _RecommendedServiceCard({
    required this.name,
    required this.onTap,
  });

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TwitchCard(
      backgroundColor: TwitchDiscoveryColors.cardGlass,
      borderColor: OriginColors.signal.withValues(alpha: .55),
      glowColor: OriginColors.signal,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: OriginColors.signal.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: OriginColors.signal.withValues(alpha: .48),
              ),
            ),
            child: const Icon(
              Icons.sports_esports_rounded,
              color: OriginColors.signal,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TwitchLiveBadge(
                  label: '客服推荐服务',
                  background: Color(0xFF1F2B1A),
                  foreground: OriginColors.signal,
                  showDot: false,
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: OriginColors.signal,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '去查看',
              style: TextStyle(
                color: OriginColors.bgDeep,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.accent});

  final RoomChatMessage message;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final mine = message.mine;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.76;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (!mine && message.senderName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                message.senderName,
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: mine
                    ? TwitchDiscoveryColors.violet.withValues(alpha: .22)
                    : TwitchDiscoveryColors.cardBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(13),
                  topRight: const Radius.circular(13),
                  bottomLeft: Radius.circular(mine ? 13 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 13),
                ),
                border: Border.all(
                  color: mine
                      ? TwitchDiscoveryColors.violet.withValues(alpha: .62)
                      : TwitchDiscoveryColors.pillBorder,
                ),
              ),
              child: Text(
                message.displayContent,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderVoiceButton extends StatelessWidget {
  const _HeaderVoiceButton({
    required this.state,
    required this.room,
    required this.canStartVoice,
    required this.supportWaiting,
    required this.accent,
    required this.onStart,
  });

  final ClubState state;
  final OrderRoomSnapshot room;
  final bool canStartVoice;
  final bool supportWaiting;
  final Color accent;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final activeHere = state.isChatVoiceRoom(room.id);
    if (activeHere) {
      final ringing = state.chatCallForRoom(room.id)?.isRinging == true;
      final tone = ringing ? OriginColors.warning : OriginColors.danger;
      return Center(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('chat-voice-active-button'),
            onTap: () => state.endChatVoice(),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: tone.withValues(alpha: .6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.call_end_rounded, size: 15, color: tone),
                  const SizedBox(width: 4),
                  Text(
                    ringing ? '取消呼叫' : '结束语音',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: tone,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final incoming = state.incomingCallForRoom(room.id);
    if (incoming != null && incoming.isRinging) {
      return const SizedBox.shrink();
    }

    if (!canStartVoice) {
      if (!supportWaiting) return const SizedBox.shrink();
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: TwitchDiscoveryColors.pillBorder),
          ),
          child: const Text(
            '待接入',
            style: TextStyle(
              color: OriginColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('chat-voice-start-button'),
          onTap: onStart,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: accent.withValues(alpha: .55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.call_rounded, size: 15, color: accent),
                const SizedBox(width: 4),
                Text(
                  '语音聊天',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: accent,
                    fontWeight: FontWeight.w800,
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
