import 'dart:async';
import 'package:flutter/material.dart';
import 'player_guest_manager.dart';
import 'package:uuid/uuid.dart';
import '../core/api/api_error.dart';
import '../core/api/http_transport.dart' show UploadCancelToken;
import '../core/api/json_codec.dart';
import '../core/api/realtime_socket.dart';
import '../core/app_state.dart';
import 'identity_screen.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/chat/chat_attachment_models.dart';
import '../features/chat/chat_gift_policy.dart';
import '../features/chat/chat_presets.dart';
import '../features/chat/conversation_presentation.dart';
import '../features/chat/meme_sticker_repository.dart';
import '../features/discovery/catalog_mappers.dart';
import '../features/orders/room_models.dart';
import '../features/orders/room_repository.dart';
import '../features/orders/voice_call_state.dart';
import '../features/reception/reception_state.dart';
import '../widgets/chat/chat_composer_bar.dart';
import '../widgets/chat/chat_image_source_sheet.dart';
import '../widgets/chat/chat_message_content.dart';
import '../widgets/chat/gift_success_overlay.dart';
import '../widgets/chat/room_gift_sheet.dart';
import '../widgets/chat_voice_bar.dart';
import '../widgets/messages/room_history_search_sheet.dart';
import '../widgets/messages/room_members_sheet.dart';
import '../widgets/origin_ui.dart';
import '../widgets/support_reception_status.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'order_detail_screen.dart';
import 'service_detail_screen.dart';
import 'support_chat_screen.dart';

Future<void> openChatVoiceRoom(
  BuildContext context,
  ClubState state, {
  required String roomId,
  required bool support,
  Companion? companion,
  OrderRoomSnapshot? initialRoom,
}) async {
  if (roomId.isEmpty) return;
  if (support) {
    await pushScreen(
      context,
      SupportChatScreen(
        owner: state.currentUser,
        roomId: roomId,
        initialRoom: initialRoom,
      ),
    );
    return;
  }
  await pushScreen(
    context,
    RoomTextChatScreen(
      owner: state.currentUser,
      roomId: roomId,
      companion: companion,
      initialRoom: initialRoom,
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
    await showIdentityPrompt(context);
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
    this.initialRoom,
    this.isSupportChat,
    this.initialDraft = '',
  }) : assert(roomId != null || companion != null || initialRoom != null);
  final CurrentAccount? owner;
  final String? roomId;
  final Companion? companion;
  final OrderRoomSnapshot? initialRoom;
  final bool? isSupportChat;
  final String initialDraft;
  @override
  State<RoomTextChatScreen> createState() => _RoomTextChatState();
}

class _RoomTextChatState extends State<RoomTextChatScreen>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  bool _readScheduled = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _queueVisibleRead();
  }

  void _queueVisibleRead() {
    if (_readScheduled || !mounted) return;
    _readScheduled = true;
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readScheduled = false;
      if (mounted) _scheduleMarkRead(currentRoom);
    });
  }

  String _visibleSeq() {
    if (!_scroll.hasClients ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return '';
    }
    final view = _viewport.currentContext;
    final box = view?.findRenderObject();
    if (view == null || box is! RenderBox || !box.hasSize) return '';
    String latest = '';
    void visit(Element element) {
      final key = element.widget.key;
      if (key is _MessageSeqKey) {
        final row = element.findRenderObject();
        if (row is RenderBox &&
            row.attached &&
            row.hasSize &&
            isPositiveBigIntSeq(key.value)) {
          final y = row.localToGlobal(Offset.zero, ancestor: box).dy;
          if (y < box.size.height &&
              y + row.size.height > 0 &&
              (latest.isEmpty || compareBigIntSeq(key.value, latest) > 0)) {
            latest = key.value;
          }
        }
        return;
      }
      element.visitChildren(visit);
    }

    view.visitChildElements(visit);
    return latest;
  }

  final draft = TextEditingController();
  final startId = const Uuid().v4();
  String? roomId, pendingSendId, error;
  OrderRoomSnapshot? room;
  ReceptionRound? _supportRound;
  List<RoomChatMessage> messages = [];
  bool loading = true, sending = false;
  bool _loadingOlder = false;
  bool _hasMoreOlder = false;
  bool _loadedOlderOnce = false;
  String _oldestMessageSeq = '';
  String? _olderError;
  bool _openingLinkedOrder = false;
  bool _markingRead = false;
  String _confirmedReadSeq = '';
  String _queuedReadSeq = '';
  int refreshNumber = 0;
  late ClubState state;
  StreamSubscription<RealtimeEnvelope>? events;
  StreamSubscription<RealtimeSocketStatus>? connection;
  StreamSubscription<StickerFavoriteChange>? _stickerFavSub;
  String subscribed = '';
  final Map<String, UploadCancelToken> _uploadCancels = {};
  final Map<
    String,
    ({
      String chatRoomId,
      ChatPickedImage? image,
      ChatAttachmentUploadResult? uploaded,
      String? stickerContent,
      ChatAttachmentContent? stickerPreview,
    })
  >
  _pendingRetries = {};
  final Set<String> _favoritedStickerIds = {};
  String? _favoriteBusyMessageId;
  bool _checkingGiftRecipients = false;
  int _giftCheckSeq = 0;
  bool get current => mounted && identical(state.currentUser, widget.owner);
  OrderRoomSnapshot? get currentRoom =>
      (room != null ? state.chatVoiceRooms[room!.id] : null) ??
      room ??
      widget.initialRoom;
  bool get isHistoryOnly => currentRoom?.isHistoryOnly == true;
  bool get isSupportChat =>
      widget.isSupportChat ??
      (widget.companion == null && currentRoom?.isSupportRoom == true);
  bool get isGroupChat =>
      !isSupportChat &&
      widget.companion == null &&
      currentRoom?.isGroupConversation == true;
  bool get _showGiftEntry =>
      shouldShowChatGiftEntry(room: currentRoom, isSupportChat: isSupportChat);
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
      !isHistoryOnly &&
      currentRoom?.isClosed != true &&
      (!state.isLive ||
          currentRoom?.availableActions.contains('SEND_MESSAGE') == true);
  bool get canStartVoice =>
      !isGroupChat &&
      !isHistoryOnly &&
      error == null &&
      !loading &&
      currentRoom != null &&
      !currentRoom!.isClosed &&
      canSend &&
      !_supportWaiting &&
      !_supportEnded;
  String get title {
    if (widget.companion != null) return widget.companion!.name;
    final active = currentRoom;
    if (isSupportChat) {
      if (active != null) {
        final counterpart = conversationCounterpart(
          active,
          state.currentUser?.id ?? '',
        );
        if (counterpart != null) {
          return conversationParticipantName(
            counterpart.name,
            userType: counterpart.userType,
            role: counterpart.role,
          );
        }
      }
      return '客服咨询';
    }
    if (active != null) {
      return conversationDisplayTitle(active, state.currentUser?.id ?? '');
    }
    return '对话消息';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _queueVisibleRead();
    state = ClubScope.of(context);
    if (!current) {
      _unsubscribe();
      _cancelPendingUploads();
      _giftCheckSeq++;
    } else if (_stickerFavSub == null && state.memeStickers != null) {
      _stickerFavSub = state.memeStickers!.favoriteChanges.listen((change) {
        if (!mounted || !current) return;
        setState(() {
          if (change.favorited) {
            _favoritedStickerIds.add(change.stickerId);
          } else {
            _favoritedStickerIds.remove(change.stickerId);
          }
        });
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_queueVisibleRead);
    roomId = widget.roomId ?? widget.initialRoom?.id;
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
    _cancelPendingUploads();
    _stickerFavSub?.cancel();
    _giftCheckSeq++;
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    draft.dispose();
    super.dispose();
  }

  void _cancelPendingUploads() {
    for (final token in _uploadCancels.values) {
      token.cancel();
    }
    _uploadCancels.clear();
    _pendingRetries.clear();
  }

  String _latestServerMessageSeq(List<RoomChatMessage> list) {
    String latest = '';
    for (final item in list) {
      if (item.isSending || item.isFailed) continue;
      if (!isPositiveBigIntSeq(item.messageSeq)) continue;
      if (latest.isEmpty || compareBigIntSeq(item.messageSeq, latest) > 0) {
        latest = item.messageSeq;
      }
    }
    return latest;
  }

  void _scheduleMarkRead(OrderRoomSnapshot? targetRoom) {
    if (!current ||
        !state.isLive ||
        targetRoom == null ||
        targetRoom.isHistoryOnly ||
        targetRoom.chatRoomId.isEmpty) {
      return;
    }
    final latestSeq = _visibleSeq();
    if (!isPositiveBigIntSeq(latestSeq)) return;
    if (_confirmedReadSeq.isNotEmpty &&
        compareBigIntSeq(latestSeq, _confirmedReadSeq) <= 0) {
      return;
    }
    if (_queuedReadSeq.isEmpty ||
        compareBigIntSeq(latestSeq, _queuedReadSeq) > 0) {
      _queuedReadSeq = latestSeq;
    }
    if (_markingRead) return;
    unawaited(_flushMarkRead(targetRoom.id, targetRoom.chatRoomId));
  }

  Future<void> _flushMarkRead(String targetRoomId, String chatRoomId) async {
    if (_markingRead) return;
    _markingRead = true;
    try {
      while (current &&
          currentRoom?.chatRoomId == chatRoomId &&
          !isHistoryOnly &&
          _queuedReadSeq.isNotEmpty &&
          (_confirmedReadSeq.isEmpty ||
              compareBigIntSeq(_queuedReadSeq, _confirmedReadSeq) > 0)) {
        final seqToReport = _queuedReadSeq;
        final receipt = await state.rooms!.markMessagesRead(
          chatRoomId: chatRoomId,
          lastReadMessageSeq: seqToReport,
        );
        if (!current || currentRoom?.chatRoomId != chatRoomId) return;
        if (receipt == null) return;
        _confirmedReadSeq = isPositiveBigIntSeq(receipt.lastReadMessageSeq)
            ? receipt.lastReadMessageSeq
            : seqToReport;
        state.applyRoomReadReceipt(
          roomId: targetRoomId,
          chatRoomId: chatRoomId,
          unreadCount: receipt.unreadCount,
        );
      }
    } catch (_) {
      // 已读回执失败或旧节点未支持时不阻断聊天阅读。
    } finally {
      _markingRead = false;
    }
  }

  Future<void> _load() async {
    if (!current) return;
    setState(() {
      loading = true;
      error = null;
      room = null;
      _loadingOlder = false;
      _hasMoreOlder = false;
      _loadedOlderOnce = false;
      _oldestMessageSeq = '';
      _olderError = null;
      _confirmedReadSeq = '';
      _queuedReadSeq = '';
      refreshNumber++;
    });
    _unsubscribe();
    _cancelPendingUploads();
    _giftCheckSeq++;
    try {
      final target = widget.companion;
      if (!state.isLive) {
        final demoRoomId = target != null
            ? 'demo-chat-${target.id}'
            : (roomId ?? 'demo-support');
        roomId ??= demoRoomId;
        final existingDemo =
            widget.initialRoom ??
            state.demoConversations
                .where((item) => item.id == demoRoomId)
                .firstOrNull;
        final demoRoom =
            existingDemo ??
            OrderRoomSnapshot(
              id: demoRoomId,
              name: target?.name ?? '在线客服',
              chatRoomId: demoRoomId,
              roomType: 'ONE_ON_ONE',
              roomCategory: 'ONE_ON_ONE',
              roomCategoryLabel: '一对一',
              roomPurpose: isSupportChat
                  ? 'CUSTOMER_SERVICE'
                  : 'PLAYMATE_PRIVATE',
              availableActions: const ['SEND_MESSAGE'],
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
        final storedMessages = state.demoMessagesForRoom(demoRoomId);
        if (storedMessages.isNotEmpty) {
          messages = storedMessages.where(demoRoom.isMessageVisible).toList();
        } else if (target != null) {
          messages = (state.demoCompanionChats[target.id] ?? const [])
              .where(demoRoom.isMessageVisible)
              .toList();
        } else {
          messages = [];
        }
        state.markDemoConversationRead(demoRoomId);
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
      state.registerConversationRoomMapping(detail);
      final page = await repository.messagesPage(
        detail.chatRoomId,
        pageNo: 1,
        pageSize: RoomRepository.messagePageSize,
      );
      if (!current) return;
      state.cacheChatRoomSnapshot(detail);
      setState(() {
        room = detail;
        messages = page.messages
            .where(
              (m) =>
                  (m.roomId.isEmpty || m.roomId == detail.chatRoomId) &&
                  detail.isMessageVisible(m),
            )
            .toList();
        _hasMoreOlder = page.hasMore;
        _oldestMessageSeq = page.oldestSeq;
        _olderError = null;
      });
      if (!detail.isHistoryOnly) {
        _subscribe(detail.chatRoomId);
        _queueVisibleRead();
      }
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

  Future<void> _loadOlderMessages() async {
    final activeRoom = currentRoom;
    if (!current ||
        !state.isLive ||
        loading ||
        _loadingOlder ||
        !_hasMoreOlder ||
        _oldestMessageSeq.isEmpty ||
        activeRoom == null ||
        activeRoom.chatRoomId.isEmpty) {
      return;
    }
    final beforeSeq = _oldestMessageSeq;
    final targetChatRoomId = activeRoom.chatRoomId;
    setState(() {
      _loadingOlder = true;
      _olderError = null;
    });
    try {
      final page = await state.rooms!.messagesPage(
        targetChatRoomId,
        pageNo: 1,
        pageSize: RoomRepository.messagePageSize,
        beforeMessageSeq: beforeSeq,
      );
      if (!current || currentRoom?.chatRoomId != targetChatRoomId) return;
      final visibleOlder = page.messages
          .where(
            (m) =>
                (m.roomId.isEmpty || m.roomId == targetChatRoomId) &&
                activeRoom.isMessageVisible(m),
          )
          .toList();
      final advanced =
          page.oldestSeq.isNotEmpty &&
          compareBigIntSeq(page.oldestSeq, beforeSeq) < 0;
      final existingIds = {
        for (final m in messages)
          if (m.id.isNotEmpty) m.id,
      };
      final existingClientIds = {
        for (final m in messages)
          if (m.clientMessageId.isNotEmpty) m.clientMessageId,
      };
      final toPrepend = visibleOlder.where((m) {
        if (m.id.isNotEmpty && existingIds.contains(m.id)) return false;
        if (m.clientMessageId.isNotEmpty &&
            existingClientIds.contains(m.clientMessageId)) {
          return false;
        }
        return true;
      }).toList();
      setState(() {
        if (toPrepend.isNotEmpty) {
          messages = [...toPrepend, ...messages];
        }
        if (advanced) _oldestMessageSeq = page.oldestSeq;
        _loadedOlderOnce = true;
        _hasMoreOlder = page.hasMore && advanced;
        _loadingOlder = false;
      });
    } catch (failure) {
      if (!current || currentRoom?.chatRoomId != targetChatRoomId) return;
      setState(() {
        _olderError = failure is ApiError ? failure.message : '加载更早消息失败';
        _loadingOlder = false;
      });
    }
  }

  Future<void> _openLinkedOrder() async {
    final activeRoom = currentRoom;
    if (!current ||
        _openingLinkedOrder ||
        activeRoom == null ||
        activeRoom.isHistoryOnly ||
        activeRoom.orderId.isEmpty) {
      return;
    }
    setState(() => _openingLinkedOrder = true);
    try {
      final order =
          state.orderById(activeRoom.orderId) ??
          await state.refreshOrder(activeRoom.orderId);
      if (!mounted || !current) return;
      unawaited(pushScreen(context, OrderDetailScreen(order: order)));
    } catch (failure) {
      if (mounted && current) {
        showOriginMessage(
          context,
          failure is ApiError ? failure.message : '暂时无法打开关联订单',
        );
      }
    } finally {
      if (mounted) setState(() => _openingLinkedOrder = false);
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
      final seq = _latestServerMessageSeq(messages);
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
    final activeRoom = currentRoom;
    if ((message.id.isEmpty && message.clientMessageId.isEmpty) ||
        (message.roomId.isNotEmpty &&
            message.roomId != activeRoom?.chatRoomId)) {
      return;
    }
    if (activeRoom != null && !activeRoom.isMessageVisible(message)) {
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
        final existing = messages[index];
        final merged =
            (existing.isSending || existing.isFailed) &&
                !message.isSending &&
                !message.isFailed &&
                existing.localImageBytes != null
            ? message.copyWith(localImageBytes: existing.localImageBytes)
            : message;
        messages = [...messages]..[index] = merged;
      }
    });
    if (!message.isSending &&
        !message.isFailed &&
        isPositiveBigIntSeq(message.messageSeq)) {
      _queueVisibleRead();
    }
  }

  void _updateLocalMessage(
    String clientMessageId,
    RoomChatMessage Function(RoomChatMessage current) update,
  ) {
    final index = messages.indexWhere(
      (m) => m.clientMessageId == clientMessageId,
    );
    if (index < 0 || !mounted) return;
    setState(() {
      messages = [...messages]..[index] = update(messages[index]);
    });
  }

  Future<void> _sendSticker(MemeSticker sticker) async {
    final activeRoom = currentRoom;
    if (!current || loading || !canSend || activeRoom == null) {
      throw const ApiError('当前会话不可发送表情', kind: ApiErrorKind.business);
    }
    if (!RegExp(r'^\d+$').hasMatch(sticker.id)) {
      throw const ApiError('表情标识无效', kind: ApiErrorKind.business);
    }
    if (!state.isLive) {
      showOriginMessage(context, '当前聊天通道暂不支持公共表情');
      return;
    }
    final chatRoomId = activeRoom.chatRoomId;
    final id = const Uuid().v4();
    final content = buildStickerMessageContentJson(sticker.id);
    final preview = ChatAttachmentContent(
      stickerId: sticker.id,
      sha256: sticker.sha256,
      fileId: sticker.id,
      fileName: sticker.title,
      mimeType: sticker.mimeType,
      sizeBytes: sticker.sizeBytes,
      url: trustedMemeStickerMediaUrl(sticker) ?? '',
    );
    _merge(
      RoomChatMessage(
        id: id,
        clientMessageId: id,
        roomId: chatRoomId,
        senderName: state.playerDisplayName,
        mine: true,
        messageType: 4,
        content: content,
        localStatus: 'sending',
        localPreviewAttachment: preview,
      ),
    );
    _pendingRetries[id] = (
      chatRoomId: chatRoomId,
      image: null,
      uploaded: null,
      stickerContent: content,
      stickerPreview: preview,
    );
    try {
      final receipt = await state.rooms!.sendTypedMessage(
        chatRoomId: chatRoomId,
        messageType: 4,
        content: content,
        clientMessageId: id,
      );
      if (!current || currentRoom?.chatRoomId != chatRoomId) return;
      _pendingRetries.remove(id);
      _merge(receipt);
    } catch (failure) {
      if (!current || currentRoom?.chatRoomId != chatRoomId) return;
      final messageText = failure is ApiError ? failure.message : '表情发送失败，请重试';
      _updateLocalMessage(
        id,
        (item) =>
            item.copyWith(localStatus: 'failed', errorMessage: messageText),
      );
      if (mounted) showOriginMessage(context, messageText);
    }
  }

  Future<void> _pickAndSendImages() async {
    final activeRoom = currentRoom;
    if (!current || loading || !canSend || activeRoom == null) return;
    List<ChatPickedImage> picked;
    try {
      picked = await pickChatImages(context, state.chatImagePicker);
    } catch (_) {
      if (mounted && current) showOriginMessage(context, '读取图片失败，请重试');
      return;
    }
    if (!mounted || !current || picked.isEmpty) return;
    if (picked.length > chatMaxBatchImages) {
      showOriginMessage(context, '每次最多选择 $chatMaxBatchImages 张图片');
      return;
    }
    for (final image in picked) {
      final invalid = validateChatImage(
        bytes: image.bytes,
        fileName: image.fileName,
        mimeType: image.mimeType,
      );
      if (invalid != null) {
        showOriginMessage(context, invalid);
        return;
      }
    }
    for (final image in picked) {
      if (!mounted ||
          !current ||
          currentRoom?.chatRoomId != activeRoom.chatRoomId) {
        break;
      }
      if (_uploadCancels.length >= chatMaxBatchImages) {
        showOriginMessage(context, '同时最多上传 $chatMaxBatchImages 张图片，请稍候');
        break;
      }
      unawaited(
        _uploadAndSendImage(
          chatRoomId: activeRoom.chatRoomId,
          clientMessageId: const Uuid().v4(),
          image: image,
          existingUpload: null,
        ),
      );
    }
  }

  Future<void> _uploadAndSendImage({
    required String chatRoomId,
    required String clientMessageId,
    required ChatPickedImage? image,
    required ChatAttachmentUploadResult? existingUpload,
  }) async {
    if (!current || currentRoom?.chatRoomId != chatRoomId) return;
    if (!state.isLive) {
      if (image == null) return;
      final demoMsg = RoomChatMessage(
        id: clientMessageId,
        clientMessageId: clientMessageId,
        roomId: chatRoomId,
        senderName: '我',
        mine: true,
        messageType: 4,
        content: '',
        localImageBytes: image.bytes,
      );
      _merge(demoMsg);
      if (widget.companion != null) {
        state.demoCompanionChats[widget.companion!.id] = messages;
      }
      return;
    }

    final cancelToken = UploadCancelToken();
    _uploadCancels[clientMessageId] = cancelToken;
    _merge(
      RoomChatMessage(
        id: clientMessageId,
        clientMessageId: clientMessageId,
        roomId: chatRoomId,
        senderName: state.playerDisplayName,
        mine: true,
        messageType: 4,
        content: existingUpload != null
            ? buildAttachmentContentJson(existingUpload)
            : '',
        localStatus: 'sending',
        uploadProgress: existingUpload != null ? null : 0,
        localImageBytes: image?.bytes,
      ),
    );
    _pendingRetries[clientMessageId] = (
      chatRoomId: chatRoomId,
      image: image,
      uploaded: existingUpload,
      stickerContent: null,
      stickerPreview: null,
    );

    ChatAttachmentUploadResult? uploaded = existingUpload;
    try {
      if (uploaded == null) {
        if (image == null) {
          throw const ApiError('待上传图片已失效，请重新选择', kind: ApiErrorKind.business);
        }
        uploaded = await state.chatAttachments!.uploadImage(
          image,
          cancelToken: cancelToken,
          onProgress: (percent) {
            if (!current ||
                cancelToken.isCancelled ||
                currentRoom?.chatRoomId != chatRoomId) {
              return;
            }
            _updateLocalMessage(
              clientMessageId,
              (item) => item.copyWith(uploadProgress: percent),
            );
          },
        );
        if (!current ||
            cancelToken.isCancelled ||
            currentRoom?.chatRoomId != chatRoomId) {
          return;
        }
        _pendingRetries[clientMessageId] = (
          chatRoomId: chatRoomId,
          image: image,
          uploaded: uploaded,
          stickerContent: null,
          stickerPreview: null,
        );
        _updateLocalMessage(
          clientMessageId,
          (item) => item.copyWith(clearUploadProgress: true),
        );
      }
      _uploadCancels.remove(clientMessageId);
      final receipt = await state.rooms!.sendTypedMessage(
        chatRoomId: chatRoomId,
        messageType: 4,
        content: buildAttachmentContentJson(uploaded),
        clientMessageId: clientMessageId,
      );
      if (!current || currentRoom?.chatRoomId != chatRoomId) return;
      _pendingRetries.remove(clientMessageId);
      _merge(receipt);
    } on ApiError catch (failure) {
      _uploadCancels.remove(clientMessageId);
      if (failure.code == 'UPLOAD_CANCELLED' || cancelToken.isCancelled) {
        _pendingRetries.remove(clientMessageId);
        return;
      }
      if (!current || currentRoom?.chatRoomId != chatRoomId) return;
      _updateLocalMessage(
        clientMessageId,
        (item) => item.copyWith(
          localStatus: 'failed',
          clearUploadProgress: true,
          errorMessage: failure.message,
        ),
      );
      if (mounted) showOriginMessage(context, failure.message);
    } catch (_) {
      _uploadCancels.remove(clientMessageId);
      if (cancelToken.isCancelled ||
          !current ||
          currentRoom?.chatRoomId != chatRoomId) {
        return;
      }
      _updateLocalMessage(
        clientMessageId,
        (item) => item.copyWith(
          localStatus: 'failed',
          clearUploadProgress: true,
          errorMessage: '图片发送失败，请重试',
        ),
      );
      if (mounted) showOriginMessage(context, '图片发送失败，请重试');
    }
  }

  void _cancelUpload(RoomChatMessage message) {
    final token = _uploadCancels.remove(message.clientMessageId);
    token?.cancel();
    _pendingRetries.remove(message.clientMessageId);
    setState(() {
      messages = messages
          .where((item) => item.clientMessageId != message.clientMessageId)
          .toList();
    });
  }

  Future<void> _retryFailedMessage(RoomChatMessage message) async {
    final saved = _pendingRetries[message.clientMessageId];
    if (saved == null || !current) return;
    if (currentRoom?.chatRoomId != saved.chatRoomId) {
      showOriginMessage(context, '当前会话已变化，无法重试');
      return;
    }
    if (saved.image != null || saved.uploaded != null) {
      await _uploadAndSendImage(
        chatRoomId: saved.chatRoomId,
        clientMessageId: message.clientMessageId,
        image: saved.image,
        existingUpload: saved.uploaded,
      );
      return;
    }
    if (saved.stickerContent != null) {
      _updateLocalMessage(
        message.clientMessageId,
        (item) =>
            item.copyWith(localStatus: 'sending', clearErrorMessage: true),
      );
      try {
        final receipt = await state.rooms!.sendTypedMessage(
          chatRoomId: saved.chatRoomId,
          messageType: 4,
          content: saved.stickerContent!,
          clientMessageId: message.clientMessageId,
        );
        if (!current || currentRoom?.chatRoomId != saved.chatRoomId) return;
        _pendingRetries.remove(message.clientMessageId);
        _merge(receipt);
      } catch (failure) {
        if (!current || currentRoom?.chatRoomId != saved.chatRoomId) return;
        final text = failure is ApiError ? failure.message : '表情发送失败，请重试';
        _updateLocalMessage(
          message.clientMessageId,
          (item) => item.copyWith(localStatus: 'failed', errorMessage: text),
        );
        if (mounted) showOriginMessage(context, text);
      }
    }
  }

  Future<void> _favoriteBubbleSticker(
    RoomChatMessage message,
    String stickerId,
  ) async {
    final stickers = state.memeStickers;
    if (stickers == null || !current || _favoriteBusyMessageId != null) return;
    setState(() => _favoriteBusyMessageId = message.id);
    try {
      await stickers.setFavorite(stickerId, true);
      if (!current) return;
      setState(() => _favoritedStickerIds.add(stickerId));
      if (mounted) showOriginMessage(context, '已收藏表情包');
    } catch (failure) {
      if (mounted && current) {
        showOriginMessage(
          context,
          failure is ApiError ? failure.message : '收藏表情包失败，请稍后重试',
        );
      }
    } finally {
      if (mounted) setState(() => _favoriteBusyMessageId = null);
    }
  }

  Future<void> _openRoomGift() async {
    final activeRoom = currentRoom;
    final owner = state.currentUser;
    if (!current || !_showGiftEntry || !canSend || _checkingGiftRecipients) {
      return;
    }
    if (!state.isLive || owner == null || state.gifts == null) {
      showOriginMessage(context, '赠礼需连接俱乐部服务');
      return;
    }
    if (activeRoom == null || activeRoom.chatRoomId.isEmpty) {
      showOriginMessage(context, '沟通房暂未准备好，请稍后重试');
      return;
    }
    if (!state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    final chatRoomId = activeRoom.chatRoomId;
    final requestSeq = ++_giftCheckSeq;
    setState(() => _checkingGiftRecipients = true);
    try {
      final recipients = await state.gifts!.roomRecipients(chatRoomId);
      if (!mounted ||
          !current ||
          requestSeq != _giftCheckSeq ||
          currentRoom?.chatRoomId != chatRoomId ||
          !canSend) {
        return;
      }
      setState(() => _checkingGiftRecipients = false);
      if (recipients.isEmpty) {
        showOriginMessage(context, noRoomGiftRecipientsMessage);
        return;
      }
      final outcome = await showRoomGiftSheet(
        context,
        state: state,
        owner: owner,
        chatRoomId: chatRoomId,
        roomName: title,
        initialRecipients: recipients,
      );
      if (!mounted || !current || outcome == null) return;
      if (outcome.unavailable) {
        showOriginMessage(context, noRoomGiftRecipientsMessage);
        return;
      }
      if (outcome.message != null && currentRoom?.chatRoomId == chatRoomId) {
        _merge(outcome.message!);
      }
      if (outcome.receipt != null) {
        await showGiftSuccessOverlay(
          context,
          receipt: outcome.receipt!,
          apiBaseUrl: state.apiBaseUrl,
        );
      }
    } catch (failure) {
      if (!current || requestSeq != _giftCheckSeq) return;
      setState(() => _checkingGiftRecipients = false);
      if (mounted) {
        showOriginMessage(
          context,
          failure is ApiError ? failure.message : '暂时无法查询可收礼成员，请稍后重试',
        );
      }
    }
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
      if (!state.isLive) {
        final active = currentRoom;
        if (widget.companion != null) {
          state.demoCompanionChats[widget.companion!.id] = messages;
        }
        if (active != null && active.id.isNotEmpty) {
          state.appendDemoRoomMessage(
            active.id,
            receipt.copyWith(
              roomId: active.chatRoomId,
              sendTime: DateTime.now().toIso8601String(),
            ),
            fallbackRoom: active,
          );
        }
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
    final accent = isHistoryOnly
        ? OriginColors.muted
        : isSupportChat
        ? OriginColors.info
        : isGroupChat
        ? (activeRoom?.isAuditionRoom == true
              ? OriginColors.infoDeep
              : OriginColors.accent)
        : OriginColors.accent;
    final memberCount = activeRoom?.resolvedMemberCount ?? 0;
    final channelLabel = isHistoryOnly
        ? '历史聊天 · 仅可查看'
        : isSupportChat
        ? (state.isLive ? '接待记录' : '本地演示咨询')
        : isGroupChat
        ? '${conversationTypeLabel(activeRoom!)}${memberCount > 0 ? ' · $memberCount 人' : ''}'
        : (state.isLive ? '一对一私聊' : '本地演示私聊');
    final showOrderBar =
        isGroupChat &&
        !isHistoryOnly &&
        activeRoom != null &&
        activeRoom.orderId.isNotEmpty &&
        error == null &&
        !loading;
    final showHistoryTopRow =
        state.isLive &&
        (_hasMoreOlder ||
            _loadingOlder ||
            _olderError != null ||
            _loadedOlderOnce);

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
          if (activeRoom != null &&
              !isHistoryOnly &&
              activeRoom.availableActions.contains('INVITE_ORDER_GUEST'))
            IconButton(
              tooltip: '管理同行邀请',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () => openGuestManager(context, state, activeRoom.id),
            ),
          if (activeRoom != null &&
              error == null &&
              !loading &&
              !isGroupChat &&
              !isHistoryOnly)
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
          if (activeRoom != null &&
              error == null &&
              !loading &&
              isGroupChat &&
              !isHistoryOnly &&
              activeRoom.members.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                key: const Key('room-members-button'),
                onPressed: () => showRoomMembersSheet(
                  context,
                  roomTitle: title,
                  members: activeRoom.members,
                  currentUserId: state.currentUser?.id ?? '',
                ),
                tooltip: '群成员',
                icon: const Icon(Icons.group_outlined, size: 20),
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
          if (activeRoom != null && error == null && !loading)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                key: const Key('room-history-search-button'),
                onPressed: () => showRoomHistorySearchSheet(
                  context,
                  state: state,
                  room: activeRoom,
                  roomTitle: title,
                  demoFallbackMessages: messages,
                ),
                tooltip: '查找聊天记录',
                icon: const Icon(Icons.search_rounded, size: 20),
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
            if (loading || sending) const LinearProgressIndicator(minHeight: 2),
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
            if (showOrderBar)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.cardGlass,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: .42)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 16, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        activeRoom.orderNo.isNotEmpty
                            ? '关联订单 ${activeRoom.orderNo}'
                            : '当前会话关联订单',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('room-open-order-button'),
                      onPressed: _openingLinkedOrder ? null : _openLinkedOrder,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: accent,
                      ),
                      child: Text(_openingLinkedOrder ? '打开中…' : '查看订单'),
                    ),
                  ],
                ),
              ),
            if (activeRoom != null &&
                error == null &&
                !loading &&
                !isGroupChat &&
                !isHistoryOnly)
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
                                icon: isHistoryOnly
                                    ? Icons.history_rounded
                                    : isSupportChat
                                    ? Icons.headset_mic_rounded
                                    : isGroupChat
                                    ? Icons.groups_rounded
                                    : Icons.chat_bubble_outline_rounded,
                                title: isHistoryOnly ? '暂无可查看的历史消息' : '暂无消息',
                                subtitle: isHistoryOnly
                                    ? '当前历史会话暂无可展示的聊天记录。'
                                    : isSupportChat
                                    ? '发送你想玩的游戏、时间与预算，客服将为你定制推荐。'
                                    : isGroupChat
                                    ? '可在群内与成员文字沟通或查找历史消息。'
                                    : '打个招呼吧，可随时沟通游戏习惯或发起实时语音。',
                                accent: accent,
                              ),
                      ),
                    )
                  : ListView.builder(
                      key: _viewport,
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                      itemCount: messages.length + (showHistoryTopRow ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (showHistoryTopRow && index == messages.length) {
                          return _OlderMessagesHeader(
                            loading: _loadingOlder,
                            hasMore: _hasMoreOlder,
                            error: _olderError,
                            onLoadMore: _loadOlderMessages,
                          );
                        }
                        final message = messages[messages.length - 1 - index];
                        final service = message.serviceRecommendation;
                        if (isSupportChat && service != null) {
                          return Padding(
                            key: _MessageSeqKey(message.messageSeq),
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
                        return KeyedSubtree(
                          key: message.isFailed || message.isSending
                              ? ValueKey(message.clientMessageId)
                              : _MessageSeqKey(message.messageSeq),
                          child: _ChatBubble(
                            message: message,
                            accent: accent,
                            apiBaseUrl: state.apiBaseUrl,
                            favoritedStickerIds: _favoritedStickerIds,
                            favoriteBusyMessageId: _favoriteBusyMessageId,
                            onFavoriteSticker: state.isLive && canSend
                                ? _favoriteBubbleSticker
                                : null,
                            onCancelUpload: _cancelUpload,
                            onRetryMessage: _retryFailedMessage,
                          ),
                        );
                      },
                    ),
            ),
            if (error == null && !loading && canSend)
              ChatComposerBar(
                controller: draft,
                hintText: isSupportChat ? '描述你的陪玩需求…' : '输入消息…',
                onSend: _send,
                onTextChanged: (_) => pendingSendId = null,
                shortcuts: isSupportChat
                    ? supportChatShortcuts
                    : roomChatShortcuts,
                userId: state.currentUser?.id ?? '',
                stickerRepository: state.isLive ? state.memeStickers : null,
                onSelectSticker: state.isLive ? _sendSticker : null,
                onPickImages: _pickAndSendImages,
                onGift: _showGiftEntry ? _openRoomGift : null,
                giftChecking: _checkingGiftRecipients,
                giftDisabledReason: !_showGiftEntry
                    ? null
                    : (!state.isLive
                          ? '赠礼需连接俱乐部服务'
                          : (activeRoom == null ||
                                activeRoom.chatRoomId.isEmpty)
                          ? '沟通房暂未准备好，请稍后重试'
                          : null),
                sending: sending,
                accent: accent,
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
                      isHistoryOnly
                          ? '历史聊天，仅可查看'
                          : isSupportChat
                          ? '当前接待仅可查看记录'
                          : '当前会话仅可查看记录',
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
  const _RecommendedServiceCard({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TwitchCard(
      backgroundColor: OriginColors.surface,
      borderColor: OriginColors.limeSoftBorder,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: OriginColors.limeSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: OriginColors.limeSoftBorder),
            ),
            child: const Icon(
              Icons.sports_esports_rounded,
              color: OriginColors.accent,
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
                  background: OriginColors.limeSoft,
                  foreground: OriginColors.accentDeep,
                  showDot: false,
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.text,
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
              border: Border.all(color: OriginColors.limeBorder),
            ),
            child: const Text(
              '去查看',
              style: TextStyle(
                color: OriginColors.ink,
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

class _OlderMessagesHeader extends StatelessWidget {
  const _OlderMessagesHeader({
    required this.loading,
    required this.hasMore,
    required this.error,
    required this.onLoadMore,
  });

  final bool loading;
  final bool hasMore;
  final String? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Center(
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : error != null
            ? TextButton(
                key: const Key('room-load-older-retry'),
                onPressed: onLoadMore,
                child: Text('$error，点击重试'),
              )
            : hasMore
            ? TextButton.icon(
                key: const Key('room-load-older-button'),
                onPressed: onLoadMore,
                icon: const Icon(Icons.history_rounded, size: 16),
                label: const Text('加载更早消息'),
                style: TextButton.styleFrom(
                  foregroundColor: OriginColors.secondary,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            : const Text(
                '已显示全部历史消息',
                style: TextStyle(color: OriginColors.muted, fontSize: 11.5),
              ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.accent,
    required this.apiBaseUrl,
    this.favoritedStickerIds = const {},
    this.favoriteBusyMessageId,
    this.onFavoriteSticker,
    this.onCancelUpload,
    this.onRetryMessage,
  });

  final RoomChatMessage message;
  final Color accent;
  final String apiBaseUrl;
  final Set<String> favoritedStickerIds;
  final String? favoriteBusyMessageId;
  final Future<void> Function(RoomChatMessage message, String stickerId)?
  onFavoriteSticker;
  final ValueChanged<RoomChatMessage>? onCancelUpload;
  final ValueChanged<RoomChatMessage>? onRetryMessage;

  @override
  Widget build(BuildContext context) {
    if (message.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: TwitchDiscoveryColors.pillBg.withValues(alpha: .85),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: TwitchDiscoveryColors.pillBorder),
            ),
            child: Text(
              message.displayContent,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
        ),
      );
    }
    final mine = message.mine;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.78;
    final bareMedia = message.messageType == 4 || message.messageType == 9;
    final senderLabel = conversationParticipantName(
      message.senderName,
      userType: message.senderUserType,
    );
    final timeLabel = formatChatMessageTime(message.sendTime);
    final content = ChatMessageContent(
      message: message,
      apiBaseUrl: apiBaseUrl,
      accent: accent,
      favoritedStickerIds: favoritedStickerIds,
      favoriteBusyMessageId: favoriteBusyMessageId,
      onFavoriteSticker: onFavoriteSticker,
      onCancelUpload: onCancelUpload,
      onRetryMessage: onRetryMessage,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if ((!mine && message.senderName.isNotEmpty) || timeLabel.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                left: mine ? 0 : 4,
                right: mine ? 4 : 0,
                bottom: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!mine && message.senderName.isNotEmpty) ...[
                    Flexible(
                      child: Text(
                        senderLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (timeLabel.isNotEmpty) const SizedBox(width: 6),
                  ],
                  if (timeLabel.isNotEmpty)
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        color: OriginColors.muted,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            child: bareMedia
                ? content
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: mine
                          ? const Color(0xFFE5FA9E)
                          : OriginColors.surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(14),
                        topRight: const Radius.circular(14),
                        bottomLeft: Radius.circular(mine ? 14 : 4),
                        bottomRight: Radius.circular(mine ? 4 : 14),
                      ),
                      border: Border.all(
                        color: mine
                            ? OriginColors.limeSoftBorder
                            : OriginColors.border,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: OriginColors.cardShadow,
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: content,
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

class _MessageSeqKey extends ValueKey<String> {
  const _MessageSeqKey(super.value);
}
