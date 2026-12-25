import '../features/discovery/service_catalog_repository.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show ValueListenable, kIsWeb, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../features/discovery/player_library.dart';
import '../features/auth/auth_models.dart';
import '../features/account/account_models.dart';
import '../features/account/profile_text.dart';
import '../features/chat/chat_attachment_models.dart';
import '../features/chat/chat_attachment_repository.dart';
import '../features/chat/chat_image_picker.dart';
import '../features/chat/chat_presets.dart';
import '../features/chat/meme_sticker_repository.dart';
import '../features/notices/notice_repository.dart';
import '../features/orders/order_realtime.dart';
import '../features/orders/order_repository.dart';
import '../features/orders/booking_slot.dart';
import '../features/orders/audition_models.dart';
import '../features/orders/room_models.dart';
import '../features/orders/room_repository.dart';
import '../features/orders/voice_call_state.dart';
import '../features/voice/voice_engine.dart';
import 'api/json_codec.dart';
import 'api/http_transport.dart'
    show UploadCancelToken, receptionProtocolVersion;
import 'api/realtime_socket.dart';
import 'api/api_error.dart';
import '../features/reception/reception_repository.dart';
import '../features/wallet/apple_recharge.dart';
import '../features/wallet/recharge_repository.dart';
import '../features/wallet/wallet_repository.dart';
import '../features/wallet/companion_gifts.dart';
import 'app_container.dart';
import 'config/app_config.dart';
import '../features/discovery/home_swipe_hud_policy.dart';
import '../features/discovery/playmate_catalog_repository.dart';
import 'companion_workspace_data.dart';
import 'companion_workspace_models.dart';
import 'mock_data.dart';
import 'models.dart';
import 'voice_room_models.dart';

typedef NoticeSession = ({CurrentAccount account, int generation});

class ConversationRealtimePatch {
  const ConversationRealtimePatch({
    this.roomId = '',
    this.chatRoomId = '',
    this.unreadCount,
    this.lastMessagePreview,
    this.lastCommunicationTime,
    this.voiceRoomVersion,
    this.lastMessageSeq,
    this.closed = false,
    this.needsFullRefresh = false,
  });

  final String roomId;
  final String chatRoomId;
  final int? unreadCount;
  final String? lastMessagePreview;
  final String? lastCommunicationTime;
  final int? voiceRoomVersion;
  final String? lastMessageSeq;
  final bool closed;
  final bool needsFullRefresh;
}

enum VoiceRoomStartStage { none, needsPlayerRequest, awaitingPlaymates }

class ClubState extends ChangeNotifier {
  ClubState({
    CompanionApplicationStatus companionApplicationStatus =
        CompanionApplicationStatus.approved,
    AppContainer? container,
    HomeSwipeHudPolicy? homeSwipeHud,
  }) : _container = container,
       _demoHomeSwipeHud = homeSwipeHud ?? HomeSwipeHudPolicy(),
       isLive = container != null,
       companionApplicationStatus = container != null
           ? CompanionApplicationStatus.notApplied
           : companionApplicationStatus {
    if (isLive) {
      identityBound = false;
      realNameVerified = false;
      balance = 0;
    } else {
      _services = List.of(MockData.services);
      _companions = List.of(MockData.companions);
    }
    final voice = _container?.voice;
    if (voice is ObservableVoiceEngine) {
      _voiceEngineSub = voice.events.listen(_handleVoiceEngineEvent);
    }
    appleRecharge = container != null && usesAppleRecharge
        ? AppleRecharge(container.api, _appleRechargeSession, () async {
            try {
              await refreshWalletAfterRecharge();
            } on ApiError {
              // An App Store purchase stays credited if balance refresh fails.
            }
          })
        : null;
  }

  final AppContainer? _container;
  final HomeSwipeHudPolicy _demoHomeSwipeHud;
  late final ChatImagePicker _demoImagePicker = DeviceChatImagePicker();
  final bool isLive;

  HomeSwipeHudPolicy get homeSwipeHud =>
      _container?.homeSwipeHud ?? _demoHomeSwipeHud;
  OrderRealtimeCoordinator? _orderRealtime;
  NoticeSession? _unreadSession;
  Future<void>? _unreadRequest;
  int? _unreadTotal;
  bool _unreadInvalidated = false;
  NoticeSession? _chatUnreadSession;
  Future<void>? _chatUnreadRequest;
  int? _chatUnreadTotal;
  bool _chatUnreadInvalidated = false;
  final Map<String, int> _chatUnreadByRoomId = {};
  final Map<String, String> _chatToVoiceRoomId = {};
  final StreamController<ConversationRealtimePatch>
  _conversationUpdateController =
      StreamController<ConversationRealtimePatch>.broadcast();
  List<OrderRoomSnapshot> _demoConversations = List.of(
    MockData.demoConversations,
  );
  final Map<String, List<RoomChatMessage>> _demoRoomMessages =
      MockData.buildDemoConversationMessages();
  bool _disposed = false;

  Stream<ConversationRealtimePatch> get conversationUpdates =>
      _conversationUpdateController.stream;

  List<ClubService> _services = const [];
  List<Companion> _companions = const [];
  List<ClubOrder> _orders = const [];
  List<HomeBanner> banners = const [];
  CurrentAccount? currentUser;
  AccountProfile? _playerProfile;
  List<FavoriteGameOption>? _favoriteGameOptions;
  Uint8List? _demoAvatarBytes;
  WalletSummary? _playerWallet;
  Future<WalletSummary>? _walletRequest;
  bool catalogLoading = false;
  String? catalogError;
  bool ordersLoading = false;
  String? ordersError;
  bool sessionBusy = false;
  bool orderBusy = false;
  String playerCurrencyName = '钻石';
  String providerCurrencyName = '猫粮';

  ReceptionRepository? get reception => _container?.reception;
  PlaymateCatalogRepository? get playmates => _container?.playmates;
  RealtimeSocket? get chatSocket => _container?.realtime;
  RoomRepository? get rooms => _container?.rooms;
  CompanionGifts? get gifts => _container?.gifts;
  ChatAttachmentRepository? get chatAttachments => _container?.chatAttachments;
  MemeStickerRepository? get memeStickers => _container?.memeStickers;
  PlayerLibrary get playerLibrary => _container!.playerLibrary;
  ChatImagePicker get chatImagePicker =>
      _container?.chatImagePicker ?? _demoImagePicker;
  bool get rechargeEnabled => _container?.tenant.rechargeEnabled ?? true;
  Future<void> refreshWalletBalanceQuietly() => _refreshWalletQuietly();
  Future<void> sendCompanionGift(
    Companion receiver,
    CompanionGift gift,
    int quantity,
  ) async {
    final owner = currentUser;
    if (owner == null ||
        !realNameVerified ||
        isOwnCompanion(receiver) ||
        receiver.userId.isEmpty ||
        quantity < 1) {
      throw const ApiError('当前无法赠送礼物', kind: ApiErrorKind.business);
    }
    final after = await gifts!.send(
      sender: owner.id,
      receiver: receiver.userId,
      gift: gift,
      quantity: quantity,
    );
    if (currentUser == owner && after != null) {
      balance = after;
      notifyListeners();
    }
  }

  WalletRepository? get wallet => _container?.wallet;
  RechargeRepository? get recharges => _container?.recharges;
  late final AppleRecharge? appleRecharge;
  int? get sessionGeneration => _container?.session.generation;
  NoticeRepository? get notices => _container?.notices;
  NoticeSession? get noticeSession {
    final account = currentUser;
    final generation = sessionGeneration;
    if (_disposed || account == null || generation == null) return null;
    return (account: account, generation: generation);
  }

  AppleRechargeSession? _appleRechargeSession() {
    final session = noticeSession;
    if (session == null) return null;
    return (memberId: session.account.id, generation: session.generation);
  }

  bool get authenticated => isLive ? currentUser != null : identityBound;

  int? get playerAvailableBalance =>
      isLive && _playerWallet == null ? null : balance;

  bool get playerRegisterEnabled =>
      _container?.tenant.playerRegisterEnabled ?? true;

  String get tenantCode => _container?.config.tenantCode ?? 'CJZQ';
  String get apiBaseUrl =>
      _container?.config.apiBaseUrl ?? AppConfig.current.apiBaseUrl;

  List<ClubService> get services =>
      isLive ? _services : List.unmodifiable(_services);

  List<Companion> get companions =>
      isLive ? _companions : List.unmodifiable(_companions);

  List<ClubOrder> get orders =>
      isLive ? List.unmodifiable(_orders) : MockData.orders;

  static const _demoPlayer = AccountProfile(
    id: '2608',
    mobile: '139****2608',
    nickname: '星际旅人',
    avatarUrl: '',
    realname: true,
    playmate: true,
  );

  static const demoFavoriteGameOptions = <FavoriteGameOption>[
    FavoriteGameOption(code: 'PEACE_ELITE', name: '和平精英'),
    FavoriteGameOption(code: 'VALORANT', name: 'VALORANT'),
    FavoriteGameOption(code: 'NSH_MOBILE', name: '逆水寒手游'),
    FavoriteGameOption(code: 'HONOR_OF_KINGS', name: '王者荣耀'),
    FavoriteGameOption(code: 'LOL', name: '英雄联盟'),
    FavoriteGameOption(code: 'GOLDEN_SPATULA', name: '金铲铲之战'),
    FavoriteGameOption(code: 'NARAKA', name: '永劫无间'),
    FavoriteGameOption(code: 'APEX', name: 'Apex 英雄'),
  ];

  AccountProfile? get playerProfile =>
      _playerProfile ?? (isLive ? null : _demoPlayer);

  Uint8List? get demoAvatarBytes => isLive ? null : _demoAvatarBytes;

  String get playerAvatarUrl {
    final profile = playerProfile;
    if (profile != null) return profile.avatarUrl;
    return currentUser?.avatarUrl ?? '';
  }

  List<FavoriteGameOption>? get cachedFavoriteGameOptions =>
      isLive ? _favoriteGameOptions : demoFavoriteGameOptions;

  bool get profileSexLocked =>
      currentUser?.playmate == true ||
      currentUser?.playmateProfileId?.isNotEmpty == true ||
      companionApplicationStatus == CompanionApplicationStatus.approved;

  Future<AccountProfile> readPlayerProfile() async {
    if (!isLive) return playerProfile!;
    final owner = currentUser;
    final generation = sessionGeneration;
    _requireProfileOwner(owner, generation: generation);
    final profile = await _container!.account.me();
    _requireProfileOwner(owner, id: profile.id, generation: generation);
    _playerProfile = profile;
    notifyListeners();
    return profile;
  }

  Future<List<FavoriteGameOption>> readFavoriteGameOptions({
    bool force = false,
  }) async {
    if (!isLive) return demoFavoriteGameOptions;
    if (!force && _favoriteGameOptions != null) {
      return _favoriteGameOptions!;
    }
    final owner = currentUser;
    final generation = sessionGeneration;
    _requireProfileOwner(owner, generation: generation);
    final options = await _container!.account.listFavoriteGameOptions();
    _requireProfileOwner(owner, generation: generation);
    _favoriteGameOptions = List.unmodifiable(options);
    return _favoriteGameOptions!;
  }

  Future<String> uploadPlayerAvatar({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'image/png',
  }) async {
    final owner = currentUser;
    final generation = sessionGeneration;
    _requireProfileOwner(owner, generation: generation);
    if (!isLive) {
      _demoAvatarBytes = bytes;
      notifyListeners();
      return 'demo-avatar://${DateTime.now().millisecondsSinceEpoch}';
    }
    final previewUrl = await _container!.account.uploadAvatar(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
    _requireProfileOwner(owner, generation: generation);
    return previewUrl;
  }

  Future<AccountProfile> savePlayerProfilePatch(
    AccountProfile before,
    Map<String, dynamic> patch,
  ) async {
    final owner = currentUser;
    final generation = sessionGeneration;
    _requireProfileOwner(owner, id: before.id, generation: generation);
    if ((profileSexLocked || before.playmate) && patch.containsKey('sex')) {
      throw const ApiError('已认证陪玩的性别不能修改', kind: ApiErrorKind.business);
    }
    if ((playerProfile?.birthday.isNotEmpty == true ||
            before.birthday.isNotEmpty) &&
        patch.containsKey('birthday')) {
      throw const ApiError('生日已设置，修改请联系客服', kind: ApiErrorKind.business);
    }
    if (patch.isEmpty) return playerProfile ?? before;
    final saved = isLive
        ? await _container!.account.updateProfile(patch)
        : applyAccountProfilePatch(
            before,
            patch,
            options: demoFavoriteGameOptions,
          );
    _requireProfileOwner(owner, id: saved.id, generation: generation);
    _playerProfile = saved;
    notifyListeners();
    return saved;
  }

  Future<void> savePlayerProfile(
    AccountProfile before,
    AccountProfile edited,
  ) async {
    final changes = edited.changesFrom(
      before,
      sexLocked: profileSexLocked || before.playmate,
      birthdayLocked:
          playerProfile?.birthday.isNotEmpty == true ||
          before.birthday.isNotEmpty,
    );
    await savePlayerProfilePatch(before, changes);
  }

  void _requireProfileOwner(
    CurrentAccount? owner, {
    String? id,
    int? generation,
  }) {
    if (!authenticated ||
        (isLive &&
            (owner == null ||
                owner != currentUser ||
                (generation != null && generation != sessionGeneration) ||
                (id != null && id != owner.id)))) {
      throw const ApiError(
        '登录状态已变化，请重新打开我的页面',
        kind: ApiErrorKind.unauthorized,
      );
    }
  }

  String get playerDisplayName {
    final name = playerProfile?.nickname;
    if (name != null && name.isNotEmpty) return name;
    return currentUser?.displayName ?? '未登录';
  }

  String get playerIdLabel {
    if (!isLive) return 'ID 139****2608';
    final user = currentUser;
    if (user == null) return '';
    return user.mobile.isEmpty ? 'ID ${user.id}' : user.maskedMobile;
  }

  int balance = 3480;
  bool identityBound = true;
  bool realNameVerified = true;
  UserWorkspace workspace = UserWorkspace.player;
  CompanionApplicationStatus companionApplicationStatus;
  bool acceptingPublicOrders = true;
  int companionBalance = 640;
  int companionHourlyRate = 680;
  bool withdrawalAccountBound = false;
  String companionNickname = '阿杰';
  String companionPrimaryGame = '王者荣耀';
  String companionIntroduction = '主打段位护航，语音沟通清晰，不做结果承诺。';
  final Map<String, CompanionOrderStage> _orderStageOverrides = {};
  final List<CompanionWorkOrder> _playerInterviewInvites = [];
  int _interviewSequence = 1;
  VoiceRoomSession? activeVoiceRoom;
  OrderRoomSnapshot? activeOrderRoom;
  List<RoomChatMessage> roomMessages = const [];
  final Map<String, List<RoomChatMessage>> demoCompanionChats = {};
  bool voiceRoomMinimized = false;
  String voicePhase = 'idle';
  String voiceStatusLabel = '';
  Timer? _presenceHeartbeat;
  bool voiceMicrophoneMuted = false;
  bool voiceSpeakerEnabled = true;
  bool _voiceToggleBusy = false;
  int _voiceEpoch = 0;
  Future<bool>? _connectingVoiceFuture;
  String? _connectingVoiceRoomId;
  DateTime? voiceConnectedAt;
  Set<String> remoteRtcUserIds = const {};
  // Volume events should only wake widgets that display speech activity.
  final _speakers = ValueNotifier<Set<String>>(const {});
  ValueListenable<Set<String>> get speakers => _speakers;
  Set<String> get speakingRtcUserIds => _speakers.value;
  set speakingRtcUserIds(Set<String> ids) {
    if (!_disposed) _speakers.value = ids;
  }

  String? localRtcUserId;
  Companion? activeChatVoiceCompanion;
  final Map<String, VoiceCall> chatCallsByRoom = {};
  final List<VoiceCall> incomingVoiceCalls = [];
  final Map<String, OrderRoomSnapshot> chatVoiceRooms = {};
  final Map<String, String> chatVoiceNotices = {};
  final Map<String, bool> chatBusyByRoom = {};
  final TerminationGate _terminationGate = TerminationGate();
  final Set<String> _timedOutCallIds = {};
  StreamSubscription<VoiceEngineEvent>? _voiceEngineSub;
  Timer? _voiceCallPollTimer;
  Timer? _callExpiryTimer;
  bool _pendingCallsSyncing = false;
  bool _chatVoiceBusy = false;
  int _orderRoomEpoch = 0;
  String _joinedChatRoomId = '';
  ({String roomId, String requestId, BigInt? after})? _pendingChatJoin;
  ({String requestId, BigInt? after})? _pendingChatSync;
  Timer? _chatJoinTimer;
  Timer? _chatSyncTimer;
  Future<void>? _roomHistoryRequest;
  BigInt? _roomHistoryHint;
  bool _auditionMicBusy = false;
  ({OrderRoomSnapshot room, String userId, bool onMic, String requestNo})?
  _unconfirmedAuditionMic;
  final Map<String, Completer<RoomChatMessage>> _pendingChatSends = {};
  final Map<String, String> companionSchedule = Map.of(
    CompanionWorkspaceData.defaultSchedule,
  );
  final Set<String> _readMessageIds = {
    'msg-matching',
    'msg-refund',
    'msg-bound',
  };
  final Set<String> paidOrderIds = <String>{};
  final Set<String> acceptedOrderIds = <String>{};
  final Map<String, OrderReview> _orderReviews = <String, OrderReview>{};

  bool get canUseCompanionWorkspace =>
      companionApplicationStatus == CompanionApplicationStatus.approved;

  CompanionOrderStage orderStage(CompanionWorkOrder order) =>
      _orderStageOverrides[order.id] ?? order.stage;

  List<CompanionWorkOrder> get companionWorkOrders => [
    ..._playerInterviewInvites,
    ...CompanionWorkspaceData.orders,
  ];

  bool get hasMinimizedVoiceRoom =>
      activeVoiceRoom != null && voiceRoomMinimized;

  bool get hasMinimizedVoiceBubble =>
      hasMinimizedVoiceRoom && (activeVoiceRoom?.usesFloatingBubble ?? false);

  bool get hasMinimizedChatVoice =>
      hasMinimizedVoiceRoom && activeVoiceRoom?.kind == VoiceRoomKind.chat;

  ClubOrder? get activeVoiceRoomOrder {
    final session = activeVoiceRoom;
    if (!isLive ||
        session == null ||
        !session.live ||
        session.kind != VoiceRoomKind.order) {
      return null;
    }
    final order = orderById(session.orderId);
    final userId = currentUser?.id ?? '';
    if (order == null ||
        order.orderRoomId.isEmpty ||
        order.orderRoomId != session.roomId ||
        userId.isEmpty ||
        order.customerUserId != userId) {
      return null;
    }
    return order;
  }

  VoiceRoomStartStage get voiceRoomStartStage {
    final order = activeVoiceRoomOrder;
    if (order == null) return VoiceRoomStartStage.none;
    if (order.awaitingPlaymatesStartConfirmation) {
      return VoiceRoomStartStage.awaitingPlaymates;
    }
    if (order.needsPlayerStartRequest) {
      return VoiceRoomStartStage.needsPlayerRequest;
    }
    return VoiceRoomStartStage.none;
  }

  ClubOrder? get voiceRoomStartOrder =>
      voiceRoomStartStage == VoiceRoomStartStage.none
      ? null
      : activeVoiceRoomOrder;

  bool get _hasOpenActiveOrderRoom {
    final room = activeOrderRoom;
    return room != null && room.id == activeVoiceRoom?.roomId && !room.isClosed;
  }

  bool get canRequestVoiceRoomStart {
    final order = activeVoiceRoomOrder;
    final room = activeOrderRoom;
    if (order == null ||
        voiceRoomStartStage != VoiceRoomStartStage.needsPlayerRequest ||
        !_hasOpenActiveOrderRoom ||
        room == null) {
      return false;
    }
    return order.availableActions.contains('REQUEST_START_SERVICE') ||
        room.orderActions.contains('REQUEST_START_SERVICE');
  }

  bool get canCancelVoiceRoomStartRequest {
    final order = activeVoiceRoomOrder;
    final room = activeOrderRoom;
    if (order == null ||
        voiceRoomStartStage != VoiceRoomStartStage.awaitingPlaymates ||
        !_hasOpenActiveOrderRoom ||
        room == null) {
      return false;
    }
    return order.availableActions.contains('CANCEL_START_SERVICE_REQUEST') ||
        room.orderActions.contains('CANCEL_START_SERVICE_REQUEST');
  }

  /// 与 PC「开启语音」一致：上报 CONNECTED 后才算语音在线。
  /// 麦克风静音不改变语音连接、在线状态或远端收听。
  bool get isVoiceOnline {
    if (activeVoiceRoom == null) return false;
    if (isLive) return voicePhase == 'connected';
    return true;
  }

  VoiceCall? chatCallForRoom(String roomId) => chatCallsByRoom[roomId];

  VoiceCall? incomingCallForRoom(String roomId) {
    for (final call in incomingVoiceCalls) {
      if (call.roomId == roomId && call.isRinging) return call;
    }
    return null;
  }

  VoiceCall? get topIncomingVoiceCall =>
      incomingVoiceCalls.isNotEmpty ? incomingVoiceCalls.first : null;

  bool isChatVoiceRoom(String roomId) =>
      activeVoiceRoom?.kind == VoiceRoomKind.chat &&
      activeVoiceRoom?.roomId == roomId;

  bool isBusyInOtherVoiceRoom(String roomId) =>
      activeVoiceRoom != null &&
      activeVoiceRoom!.roomId != roomId &&
      (isVoiceOnline || voicePhase == 'connecting');

  bool isSpeakingRtcUser(String? rtcUserId) =>
      rtcUserId != null &&
      rtcUserId.isNotEmpty &&
      speakingRtcUserIds.contains(rtcUserId);

  int? get noticeUnreadCount {
    if (isLive) return noticeSession == _unreadSession ? _unreadTotal : null;
    return MockData.messages
        .where((message) => !_readMessageIds.contains(message.id))
        .length;
  }

  int? get chatUnreadCount {
    if (isLive) {
      return noticeSession == _chatUnreadSession ? _chatUnreadTotal : null;
    }
    return _demoConversations.fold<int>(
      0,
      (sum, room) => sum + room.unreadCount,
    );
  }

  Map<String, int> get chatUnreadByRoomId {
    if (isLive) {
      return noticeSession == _chatUnreadSession
          ? Map.unmodifiable(_chatUnreadByRoomId)
          : const {};
    }
    return {
      for (final room in _demoConversations)
        if (room.unreadCount > 0) room.id: room.unreadCount,
    };
  }

  int? get unreadCount {
    if (isLive) {
      final noticesTotal = noticeUnreadCount;
      final chatsTotal = chatUnreadCount;
      if (noticesTotal == null && chatsTotal == null) return null;
      return (noticesTotal ?? 0) + (chatsTotal ?? 0);
    }
    return (noticeUnreadCount ?? 0) + (chatUnreadCount ?? 0);
  }

  List<OrderRoomSnapshot> get demoConversations =>
      List.unmodifiable(_demoConversations);

  List<RoomChatMessage> demoMessagesForRoom(String roomId) {
    final stored = _demoRoomMessages[roomId];
    if (stored != null) return List.of(stored);
    if (roomId.startsWith('demo-chat-')) {
      final companionId = roomId.substring('demo-chat-'.length);
      return List.of(demoCompanionChats[companionId] ?? const []);
    }
    return const [];
  }

  void markDemoConversationRead(String roomId) {
    if (isLive) return;
    final index = _demoConversations.indexWhere((room) => room.id == roomId);
    if (index < 0 || _demoConversations[index].unreadCount == 0) return;
    _demoConversations = [..._demoConversations]
      ..[index] = _demoConversations[index].copyWith(unreadCount: 0);
    notifyListeners();
  }

  void appendDemoRoomMessage(
    String roomId,
    RoomChatMessage message, {
    OrderRoomSnapshot? fallbackRoom,
  }) {
    if (isLive) return;
    final list = List<RoomChatMessage>.of(
      _demoRoomMessages[roomId] ?? const [],
    );
    final existingIndex = list.indexWhere(
      (item) =>
          (message.id.isNotEmpty && item.id == message.id) ||
          (message.clientMessageId.isNotEmpty &&
              item.clientMessageId == message.clientMessageId),
    );
    if (existingIndex >= 0) {
      list[existingIndex] = message;
    } else {
      list.add(message);
    }
    _demoRoomMessages[roomId] = list;
    final nowIso = DateTime.now().toIso8601String();
    final roomIndex = _demoConversations.indexWhere(
      (room) => room.id == roomId,
    );
    if (roomIndex >= 0) {
      final updated = _demoConversations[roomIndex].copyWith(
        lastMessagePreview: message.displayContent,
        lastCommunicationTime: message.sendTime.isNotEmpty
            ? message.sendTime
            : nowIso,
      );
      _demoConversations = [
        updated,
        for (var i = 0; i < _demoConversations.length; i++)
          if (i != roomIndex) _demoConversations[i],
      ];
    } else if (fallbackRoom != null) {
      _demoConversations = [
        fallbackRoom.copyWith(
          lastMessagePreview: message.displayContent,
          lastCommunicationTime: message.sendTime.isNotEmpty
              ? message.sendTime
              : nowIso,
          unreadCount: 0,
        ),
        ..._demoConversations,
      ];
    }
    notifyListeners();
  }

  void registerConversationRoomMapping(OrderRoomSnapshot room) {
    if (room.chatRoomId.isNotEmpty && room.id.isNotEmpty) {
      _chatToVoiceRoomId[room.chatRoomId] = room.id;
    }
  }

  bool isMessageRead(String id) => _readMessageIds.contains(id);

  Future<void> refreshAllUnreadCounts({bool invalidated = false}) =>
      Future.wait([
        refreshUnreadMessages(invalidated: invalidated),
        refreshChatUnreadSummary(invalidated: invalidated),
      ]);

  Future<void> refreshChatUnreadSummary({bool invalidated = false}) async {
    final session = noticeSession;
    final repository = rooms;
    if (session == null || repository == null) return;
    if (session != _chatUnreadSession) {
      _clearChatUnreadSummary();
      _chatUnreadSession = session;
    }
    if (_chatUnreadRequest case final pending?) {
      if (invalidated) _chatUnreadInvalidated = true;
      return pending;
    }
    return _chatUnreadRequest = _loadChatUnreadSummary(repository, session);
  }

  Future<void> _loadChatUnreadSummary(
    RoomRepository repository,
    NoticeSession session,
  ) async {
    while (true) {
      _chatUnreadInvalidated = false;
      RoomUnreadSummary? summary;
      try {
        summary = await repository.unreadSummary();
      } catch (_) {
        // 后台未读摘要读取失败时保留上次确认值。
      }
      if (noticeSession != session || _chatUnreadSession != session) return;
      if (_chatUnreadInvalidated) continue;
      _chatUnreadRequest = null;
      if (summary != null) {
        final changed =
            _chatUnreadTotal != summary.unreadMessages ||
            _chatUnreadByRoomId.length != summary.unreadByRoomId.length ||
            summary.unreadByRoomId.entries.any(
              (entry) => _chatUnreadByRoomId[entry.key] != entry.value,
            );
        _chatUnreadByRoomId
          ..clear()
          ..addAll(summary.unreadByRoomId);
        _chatUnreadTotal = summary.unreadMessages;
        if (changed) notifyListeners();
      }
      return;
    }
  }

  void applyRoomReadReceipt({
    required String roomId,
    required String chatRoomId,
    required int unreadCount,
  }) {
    if (chatRoomId.isNotEmpty && roomId.isNotEmpty) {
      _chatToVoiceRoomId[chatRoomId] = roomId;
    }
    if (!isLive) {
      markDemoConversationRead(roomId);
      return;
    }
    final session = noticeSession;
    if (session == null || roomId.isEmpty) return;
    final clamped = unreadCount < 0 ? 0 : unreadCount;
    if (_chatUnreadSession == session) {
      final previous = _chatUnreadByRoomId[roomId] ?? 0;
      if (clamped == 0) {
        _chatUnreadByRoomId.remove(roomId);
      } else {
        _chatUnreadByRoomId[roomId] = clamped;
      }
      final currentTotal = _chatUnreadTotal;
      if (currentTotal != null) {
        final nextTotal = (currentTotal - previous + clamped).clamp(0, 1 << 30);
        _chatUnreadTotal = nextTotal;
      } else {
        _chatUnreadTotal = _chatUnreadByRoomId.values.fold<int>(
          0,
          (sum, count) => sum + count,
        );
      }
    }
    if (!_disposed && !_conversationUpdateController.isClosed) {
      _conversationUpdateController.add(
        ConversationRealtimePatch(
          roomId: roomId,
          chatRoomId: chatRoomId,
          unreadCount: clamped,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> refreshUnreadMessages({bool invalidated = false}) async {
    final session = noticeSession;
    final repository = notices;
    if (session == null || repository == null) return;
    if (session != _unreadSession) {
      _clearUnreadMessages();
      _unreadSession = session;
    }
    if (_unreadRequest case final pending?) {
      if (invalidated) _unreadInvalidated = true;
      return pending;
    }
    return _unreadRequest = _loadUnreadMessages(repository, session);
  }

  Future<void> markNoticesRead({String? noticeId}) async {
    final session = noticeSession;
    final repository = notices;
    if (session == null || repository == null) {
      throw const ApiError('请先登录', kind: ApiErrorKind.unauthorized);
    }
    if (noticeId == null) {
      await repository.markAllRead();
    } else {
      await repository.markRead(noticeId);
    }
    if (noticeSession == session) {
      unawaited(refreshUnreadMessages(invalidated: true));
    }
  }

  Future<void> _loadUnreadMessages(
    NoticeRepository repository,
    NoticeSession session,
  ) async {
    while (true) {
      _unreadInvalidated = false;
      int? total;
      try {
        total = await repository.unreadCount();
      } catch (_) {
        // Keep the last confirmed count if a background refresh fails.
      }
      if (noticeSession != session || _unreadSession != session) return;
      if (_unreadInvalidated) continue;
      _unreadRequest = null;
      if (total != null && total != _unreadTotal) {
        _unreadTotal = total;
        notifyListeners();
      }
      return;
    }
  }

  void _clearUnreadMessages() {
    _unreadSession = null;
    _unreadRequest = null;
    _unreadTotal = null;
    _unreadInvalidated = false;
    _clearChatUnreadSummary();
  }

  void _clearChatUnreadSummary() {
    _chatUnreadSession = null;
    _chatUnreadRequest = null;
    _chatUnreadTotal = null;
    _chatUnreadInvalidated = false;
    _chatUnreadByRoomId.clear();
    _chatToVoiceRoomId.clear();
  }

  bool isOrderAccepted(String id) => acceptedOrderIds.contains(id);

  OrderReview? orderReviewFor(String id) {
    final local = _orderReviews[id];
    if (local != null) return local;
    if (!isLive) return null;
    final order = orderById(id);
    if (order == null || !order.reviewSubmitted) return null;
    return OrderReview(
      rating: order.reviewScore ?? 5,
      comment: order.reviewContent,
    );
  }

  ClubOrder? orderById(String id) {
    if (!isLive) {
      try {
        return MockData.orderById(id);
      } catch (_) {
        return null;
      }
    }
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  void markMessageRead(String id) {
    if (_readMessageIds.add(id)) notifyListeners();
  }

  void markAllMessagesRead() {
    _readMessageIds.addAll(MockData.messages.map((message) => message.id));
    notifyListeners();
  }

  void recharge(int diamonds) {
    balance += diamonds;
    notifyListeners();
  }

  void submitCompanionApplication() {
    companionApplicationStatus = CompanionApplicationStatus.pending;
    notifyListeners();
  }

  void reviewCompanionApplication({required bool approved}) {
    companionApplicationStatus = approved
        ? CompanionApplicationStatus.approved
        : CompanionApplicationStatus.rejected;
    if (!approved) workspace = UserWorkspace.player;
    notifyListeners();
  }

  bool switchToCompanion() {
    if (!canUseCompanionWorkspace) return false;
    workspace = UserWorkspace.companion;
    notifyListeners();
    return true;
  }

  void switchToPlayer() {
    workspace = UserWorkspace.player;
    notifyListeners();
  }

  void setAcceptingPublicOrders(bool value) {
    acceptingPublicOrders = value;
    notifyListeners();
  }

  bool claimCompanionOrder(CompanionWorkOrder order) {
    if (!acceptingPublicOrders ||
        orderStage(order) != CompanionOrderStage.publicPool) {
      return false;
    }
    _orderStageOverrides[order.id] = CompanionOrderStage.waiting;
    notifyListeners();
    return true;
  }

  bool acceptInterview(CompanionWorkOrder order) {
    if (orderStage(order) != CompanionOrderStage.interview) return false;
    _orderStageOverrides[order.id] = CompanionOrderStage.interviewCompleted;
    final companion = _companionForInterview(order);
    final currentRoom = activeVoiceRoom;
    activeVoiceRoom = currentRoom?.inviteId == order.id
        ? currentRoom!.copyWith(companionJoined: true)
        : VoiceRoomSession(
            id: 'voice-${order.id}',
            kind: VoiceRoomKind.preSale,
            playerName: order.playerName,
            companionId: companion.id,
            companionName: companion.name,
            companionAvatarAsset: companion.avatarAsset,
            startedAt: DateTime.now(),
            companionJoined: true,
            inviteId: order.id,
            appointmentLabel: order.schedule,
          );
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
    notifyListeners();
    return true;
  }

  CompanionWorkOrder requestPreSaleVoice({
    required Companion companion,
    required CompanionInviteMode inviteMode,
    required String appointmentLabel,
  }) {
    CompanionWorkOrder? invite;
    for (final item in _playerInterviewInvites) {
      if (item.companionId == companion.id &&
          orderStage(item) == CompanionOrderStage.interview) {
        invite = item;
        break;
      }
    }
    invite ??= CompanionWorkOrder(
      id: 'player-interview-${_interviewSequence++}',
      number:
          'IV-XYDJ-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}-${(1000 + _interviewSequence).toString().padLeft(6, '0')}',
      playerName: '星际旅人',
      serviceName: '售前语音',
      durationLabel: '面试约 5 分钟',
      schedule: appointmentLabel,
      amount: 0,
      game: companion.games.first,
      note: '${inviteMode.label} · 想先语音沟通，合适后再下单',
      stage: CompanionOrderStage.interview,
      statusLabel: '面试',
      companionId: companion.id,
      companionName: companion.name,
      companionAvatarAsset: companion.avatarAsset,
      inviteMode: inviteMode,
    );
    if (!_playerInterviewInvites.contains(invite)) {
      _playerInterviewInvites.insert(0, invite);
    }
    activeVoiceRoom = VoiceRoomSession(
      id: 'voice-${invite.id}',
      kind: VoiceRoomKind.preSale,
      playerName: invite.playerName,
      companionId: companion.id,
      companionName: companion.name,
      companionAvatarAsset: companion.avatarAsset,
      startedAt: DateTime.now(),
      companionJoined: false,
      inviteId: invite.id,
      appointmentLabel: appointmentLabel,
    );
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
    notifyListeners();
    return invite;
  }

  void startPlayerOrderVoice(ClubOrder order) {
    final companion = _companionForOrder(order);
    _startOrderVoice(
      orderNumber: order.number,
      playerName: playerDisplayName,
      companion: companion,
      appointmentLabel: order.appointment,
    );
  }

  Future<void> enterPlayerOrderRoom(ClubOrder order) async {
    if (!isLive || _container == null) {
      if (activeVoiceRoom?.kind == VoiceRoomKind.order &&
          activeVoiceRoom?.orderNumber == order.number) {
        expandVoiceRoom();
        return;
      }
      startPlayerOrderVoice(order);
      return;
    }
    if (activeVoiceRoom?.roomId == order.resolvedRoomId &&
        (voicePhase == 'connected' || voicePhase == 'connecting')) {
      expandVoiceRoom();
      return;
    }
    if (activeVoiceRoom != null &&
        activeVoiceRoom?.roomId != order.resolvedRoomId) {
      throw const ApiError('请先退出当前语音房，再进入新的订单房', kind: ApiErrorKind.business);
    }
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    final latest = await refreshOrder(order.id);
    final roomId = latest.resolvedRoomId;
    if (epoch != _orderRoomEpoch || generation != sessionGeneration) return;
    if (order.isOpenAudition && !latest.isOpenAudition) return;
    if (roomId.isEmpty) {
      throw const ApiError('订单房尚未就绪，请稍后重试', kind: ApiErrorKind.business);
    }
    OrderRoomSnapshot room;
    try {
      room = await _container.rooms.join(roomId);
    } on ApiError {
      room = await _container.rooms.get(roomId);
    }
    if (epoch != _orderRoomEpoch || generation != sessionGeneration) return;
    if (room.id != roomId) {
      throw const ApiError('订单房尚未就绪，请稍后重试', kind: ApiErrorKind.business);
    }
    if (room.isClosed ||
        (latest.isOpenAudition && _terminationGate.isRoomTerminated(roomId))) {
      throw const ApiError('试音房已关闭', kind: ApiErrorKind.business);
    }
    _resetOrderRoomOperations();
    final companion = _companionForOrder(latest);
    activeOrderRoom = room;
    activeVoiceRoom = VoiceRoomSession(
      id: room.id,
      kind: VoiceRoomKind.order,
      playerName: playerDisplayName,
      companionId: companion.id,
      companionName: companion.name,
      companionAvatarAsset: companion.avatarAsset,
      companionAvatarUrl: latest.playmateAvatarUrl,
      startedAt: DateTime.now(),
      companionJoined: room.members.any(
        (item) => item.role == '陪玩' && (item.voiceOnline || item.inRoom),
      ),
      orderNumber: latest.number,
      appointmentLabel: latest.appointment,
      orderId: latest.id,
      roomId: room.id,
      chatRoomId: room.chatRoomId,
      live: true,
    );
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
    notifyListeners();
    await _loadRoomMessages();
    if (activeOrderRoom?.id != room.id ||
        generation != sessionGeneration ||
        _orderRoomEpoch != epoch + 1) {
      return;
    }
    _joinActiveChatSocket();
    if (room.joined) await _connectOrderVoice(room.id);
  }

  Future<void> retryOrderVoice() async {
    final session = activeVoiceRoom;
    if (session == null || session.roomId.isEmpty) return;
    await _connectRoomVoiceCore(
      session.roomId,
      isChat: session.kind == VoiceRoomKind.chat,
    );
  }

  Future<void> _connectOrderVoice(String roomId) =>
      _connectRoomVoiceCore(roomId, isChat: false);

  Future<bool> _connectRoomVoiceCore(String roomId, {required bool isChat}) {
    final container = _container;
    if (!isLive || container == null) return Future<bool>.value(false);
    if (_connectingVoiceFuture != null &&
        _connectingVoiceRoomId == roomId &&
        voicePhase == 'connecting') {
      return _connectingVoiceFuture!;
    }
    final epoch = ++_voiceEpoch;
    late final Future<bool> request;
    request =
        _runConnectRoomVoice(
          container: container,
          roomId: roomId,
          isChat: isChat,
          epoch: epoch,
        ).whenComplete(() {
          if (identical(_connectingVoiceFuture, request)) {
            _connectingVoiceFuture = null;
            _connectingVoiceRoomId = null;
          }
        });
    _connectingVoiceFuture = request;
    _connectingVoiceRoomId = roomId;
    return request;
  }

  Future<bool> _runConnectRoomVoice({
    required AppContainer container,
    required String roomId,
    required bool isChat,
    required int epoch,
  }) async {
    bool isStale() => epoch != _voiceEpoch || activeVoiceRoom?.roomId != roomId;

    voicePhase = 'connecting';
    voiceStatusLabel = '正在连接实时语音';
    notifyListeners();
    try {
      await _ensureMicrophoneReady();
      if (isStale()) return false;
      final credential = await container.rooms.trtcCredential(roomId);
      if (!credential.isValid) {
        throw const ApiError('语音凭证无效，请稍后重试', kind: ApiErrorKind.business);
      }
      if (isStale()) return false;
      localRtcUserId = credential.rtcUserId;
      debugPrint(
        '[trtc] enter sdkAppId=${credential.sdkAppId} '
        'rtcUserId=${credential.rtcUserId} room=${credential.strRoomId}',
      );
      await container.voice.enter(credential);
      if (isStale()) {
        if (activeVoiceRoom == null && container.voice.connected) {
          await container.voice.exit().catchError((_) {});
        }
        return false;
      }
      await container.rooms.reportPresence(roomId, 'CONNECTED');
      if (isStale()) {
        if (activeVoiceRoom == null && container.voice.connected) {
          await container.voice.exit().catchError((_) {});
        }
        return false;
      }
      voicePhase = 'connected';
      voiceStatusLabel = '语音已连接';
      voiceConnectedAt = DateTime.now();
      voiceMicrophoneMuted = false;
      voiceSpeakerEnabled = true;
      if (container.voice case final ObservableVoiceEngine observable) {
        remoteRtcUserIds = observable.remoteUserIds;
      }
      _startPresenceHeartbeat(roomId);
      notifyListeners();
      if (isStale()) return true;
      if (isChat) {
        await syncChatVoiceRoom(roomId);
      } else {
        await _syncActiveOrderRoom();
      }
      return true;
    } on ApiError catch (error) {
      if (isStale()) return false;
      voicePhase = 'failed';
      voiceStatusLabel = error.message;
      if (isChat) chatVoiceNotices[roomId] = error.message;
      notifyListeners();
      return false;
    } catch (error) {
      debugPrint('[trtc] connect failed: $error');
      if (isStale()) return false;
      try {
        await container.rooms.reportPresence(roomId, 'CONNECT_FAILED');
      } catch (_) {}
      if (isStale()) return false;
      voicePhase = 'failed';
      voiceStatusLabel = '语音连接失败，可继续文字沟通';
      if (isChat) chatVoiceNotices[roomId] = voiceStatusLabel;
      notifyListeners();
      return false;
    }
  }

  Future<void> _ensureMicrophoneReady() async {
    if (kIsWeb) {
      throw const ApiError(
        'Web 端暂不支持实时语音，请使用移动客户端；可继续文字沟通',
        kind: ApiErrorKind.configuration,
      );
    }
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) {
      throw const ApiError('请允许麦克风权限后才能开启语音', kind: ApiErrorKind.business);
    }
  }

  void _startPresenceHeartbeat(String roomId) {
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      final container = _container;
      if (container == null || !isVoiceOnline) return;
      container.rooms.reportPresence(roomId, 'CONNECTED').catchError((_) {});
    });
  }

  Future<void> _disconnectOrderVoice({bool leaveChatSocket = true}) async {
    final disconnectEpoch = ++_voiceEpoch;
    _connectingVoiceFuture = null;
    _connectingVoiceRoomId = null;
    if (leaveChatSocket) {
      _leaveActiveChatSocket();
    }
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = null;
    final roomId = activeVoiceRoom?.roomId ?? '';
    voicePhase = 'idle';
    voiceStatusLabel = '';
    voiceConnectedAt = null;
    remoteRtcUserIds = const {};
    speakingRtcUserIds = const {};
    localRtcUserId = null;
    final container = _container;
    if (container == null) return;
    try {
      await container.voice.exit();
    } catch (_) {}
    if (roomId.isNotEmpty &&
        (disconnectEpoch == _voiceEpoch || activeVoiceRoom?.roomId != roomId)) {
      try {
        await container.rooms.reportPresence(roomId, 'DISCONNECTED');
      } catch (_) {}
    }
  }

  void cacheChatRoomSnapshot(OrderRoomSnapshot room) {
    if (room.id.isEmpty) return;
    chatVoiceRooms[room.id] = room;
  }

  void clearChatVoiceNotice(String roomId) {
    var changed = false;
    if (chatVoiceNotices.remove(roomId) != null) changed = true;
    if (chatBusyByRoom.remove(roomId) != null) changed = true;
    final existing = chatCallsByRoom[roomId];
    if (existing != null && existing.isTerminal) {
      chatCallsByRoom.remove(roomId);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _openChatVoiceSession({
    required OrderRoomSnapshot room,
    Companion? companion,
    required bool support,
    required bool live,
  }) {
    final counterpart = pickCounterpartMember(
      room,
      currentUser?.id ?? '',
      preferSupport: support,
    );
    activeChatVoiceCompanion = companion;
    activeOrderRoom = room;
    activeVoiceRoom = VoiceRoomSession(
      id: 'voice-chat-${room.id}',
      kind: VoiceRoomKind.chat,
      playerName: playerDisplayName,
      companionId: companion?.id ?? counterpart?.userId ?? '',
      companionName:
          companion?.name ??
          counterpart?.name ??
          (support ? '在线客服' : room.name),
      companionAvatarAsset: companion?.avatarAsset ?? '',
      companionAvatarUrl: companion?.avatarUrl ?? counterpart?.avatarUrl ?? '',
      startedAt: DateTime.now(),
      companionJoined: hasOtherVoiceOnlineMember(room, currentUser?.id ?? ''),
      roomId: room.id,
      chatRoomId: room.chatRoomId,
      live: live,
      supportChat: support,
    );
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
  }

  Future<OrderRoomSnapshot> _loadOrJoinRoom(String roomId) async {
    final container = _container!;
    try {
      final joined = await container.rooms.join(roomId);
      if (joined.id.isNotEmpty) return joined;
    } on ApiError {
      // Fallback to get below.
    }
    return await container.rooms.get(roomId);
  }

  Future<void> startChatVoice({
    required OrderRoomSnapshot room,
    Companion? companion,
    bool support = false,
    int? receptionWorkStatus,
  }) async {
    if (_chatVoiceBusy || room.id.isEmpty) return;
    _chatVoiceBusy = true;
    try {
      chatVoiceRooms[room.id] = room;
      chatVoiceNotices.remove(room.id);
      chatBusyByRoom.remove(room.id);

      if (activeVoiceRoom != null && activeVoiceRoom!.roomId != room.id) {
        if (activeVoiceRoom!.kind == VoiceRoomKind.order &&
            (isVoiceOnline || voicePhase == 'connecting')) {
          chatVoiceNotices[room.id] = '请先退出当前订单语音，再开启聊天语音';
          notifyListeners();
          return;
        }
        if (activeVoiceRoom!.kind == VoiceRoomKind.chat) {
          await endChatVoice();
        } else {
          endVoiceRoom();
        }
      }

      if (!isLive || _container == null) {
        final demoMembers = room.members
            .map(
              (m) => m.userId == (currentUser?.id ?? 'demo-player')
                  ? m
                  : m.copyWith(voiceOnline: true, inRoom: true),
            )
            .toList();
        final updatedRoom = room.copyWith(members: demoMembers);
        chatVoiceRooms[room.id] = updatedRoom;
        _openChatVoiceSession(
          room: updatedRoom,
          companion: companion,
          support: support,
          live: false,
        );
        voicePhase = 'connected';
        voiceStatusLabel = '语音已连接';
        voiceConnectedAt = DateTime.now();
        notifyListeners();
        return;
      }

      final pendingIncoming = incomingCallForRoom(room.id);
      if (pendingIncoming != null) {
        await acceptIncomingVoiceCall(pendingIncoming, companion: companion);
        return;
      }

      if (kIsWeb) {
        chatVoiceNotices[room.id] = 'Web 端暂不支持实时语音，请使用移动客户端；可继续文字沟通';
        voicePhase = 'failed';
        voiceStatusLabel = chatVoiceNotices[room.id]!;
        notifyListeners();
        return;
      }

      try {
        await _ensureMicrophoneReady();
      } on ApiError catch (error) {
        chatVoiceNotices[room.id] = error.message;
        notifyListeners();
        return;
      }

      var latestRoom = room;
      if (!latestRoom.joined) {
        try {
          latestRoom = await _loadOrJoinRoom(room.id);
          chatVoiceRooms[room.id] = latestRoom;
        } on ApiError catch (error) {
          chatVoiceNotices[room.id] = error.message;
          notifyListeners();
          return;
        }
      }

      final me = currentUser?.id ?? '';
      final isSupport = support || latestRoom.isSupportRoom;
      final peerOnline = hasOtherVoiceOnlineMember(latestRoom, me);
      final existingCall = chatCallsByRoom[latestRoom.id];

      if (isSupport) {
        await _startSupportChatVoice(
          latestRoom,
          companion: companion,
          receptionWorkStatus: receptionWorkStatus,
          peerAlreadyOnline:
              peerOnline || existingCall?.status == VoiceCallStatus.accepted,
        );
      } else {
        await _startPeerChatVoice(
          latestRoom,
          companion: companion,
          peerAlreadyOnline: peerOnline,
        );
      }
    } finally {
      _chatVoiceBusy = false;
    }
  }

  Future<void> _startSupportChatVoice(
    OrderRoomSnapshot room, {
    Companion? companion,
    int? receptionWorkStatus,
    required bool peerAlreadyOnline,
  }) async {
    final container = _container!;
    VoiceCall? createdCall;
    if (!peerAlreadyOnline) {
      try {
        final agentId = receptionWorkStatus == 2
            ? null
            : room.supportProfileAgentId;
        createdCall = await container.rooms.callSupport(
          roomId: room.id,
          agentId: agentId,
        );
      } on ApiError catch (error) {
        if (isAlreadyVoiceOnlineError(error)) {
          await syncChatVoiceRoom(room.id);
        } else if (error.status == 404 || error.status == 405) {
          final csMember = pickCounterpartMember(
            room,
            currentUser?.id ?? '',
            preferSupport: true,
          );
          if (csMember != null &&
              (csMember.userType == 1 || csMember.role == '客服')) {
            createdCall = await container.rooms.callMember(
              roomId: room.id,
              targetUserId: csMember.userId,
              targetUserType: 1,
            );
          } else {
            chatVoiceNotices[room.id] = error.message;
            notifyListeners();
            return;
          }
        } else if (isBusyVoiceError(error)) {
          chatBusyByRoom[room.id] = true;
          chatVoiceNotices[room.id] = '对方正在通话中';
          notifyListeners();
          return;
        } else {
          chatVoiceNotices[room.id] = error.message;
          notifyListeners();
          return;
        }
      }
    }

    if (createdCall != null) {
      chatCallsByRoom[room.id] = createdCall;
      _terminationGate.clearRoomTermination(room.id);
      _scheduleCallExpiryTimer();
    }

    _openChatVoiceSession(
      room: chatVoiceRooms[room.id] ?? room,
      companion: companion,
      support: true,
      live: true,
    );
    final connected = await _connectRoomVoiceCore(room.id, isChat: true);
    if (!connected && createdCall != null && createdCall.isRinging) {
      try {
        final cancelled = await container.rooms.cancelCall(createdCall.id);
        _terminationGate.markCallTerminated(createdCall.id);
        chatCallsByRoom[room.id] = cancelled;
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _startPeerChatVoice(
    OrderRoomSnapshot room, {
    Companion? companion,
    required bool peerAlreadyOnline,
  }) async {
    final container = _container!;
    _openChatVoiceSession(
      room: room,
      companion: companion,
      support: false,
      live: true,
    );
    final connected = await _connectRoomVoiceCore(room.id, isChat: true);
    if (!connected) return;

    var latestRoom = chatVoiceRooms[room.id] ?? room;
    final me = currentUser?.id ?? '';
    if (peerAlreadyOnline || hasOtherVoiceOnlineMember(latestRoom, me)) {
      return;
    }

    final existingCall = chatCallsByRoom[latestRoom.id];
    if (existingCall != null && existingCall.isRinging) {
      return;
    }

    var targetMember = pickCounterpartMember(latestRoom, me);
    var targetId = targetMember?.userId ?? companion?.userId ?? '';
    var targetType = targetMember?.userType ?? 2;
    if (targetId.isEmpty) {
      await syncChatVoiceRoom(latestRoom.id);
      latestRoom = chatVoiceRooms[latestRoom.id] ?? latestRoom;
      targetMember = pickCounterpartMember(latestRoom, me);
      targetId = targetMember?.userId ?? companion?.userId ?? '';
      targetType = targetMember?.userType ?? 2;
    }
    if (targetId.isEmpty) {
      await endChatVoice(notice: '未找到可呼叫的通话对象');
      return;
    }

    try {
      final call = await container.rooms.callMember(
        roomId: latestRoom.id,
        targetUserId: targetId,
        targetUserType: targetType,
      );
      if (activeVoiceRoom?.roomId != latestRoom.id) {
        if (call.isRinging) {
          unawaited(
            container.rooms.cancelCall(call.id).catchError((_) => call),
          );
        }
        return;
      }
      chatCallsByRoom[latestRoom.id] = call;
      _terminationGate.clearRoomTermination(latestRoom.id);
      _scheduleCallExpiryTimer();
      notifyListeners();
    } on ApiError catch (error) {
      if (isAlreadyVoiceOnlineError(error)) {
        chatBusyByRoom.remove(latestRoom.id);
        await syncChatVoiceRoom(latestRoom.id);
        return;
      }
      if (isBusyVoiceError(error)) {
        await endChatVoice(notice: '对方正在通话中');
        chatBusyByRoom[latestRoom.id] = true;
        notifyListeners();
        return;
      }
      await endChatVoice(notice: error.message);
    }
  }

  Future<OrderRoomSnapshot?> acceptIncomingVoiceCall(
    VoiceCall call, {
    Companion? companion,
  }) async {
    if (call.roomId.isEmpty) return null;
    chatVoiceNotices.remove(call.roomId);
    chatBusyByRoom.remove(call.roomId);

    if (activeVoiceRoom != null && activeVoiceRoom!.roomId != call.roomId) {
      if (activeVoiceRoom!.kind == VoiceRoomKind.order &&
          (isVoiceOnline || voicePhase == 'connecting')) {
        chatVoiceNotices[call.roomId] = '请先退出当前订单语音，再接听新来电';
        notifyListeners();
        return null;
      }
      if (activeVoiceRoom!.kind == VoiceRoomKind.chat) {
        await endChatVoice();
      } else {
        endVoiceRoom();
      }
    }

    if (!isLive || _container == null) {
      incomingVoiceCalls.removeWhere((item) => item.id == call.id);
      _terminationGate.markCallTerminated(call.id);
      final room =
          chatVoiceRooms[call.roomId] ??
          OrderRoomSnapshot(
            id: call.roomId,
            name: call.roomTitle.isEmpty
                ? call.callerDisplayName
                : call.roomTitle,
            chatRoomId: call.chatRoomId,
            roomPurpose: call.supportCall
                ? 'CUSTOMER_SERVICE'
                : 'PLAYMATE_PRIVATE',
          );
      chatCallsByRoom[call.roomId] = VoiceCall(
        id: call.id,
        roomId: call.roomId,
        chatRoomId: call.chatRoomId,
        status: VoiceCallStatus.accepted,
        rawStatus: 'ACCEPTED',
        supportCall: call.supportCall,
        callerDisplayName: call.callerDisplayName,
      );
      await startChatVoice(
        room: room,
        companion: companion,
        support: call.supportCall,
      );
      return chatVoiceRooms[call.roomId] ?? room;
    }

    if (kIsWeb) {
      const msg = 'Web 端暂不支持实时语音，请使用移动客户端';
      chatVoiceNotices[call.roomId] = msg;
      notifyListeners();
      throw const ApiError(msg, kind: ApiErrorKind.configuration);
    }

    await _ensureMicrophoneReady();

    try {
      final accepted = await _container.rooms.acceptCall(call.id);
      incomingVoiceCalls.removeWhere((item) => item.id == call.id);
      _terminationGate.markCallTerminated(call.id);
      chatCallsByRoom[call.roomId] = accepted;
    } on ApiError catch (error) {
      incomingVoiceCalls.removeWhere((item) => item.id == call.id);
      _terminationGate.markCallTerminated(call.id);
      if (isCallNoLongerRingingError(error)) {
        try {
          final truth = await _container.rooms.getCall(call.id);
          chatCallsByRoom[call.roomId] = truth;
        } catch (_) {}
      }
      notifyListeners();
      rethrow;
    }

    final room = await _loadOrJoinRoom(call.roomId);
    chatVoiceRooms[call.roomId] = room;
    _openChatVoiceSession(
      room: room,
      companion: companion,
      support: call.supportCall || room.isSupportRoom,
      live: true,
    );
    notifyListeners();
    await _connectRoomVoiceCore(room.id, isChat: true);
    return chatVoiceRooms[room.id] ?? room;
  }

  Future<void> rejectIncomingVoiceCall(VoiceCall call) async {
    incomingVoiceCalls.removeWhere((item) => item.id == call.id);
    _terminationGate.markCallTerminated(call.id);
    notifyListeners();
    if (!isLive || _container == null || call.id.isEmpty) return;
    try {
      final rejected = await _container.rooms.rejectCall(call.id);
      chatCallsByRoom[call.roomId] = rejected;
      notifyListeners();
    } on ApiError {
      try {
        final truth = await _container.rooms.getCall(call.id);
        chatCallsByRoom[call.roomId] = truth;
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> cancelChatCall(String roomId) async {
    final call = chatCallsByRoom[roomId];
    if (call == null || !call.isRinging) {
      if (isChatVoiceRoom(roomId)) {
        await endChatVoice();
      }
      return;
    }
    if (!isLive || _container == null) {
      _terminationGate.markCallTerminated(call.id);
      chatCallsByRoom[roomId] = VoiceCall(
        id: call.id,
        roomId: roomId,
        status: VoiceCallStatus.cancelled,
        rawStatus: 'CANCELLED',
        supportCall: call.supportCall,
      );
      await endChatVoice(notice: '已取消语音呼叫', keepCall: true);
      return;
    }
    try {
      final cancelled = await _container.rooms.cancelCall(call.id);
      _terminationGate.markCallTerminated(call.id);
      chatCallsByRoom[roomId] = cancelled;
      await endChatVoice(notice: '已取消语音呼叫', keepCall: true);
    } on ApiError catch (error) {
      if (isCallNoLongerRingingError(error)) {
        try {
          final truth = await _container.rooms.getCall(call.id);
          _terminationGate.markCallTerminated(call.id);
          chatCallsByRoom[roomId] = truth;
          if (truth.status == VoiceCallStatus.accepted) {
            await syncChatVoiceRoom(roomId);
            notifyListeners();
            return;
          }
          await endChatVoice(
            notice: truth.statusMessage(outgoing: true),
            keepCall: true,
          );
          return;
        } catch (_) {}
      }
      await endChatVoice(notice: error.message);
    }
  }

  Future<void> endChatVoice({String? notice, bool keepCall = false}) async {
    final session = activeVoiceRoom;
    final roomId = session?.roomId ?? '';
    final existingCall = roomId.isEmpty ? null : chatCallsByRoom[roomId];
    if (existingCall != null &&
        existingCall.isRinging &&
        existingCall.isOutgoingFrom(currentUser?.id ?? '') &&
        !keepCall &&
        isLive &&
        _container != null) {
      _terminationGate.markCallTerminated(existingCall.id);
      unawaited(
        _container.rooms
            .cancelCall(existingCall.id)
            .then((cancelled) {
              chatCallsByRoom[roomId] = cancelled;
              notifyListeners();
            })
            .catchError((_) {}),
      );
    }

    if (roomId.isNotEmpty) {
      if (!keepCall) {
        chatCallsByRoom.remove(roomId);
      }
      if (notice != null && notice.isNotEmpty) {
        chatVoiceNotices[roomId] = notice;
      }
      chatBusyByRoom.remove(roomId);
    }

    await _disconnectOrderVoice(leaveChatSocket: false);
    if (activeVoiceRoom?.roomId == roomId) {
      activeVoiceRoom = null;
      if (activeOrderRoom?.id == roomId) {
        activeOrderRoom = null;
      }
      voiceRoomMinimized = false;
      voiceMicrophoneMuted = false;
      voiceSpeakerEnabled = true;
      activeChatVoiceCompanion = null;
    }
    _scheduleCallExpiryTimer();
    notifyListeners();
  }

  Future<void> syncChatVoiceRoom(String roomId) async {
    if (!isLive || _container == null || roomId.isEmpty) return;
    try {
      final room = await _container.rooms.get(roomId);
      if (room.isClosed) {
        _terminationGate.markRoomTerminated(roomId);
        chatVoiceRooms[roomId] = room;
        incomingVoiceCalls.removeWhere((item) => item.roomId == roomId);
        if (chatCallsByRoom[roomId]?.isRinging == true) {
          chatCallsByRoom.remove(roomId);
        }
        if (isChatVoiceRoom(roomId)) {
          await endChatVoice(notice: '房间已结束，语音已关闭');
          return;
        }
        notifyListeners();
        return;
      }
      chatVoiceRooms[roomId] = room;
      final me = currentUser?.id ?? '';
      final peerOnline = hasOtherVoiceOnlineMember(room, me);
      if (isChatVoiceRoom(roomId) && activeVoiceRoom != null) {
        activeOrderRoom = room;
        activeVoiceRoom = activeVoiceRoom!.copyWith(
          companionJoined: peerOnline,
          chatRoomId: room.chatRoomId.isNotEmpty
              ? room.chatRoomId
              : activeVoiceRoom!.chatRoomId,
        );
      }
      final currentCall = chatCallsByRoom[roomId];
      if (currentCall != null && currentCall.isRinging && peerOnline) {
        chatCallsByRoom[roomId] = VoiceCall(
          id: currentCall.id,
          roomId: currentCall.roomId,
          chatRoomId: currentCall.chatRoomId,
          status: VoiceCallStatus.accepted,
          rawStatus: 'ACCEPTED',
          supportCall: currentCall.supportCall,
          callerDisplayName: currentCall.callerDisplayName,
        );
        _terminationGate.markCallTerminated(currentCall.id);
      }
      notifyListeners();
    } catch (_) {
      // 房间同步失败保留本地状态，等待下次推送或轮询。
    }
  }

  Future<void> reconcilePendingVoiceCalls() async {
    if (!isLive ||
        _container == null ||
        !authenticated ||
        _pendingCallsSyncing) {
      return;
    }
    _pendingCallsSyncing = true;
    try {
      final list = await _container.rooms.pendingCalls();
      _ingestPendingVoiceCalls(list);
    } catch (_) {
      // 待接来电轮询静默失败，不影响当前页面或模拟测试。
    } finally {
      _pendingCallsSyncing = false;
    }
  }

  void _ingestPendingVoiceCalls(List<VoiceCall> calls) {
    final me = currentUser?.id ?? '';
    final now = DateTime.now();
    final nextIncoming = <VoiceCall>[];
    final activeIncomingIds = <String>{};

    for (final call in calls) {
      if (_terminationGate.isSuppressed(call, now)) continue;
      if (call.isRinging &&
          call.expiresTime != null &&
          call.remainingSecondsAt(now) <= 0) {
        unawaited(_handleExpiredCall(call));
        continue;
      }
      if (call.isRinging && call.isIncomingFor(me)) {
        if (activeIncomingIds.add(call.id)) {
          nextIncoming.add(call);
          if (chatCallsByRoom[call.roomId]?.id == call.id ||
              chatCallsByRoom[call.roomId] == null ||
              chatCallsByRoom[call.roomId]!.isTerminal) {
            chatCallsByRoom[call.roomId] = call;
          }
        }
      } else if (call.isRinging && call.isOutgoingFrom(me)) {
        chatCallsByRoom[call.roomId] = call;
      }
    }

    // 清理已经不在待接列表中的来电，避免孤立弹窗。
    final staleIncomingRooms = incomingVoiceCalls
        .where((prev) => !activeIncomingIds.contains(prev.id))
        .map((prev) => prev.roomId)
        .toSet();
    for (final roomId in staleIncomingRooms) {
      final roomCall = chatCallsByRoom[roomId];
      if (roomCall != null &&
          roomCall.isRinging &&
          roomCall.isIncomingFor(me) &&
          !activeIncomingIds.contains(roomCall.id)) {
        chatCallsByRoom.remove(roomId);
      }
    }

    incomingVoiceCalls
      ..clear()
      ..addAll(nextIncoming);
    _scheduleCallExpiryTimer();
    notifyListeners();
  }

  bool get _hasAnyRingingCall =>
      incomingVoiceCalls.any((c) => c.isRinging) ||
      chatCallsByRoom.values.any((c) => c.isRinging);

  void _scheduleCallExpiryTimer() {
    if (!_hasAnyRingingCall) {
      _callExpiryTimer?.cancel();
      _callExpiryTimer = null;
      return;
    }
    _callExpiryTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final calls = <VoiceCall>[
        ...incomingVoiceCalls,
        ...chatCallsByRoom.values.where((c) => c.isRinging),
      ];
      if (calls.isEmpty) {
        _callExpiryTimer?.cancel();
        _callExpiryTimer = null;
        return;
      }
      for (final call in calls) {
        if (call.expiresTime != null && call.remainingSecondsAt(now) <= 0) {
          unawaited(_handleExpiredCall(call));
        }
      }
      notifyListeners();
    });
  }

  Future<void> _handleExpiredCall(VoiceCall call) async {
    if (call.id.isEmpty || !_timedOutCallIds.add(call.id)) return;
    _terminationGate.markCallTerminated(call.id);
    incomingVoiceCalls.removeWhere((item) => item.id == call.id);
    final me = currentUser?.id ?? '';
    final isOutgoing = call.isOutgoingFrom(me);
    if (!isLive || _container == null) {
      if (chatCallsByRoom[call.roomId]?.id == call.id) {
        chatCallsByRoom[call.roomId] = VoiceCall(
          id: call.id,
          roomId: call.roomId,
          status: VoiceCallStatus.timeout,
          rawStatus: 'TIMEOUT',
          supportCall: call.supportCall,
        );
      }
      if (isChatVoiceRoom(call.roomId) && isOutgoing) {
        await endChatVoice(notice: '呼叫超时，对方暂未接听', keepCall: true);
      } else {
        _scheduleCallExpiryTimer();
        notifyListeners();
      }
      return;
    }

    try {
      final resolved = isOutgoing
          ? await _container.rooms.timeoutCall(call.id)
          : await _container.rooms.getCall(call.id);
      chatCallsByRoom[call.roomId] = resolved;
      if (resolved.status == VoiceCallStatus.accepted) {
        await syncChatVoiceRoom(call.roomId);
      } else if (isChatVoiceRoom(call.roomId) && isOutgoing) {
        final room = chatVoiceRooms[call.roomId];
        final peerOnline = room != null && hasOtherVoiceOnlineMember(room, me);
        if (!peerOnline) {
          await endChatVoice(
            notice: resolved.statusMessage(outgoing: true),
            keepCall: true,
          );
          return;
        }
      }
    } catch (_) {
      if (chatCallsByRoom[call.roomId]?.id == call.id) {
        chatCallsByRoom[call.roomId] = VoiceCall(
          id: call.id,
          roomId: call.roomId,
          status: VoiceCallStatus.timeout,
          rawStatus: 'TIMEOUT',
          supportCall: call.supportCall,
        );
      }
      if (isChatVoiceRoom(call.roomId) && isOutgoing) {
        await endChatVoice(notice: '呼叫超时，对方暂未接听', keepCall: true);
        return;
      }
    }
    _scheduleCallExpiryTimer();
    notifyListeners();
  }

  void _handleVoiceEngineEvent(VoiceEngineEvent event) {
    final session = activeVoiceRoom;
    if (session == null) return;
    switch (event.kind) {
      case VoiceEngineEventKind.speakingChanged:
        speakingRtcUserIds = event.speakingUserIds;
        return;
      case VoiceEngineEventKind.remoteUserEntered:
        if (event.rtcUserId.isNotEmpty) {
          remoteRtcUserIds = {...remoteRtcUserIds, event.rtcUserId};
          notifyListeners();
          if (session.kind == VoiceRoomKind.chat && session.live) {
            unawaited(syncChatVoiceRoom(session.roomId));
          }
        }
        return;
      case VoiceEngineEventKind.remoteUserLeft:
        if (event.rtcUserId.isNotEmpty) {
          remoteRtcUserIds = Set<String>.from(remoteRtcUserIds)
            ..remove(event.rtcUserId);
          notifyListeners();
        }
        if (session.kind == VoiceRoomKind.chat && isVoiceOnline) {
          unawaited(_handleChatRemoteUserLeft(session.roomId, event.rtcUserId));
        }
        return;
      case VoiceEngineEventKind.disconnected:
        if (session.kind == VoiceRoomKind.chat && voicePhase == 'connected') {
          unawaited(endChatVoice(notice: '语音连接已断开'));
        }
        return;
    }
  }

  Future<void> _handleChatRemoteUserLeft(
    String roomId,
    String departedRtcUserId,
  ) async {
    if (!isChatVoiceRoom(roomId) || !isVoiceOnline) return;
    if (departedRtcUserId == localRtcUserId) return;
    final currentCall = chatCallsByRoom[roomId];
    if (currentCall != null && currentCall.isRinging) return;
    if (isLive && _container != null) {
      await syncChatVoiceRoom(roomId);
      if (!isChatVoiceRoom(roomId) || !isVoiceOnline) return;
      final room = chatVoiceRooms[roomId];
      final me = currentUser?.id ?? '';
      if (room != null &&
          !hasOtherVoiceOnlineMember(room, me) &&
          remoteRtcUserIds.isEmpty) {
        await endChatVoice(notice: '对方已结束语音');
      }
    }
  }

  String get _activeChatRoomId {
    if (activeOrderRoom?.canReadMessages == false) return '';
    final fromSession = activeVoiceRoom?.chatRoomId ?? '';
    if (fromSession.isNotEmpty) return fromSession;
    return activeOrderRoom?.chatRoomId ?? '';
  }

  final Map<String, UploadCancelToken> _activeRoomUploadCancels = {};
  final Map<
    String,
    ({
      String chatRoomId,
      String? roomId,
      int messageType,
      ChatPickedImage? image,
      ChatAttachmentUploadResult? uploaded,
      String? content,
      ChatAttachmentContent? preview,
    })
  >
  _activeRoomPendingRetries = {};

  Future<void> sendActiveRoomMessage(String content, {String? roomId}) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    await _sendActiveRoomPayload(
      messageType: 1,
      content: trimmed,
      roomId: roomId,
    );
  }

  Future<void> sendActiveRoomSticker(
    MemeSticker sticker, {
    String? roomId,
  }) async {
    if (!RegExp(r'^\d+$').hasMatch(sticker.id)) {
      throw const ApiError('表情标识无效', kind: ApiErrorKind.business);
    }
    final chatRoomId = _activeChatRoomId;
    if (!isLive || _container == null) {
      throw const ApiError('当前聊天通道暂不支持公共表情', kind: ApiErrorKind.business);
    }
    if (chatRoomId.isEmpty ||
        activeOrderRoom?.joined == false ||
        (roomId != null && activeOrderRoom?.id != roomId)) {
      throw const ApiError('文字房间尚未就绪，请稍后重试', kind: ApiErrorKind.business);
    }
    final clientMessageId = const Uuid().v4();
    final payloadContent = buildStickerMessageContentJson(sticker.id);
    final preview = ChatAttachmentContent(
      stickerId: sticker.id,
      sha256: sticker.sha256,
      fileId: sticker.id,
      fileName: sticker.title,
      mimeType: sticker.mimeType,
      sizeBytes: sticker.sizeBytes,
      url: trustedMemeStickerMediaUrl(sticker) ?? '',
    );
    _upsertOptimisticActiveMessage(
      RoomChatMessage(
        id: clientMessageId,
        clientMessageId: clientMessageId,
        roomId: chatRoomId,
        senderName: playerDisplayName,
        mine: true,
        messageType: 4,
        content: payloadContent,
        localStatus: 'sending',
        localPreviewAttachment: preview,
      ),
    );
    _activeRoomPendingRetries[clientMessageId] = (
      chatRoomId: chatRoomId,
      roomId: roomId,
      messageType: 4,
      image: null,
      uploaded: null,
      content: payloadContent,
      preview: preview,
    );
    try {
      await _sendActiveRoomPayload(
        messageType: 4,
        content: payloadContent,
        roomId: roomId,
        clientMessageId: clientMessageId,
      );
      _activeRoomPendingRetries.remove(clientMessageId);
    } catch (error) {
      final msg = error is ApiError ? error.message : '表情发送失败，请重试';
      _updateOptimisticActiveMessage(
        clientMessageId,
        (current) => current.copyWith(localStatus: 'failed', errorMessage: msg),
      );
      rethrow;
    }
  }

  Future<void> sendActiveRoomImage(
    ChatPickedImage image, {
    String? roomId,
  }) async {
    final invalid = validateChatImage(
      bytes: image.bytes,
      fileName: image.fileName,
      mimeType: image.mimeType,
    );
    if (invalid != null) {
      throw ApiError(invalid, kind: ApiErrorKind.business);
    }
    if (_activeRoomUploadCancels.length >= chatMaxBatchImages) {
      throw const ApiError('同时最多上传 3 张图片，请稍候', kind: ApiErrorKind.business);
    }
    final chatRoomId = _activeChatRoomId;
    if (!isLive || _container == null) {
      throw const ApiError('当前聊天通道暂不支持发送图片', kind: ApiErrorKind.business);
    }
    if (chatRoomId.isEmpty ||
        activeOrderRoom?.joined == false ||
        (roomId != null && activeOrderRoom?.id != roomId)) {
      throw const ApiError('文字房间尚未就绪，请稍后重试', kind: ApiErrorKind.business);
    }
    final clientMessageId = const Uuid().v4();
    await _runActiveRoomImageUpload(
      clientMessageId: clientMessageId,
      chatRoomId: chatRoomId,
      roomId: roomId,
      image: image,
      existingUpload: null,
    );
  }

  void cancelActiveRoomUpload(String clientMessageId) {
    final token = _activeRoomUploadCancels.remove(clientMessageId);
    token?.cancel();
    _activeRoomPendingRetries.remove(clientMessageId);
    final next = roomMessages
        .where((item) => item.clientMessageId != clientMessageId)
        .toList();
    if (next.length != roomMessages.length) {
      roomMessages = next;
      notifyListeners();
    }
  }

  Future<void> retryActiveRoomMessage(String clientMessageId) async {
    final saved = _activeRoomPendingRetries[clientMessageId];
    if (saved == null) return;
    if (saved.chatRoomId != _activeChatRoomId) {
      throw const ApiError('当前会话已变化，无法重试', kind: ApiErrorKind.business);
    }
    if (saved.image != null || saved.uploaded != null) {
      await _runActiveRoomImageUpload(
        clientMessageId: clientMessageId,
        chatRoomId: saved.chatRoomId,
        roomId: saved.roomId,
        image: saved.image,
        existingUpload: saved.uploaded,
      );
      return;
    }
    final content = saved.content;
    if (content == null || content.isEmpty) return;
    _updateOptimisticActiveMessage(
      clientMessageId,
      (current) =>
          current.copyWith(localStatus: 'sending', clearErrorMessage: true),
    );
    try {
      await _sendActiveRoomPayload(
        messageType: saved.messageType,
        content: content,
        roomId: saved.roomId,
        clientMessageId: clientMessageId,
      );
      _activeRoomPendingRetries.remove(clientMessageId);
    } catch (error) {
      final msg = error is ApiError ? error.message : '发送失败，请重试';
      _updateOptimisticActiveMessage(
        clientMessageId,
        (current) => current.copyWith(localStatus: 'failed', errorMessage: msg),
      );
      rethrow;
    }
  }

  Future<void> _runActiveRoomImageUpload({
    required String clientMessageId,
    required String chatRoomId,
    required String? roomId,
    required ChatPickedImage? image,
    required ChatAttachmentUploadResult? existingUpload,
  }) async {
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    bool current() =>
        epoch == _orderRoomEpoch &&
        generation == sessionGeneration &&
        chatRoomId == _activeChatRoomId;

    final cancelToken = UploadCancelToken();
    _activeRoomUploadCancels[clientMessageId] = cancelToken;
    _upsertOptimisticActiveMessage(
      RoomChatMessage(
        id: clientMessageId,
        clientMessageId: clientMessageId,
        roomId: chatRoomId,
        senderName: playerDisplayName,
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
    _activeRoomPendingRetries[clientMessageId] = (
      chatRoomId: chatRoomId,
      roomId: roomId,
      messageType: 4,
      image: image,
      uploaded: existingUpload,
      content: null,
      preview: null,
    );
    ChatAttachmentUploadResult? uploaded = existingUpload;
    try {
      if (uploaded == null) {
        if (image == null) {
          throw const ApiError('待上传图片已失效，请重新选择', kind: ApiErrorKind.business);
        }
        uploaded = await _container!.chatAttachments.uploadImage(
          image,
          cancelToken: cancelToken,
          onProgress: (percent) {
            if (!current() || cancelToken.isCancelled) return;
            _updateOptimisticActiveMessage(
              clientMessageId,
              (item) => item.copyWith(uploadProgress: percent),
            );
          },
        );
        if (!current() || cancelToken.isCancelled) return;
        _activeRoomPendingRetries[clientMessageId] = (
          chatRoomId: chatRoomId,
          roomId: roomId,
          messageType: 4,
          image: image,
          uploaded: uploaded,
          content: null,
          preview: null,
        );
        _updateOptimisticActiveMessage(
          clientMessageId,
          (item) => item.copyWith(clearUploadProgress: true),
        );
      }
      _activeRoomUploadCancels.remove(clientMessageId);
      final payloadJson = buildAttachmentContentJson(uploaded);
      await _sendActiveRoomPayload(
        messageType: 4,
        content: payloadJson,
        roomId: roomId,
        clientMessageId: clientMessageId,
      );
      _activeRoomPendingRetries.remove(clientMessageId);
    } on ApiError catch (error) {
      _activeRoomUploadCancels.remove(clientMessageId);
      if (error.code == 'UPLOAD_CANCELLED' || cancelToken.isCancelled) {
        _activeRoomPendingRetries.remove(clientMessageId);
        return;
      }
      if (!current()) return;
      _updateOptimisticActiveMessage(
        clientMessageId,
        (item) => item.copyWith(
          localStatus: 'failed',
          clearUploadProgress: true,
          errorMessage: error.message,
        ),
      );
      rethrow;
    } catch (_) {
      _activeRoomUploadCancels.remove(clientMessageId);
      if (cancelToken.isCancelled || !current()) return;
      _updateOptimisticActiveMessage(
        clientMessageId,
        (item) => item.copyWith(
          localStatus: 'failed',
          clearUploadProgress: true,
          errorMessage: '图片发送失败，请重试',
        ),
      );
      throw const ApiError('图片发送失败，请重试', kind: ApiErrorKind.network);
    }
  }

  void _upsertOptimisticActiveMessage(RoomChatMessage message) {
    final next = [...roomMessages];
    final index = next.indexWhere(
      (item) =>
          item.clientMessageId.isNotEmpty &&
          item.clientMessageId == message.clientMessageId,
    );
    if (index >= 0) {
      next[index] = message;
    } else {
      next.add(message);
    }
    roomMessages = next;
    notifyListeners();
  }

  void _updateOptimisticActiveMessage(
    String clientMessageId,
    RoomChatMessage Function(RoomChatMessage current) update,
  ) {
    final index = roomMessages.indexWhere(
      (item) => item.clientMessageId == clientMessageId,
    );
    if (index < 0) return;
    final next = [...roomMessages];
    next[index] = update(next[index]);
    roomMessages = next;
    notifyListeners();
  }

  Future<void> _sendActiveRoomPayload({
    required int messageType,
    required String content,
    String? roomId,
    String? clientMessageId,
  }) async {
    final chatRoomId = _activeChatRoomId;
    if (!isLive || _container == null) {
      throw const ApiError('当前不能发送房间消息', kind: ApiErrorKind.business);
    }
    if (chatRoomId.isEmpty ||
        activeOrderRoom?.joined == false ||
        (roomId != null && activeOrderRoom?.id != roomId)) {
      throw const ApiError('文字房间尚未就绪，请稍后重试', kind: ApiErrorKind.business);
    }
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    bool current() =>
        epoch == _orderRoomEpoch &&
        generation == sessionGeneration &&
        chatRoomId == _activeChatRoomId;
    _joinActiveChatSocket();
    RoomChatMessage message;
    final socket = _container.realtime;
    final id = clientMessageId ?? const Uuid().v4();
    Future<RoomChatMessage> sendViaHttp() => messageType == 1
        ? _container.rooms.sendMessage(
            chatRoomId: chatRoomId,
            content: content,
            clientMessageId: id,
          )
        : _container.rooms.sendTypedMessage(
            chatRoomId: chatRoomId,
            messageType: messageType,
            content: content,
            clientMessageId: id,
          );
    if (socket.status == RealtimeSocketStatus.open) {
      try {
        message = await _sendChatViaSocket(
          chatRoomId,
          content,
          id,
          messageType: messageType,
        );
      } catch (_) {
        if (!current()) {
          throw const ApiError('房间已切换，请返回原会话查看消息', kind: ApiErrorKind.business);
        }
        message = await sendViaHttp();
      }
    } else {
      message = await sendViaHttp();
    }
    if (current()) _mergeRoomMessages([message]);
  }

  Future<RoomChatMessage> _sendChatViaSocket(
    String chatRoomId,
    String content,
    String clientMessageId, {
    int messageType = 1,
  }) async {
    final requestId = 'chat-${const Uuid().v4()}';
    final completer = Completer<RoomChatMessage>();
    _pendingChatSends[requestId] = completer;
    _container!.realtime.send(
      event: 'chat.message.send',
      requestId: requestId,
      data: {
        'roomId': chatRoomId,
        'clientMessageId': clientMessageId,
        'receptionRequestVersion': receptionProtocolVersion,
        'messageType': messageType,
        'content': content,
        'preserveReadPosition': true,
      },
    );
    try {
      return await completer.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () =>
            throw const ApiError('消息发送超时', kind: ApiErrorKind.network),
      );
    } finally {
      _pendingChatSends.remove(requestId);
    }
  }

  void _joinActiveChatSocket({bool retry = false}) {
    final chatRoomId = _activeChatRoomId;
    final socket = _container?.realtime;
    if (chatRoomId.isEmpty || socket?.status != RealtimeSocketStatus.open) {
      return;
    }
    if (!retry &&
        (_joinedChatRoomId == chatRoomId ||
            _pendingChatJoin?.roomId == chatRoomId)) {
      return;
    }
    final requestId = const Uuid().v4();
    final after = retry ? _pendingChatJoin?.after : _latestRoomMessageSeq;
    _pendingChatJoin = (roomId: chatRoomId, requestId: requestId, after: after);
    socket!.send(
      event: 'chat.room.join',
      requestId: requestId,
      data: {'roomId': chatRoomId},
    );
    _chatJoinTimer?.cancel();
    if (!retry) {
      _chatJoinTimer = Timer(const Duration(seconds: 6), () {
        if (_pendingChatJoin?.requestId == requestId &&
            _activeChatRoomId == chatRoomId) {
          _joinActiveChatSocket(retry: true);
        }
      });
    }
  }

  BigInt? get _latestRoomMessageSeq {
    BigInt? latest;
    for (final message in roomMessages) {
      final seq = BigInt.tryParse(message.messageSeq);
      if (seq != null && (latest == null || seq > latest)) latest = seq;
    }
    return latest;
  }

  void _syncActiveChatSocket(String chatRoomId, BigInt? after) {
    final socket = _container?.realtime;
    if (_activeChatRoomId != chatRoomId ||
        _joinedChatRoomId != chatRoomId ||
        socket?.status != RealtimeSocketStatus.open) {
      return;
    }
    final requestId = const Uuid().v4();
    _pendingChatSync = (requestId: requestId, after: after);
    socket!.send(
      event: 'chat.sync',
      requestId: requestId,
      data: {
        'roomId': chatRoomId,
        if (after != null) 'lastMessageSeq': after.toString(),
      },
    );
  }

  void _leaveActiveChatSocket({bool sendLeave = true}) {
    final chatRoomId = _pendingChatJoin?.roomId ?? _joinedChatRoomId;
    final socket = _container?.realtime;
    if (sendLeave &&
        chatRoomId.isNotEmpty &&
        socket?.status == RealtimeSocketStatus.open) {
      socket!.send(event: 'chat.room.leave', data: {'roomId': chatRoomId});
    }
    _joinedChatRoomId = '';
    _pendingChatJoin = null;
    _pendingChatSync = null;
    _chatJoinTimer?.cancel();
    _chatSyncTimer?.cancel();
  }

  void _resetOrderRoomOperations() {
    _orderRoomEpoch++;
    for (final token in _activeRoomUploadCancels.values) {
      token.cancel();
    }
    _activeRoomUploadCancels.clear();
    _activeRoomPendingRetries.clear();
    _leaveActiveChatSocket();
    _roomHistoryRequest = null;
    _roomHistoryHint = null;
    _auditionMicBusy = false;
    _unconfirmedAuditionMic = null;
    roomMessages = const [];
  }

  void _mergeRoomMessages(
    Iterable<RoomChatMessage> messages, {
    Set<RoomChatMessage> refreshable = const {},
  }) {
    final chatRoomId = _activeChatRoomId;
    if (chatRoomId.isEmpty) return;
    final next = [...roomMessages];
    var changed = false;
    for (final message in messages) {
      if ((message.id.isEmpty && message.clientMessageId.isEmpty) ||
          (message.roomId.isNotEmpty && message.roomId != chatRoomId)) {
        continue;
      }
      final index = next.indexWhere(
        (item) =>
            (message.id.isNotEmpty && item.id == message.id) ||
            (message.clientMessageId.isNotEmpty &&
                item.clientMessageId == message.clientMessageId),
      );
      if (index >= 0) {
        final existing = next[index];
        final upgradingOptimistic =
            (existing.isSending || existing.isFailed) &&
            !message.isSending &&
            !message.isFailed;
        if (refreshable.contains(existing) || upgradingOptimistic) {
          next[index] = upgradingOptimistic && existing.localImageBytes != null
              ? message.copyWith(localImageBytes: existing.localImageBytes)
              : message;
          changed = true;
        }
        continue;
      }
      changed = true;
      next.add(message);
    }
    if (!changed) return;
    if (next.every((item) => BigInt.tryParse(item.messageSeq) != null)) {
      next.sort(
        (a, b) =>
            BigInt.parse(a.messageSeq).compareTo(BigInt.parse(b.messageSeq)),
      );
    }
    roomMessages = next;
    notifyListeners();
  }

  bool _isActiveChatEnvelope(Map<String, dynamic> data) {
    final chatRoomId = _activeChatRoomId;
    if (chatRoomId.isEmpty) return false;
    final hint = asId(data['roomId'], asId(data['chatRoomId']));
    return hint == chatRoomId;
  }

  @visibleForTesting
  Future<void> debugHandleRoomEvent(RealtimeEnvelope envelope) {
    return _applyRoomRealtimeEvent(envelope);
  }

  Future<void> _applyRoomRealtimeEvent(RealtimeEnvelope envelope) async {
    if (envelope.event == 'socket.error') {
      if (_pendingChatJoin?.requestId == envelope.requestId &&
          envelope.requestId != null) {
        _pendingChatJoin = null;
        _chatJoinTimer?.cancel();
      }
      final sync = _pendingChatSync;
      if (sync != null && sync.requestId == envelope.requestId) {
        _pendingChatSync = null;
        if (asString(asJsonMap(envelope.data)['code']) ==
            'CHAT_SYNC_RATE_LIMITED') {
          final chatRoomId = _activeChatRoomId;
          _chatSyncTimer?.cancel();
          _chatSyncTimer = Timer(const Duration(seconds: 10), () {
            _syncActiveChatSocket(chatRoomId, sync.after);
          });
        }
      }
      final pending = _pendingChatSends.remove(envelope.requestId);
      if (pending != null && !pending.isCompleted) {
        final data = asJsonMap(envelope.data);
        pending.completeError(
          ApiError(
            asString(data['message'], '消息发送失败，请稍后重试'),
            kind: ApiErrorKind.business,
          ),
        );
      }
      return;
    }
    if (envelope.event == 'chat.room.joined') {
      final pending = _pendingChatJoin;
      if (pending == null ||
          pending.requestId != envelope.requestId ||
          !_isActiveChatEnvelope(asJsonMap(envelope.data))) {
        return;
      }
      _pendingChatJoin = null;
      _chatJoinTimer?.cancel();
      _joinedChatRoomId = pending.roomId;
      _syncActiveChatSocket(pending.roomId, pending.after);
      return;
    }
    if (envelope.event == 'chat.message.ack') {
      final pending = _pendingChatSends.remove(envelope.requestId);
      final message = mapRoomChatMessage(asJsonMap(envelope.data));
      if (pending != null && !pending.isCompleted) {
        pending.complete(message);
      }
      if (_isActiveChatEnvelope(asJsonMap(envelope.data))) {
        _mergeRoomMessages([message]);
      }
      return;
    }
    if (envelope.event == 'chat.message.created') {
      final data = asJsonMap(envelope.data);
      final message = mapRoomChatMessage(data);
      if (message.roomId.isNotEmpty) {
        final voiceRoomId = _chatToVoiceRoomId[message.roomId] ?? '';
        _emitConversationPatch(
          ConversationRealtimePatch(
            roomId: voiceRoomId,
            chatRoomId: message.roomId,
            lastMessagePreview: message.displayContent,
            lastCommunicationTime: message.sendTime.isEmpty
                ? null
                : message.sendTime,
            lastMessageSeq: message.messageSeq.isEmpty
                ? null
                : message.messageSeq,
          ),
        );
      }
      if (!_isActiveChatEnvelope(data)) return;
      _mergeRoomMessages([message]);
      return;
    }
    if (envelope.event == 'chat.sync') {
      final data = asJsonMap(envelope.data);
      final pending = _pendingChatSync;
      if (pending == null ||
          pending.requestId != envelope.requestId ||
          !_isActiveChatEnvelope(data)) {
        return;
      }
      _pendingChatSync = null;
      final list = data['messages'];
      if (list is List) {
        _mergeRoomMessages(
          list.whereType<Map>().map(
            (item) => mapRoomChatMessage(asJsonMap(item)),
          ),
        );
      }
      final nextSeq = BigInt.tryParse(asId(data['lastMessageSeq']));
      if (asBool(data['hasMore']) &&
          nextSeq != null &&
          nextSeq > (pending.after ?? BigInt.zero)) {
        final chatRoomId = _activeChatRoomId;
        _chatSyncTimer?.cancel();
        _chatSyncTimer = Timer(const Duration(milliseconds: 1500), () {
          _syncActiveChatSocket(chatRoomId, nextSeq);
        });
      }
      return;
    }
    if (envelope.event == 'chat.room.updated') {
      final data = asJsonMap(envelope.data);
      _handleChatRoomUpdatedForConversations(data);
      final chatRoomId = _activeChatRoomId;
      if (chatRoomId.isEmpty ||
          asId(data['id'], asId(data['roomId'])) != chatRoomId) {
        return;
      }
      final seq = BigInt.tryParse(asId(data['lastMessageSeq']));
      if (seq != null && seq > (_latestRoomMessageSeq ?? BigInt.zero)) {
        await _loadRoomMessages(hint: seq);
      }
      return;
    }
    if (envelope.event == 'voice.call.created') {
      await _handleVoiceCallCreatedEvent(asJsonMap(envelope.data));
      return;
    }
    if (envelope.event == 'voice.call.changed') {
      await _handleVoiceCallChangedEvent(asJsonMap(envelope.data));
      return;
    }

    final data = asJsonMap(envelope.data);
    final hintRoom = asId(data['roomId'], asId(data['targetRoomId']));
    final hintChat = asId(data['chatRoomId'], asId(data['roomId']));
    if (envelope.event == 'voice.room.closed' && hintRoom.isNotEmpty) {
      _terminationGate.markRoomTerminated(hintRoom);
      _clearClosedRoomUnread(hintRoom);
      incomingVoiceCalls.removeWhere((item) => item.roomId == hintRoom);
      if (chatCallsByRoom[hintRoom]?.isRinging == true) {
        chatCallsByRoom.remove(hintRoom);
      }
      if (chatVoiceRooms.containsKey(hintRoom)) {
        chatVoiceRooms[hintRoom] = chatVoiceRooms[hintRoom]!.copyWith(
          status: 'CLOSED',
        );
      }
      if (isChatVoiceRoom(hintRoom)) {
        await endChatVoice(notice: '房间已结束，语音已关闭');
        return;
      }
      if (activeVoiceRoom?.roomId == hintRoom) {
        endVoiceRoom();
        return;
      }
      _scheduleCallExpiryTimer();
      notifyListeners();
      return;
    }

    if (envelope.event == 'voice.room.member.hangup' && hintRoom.isNotEmpty) {
      if (chatVoiceRooms.containsKey(hintRoom) || isChatVoiceRoom(hintRoom)) {
        await syncChatVoiceRoom(hintRoom);
      }
      if (isChatVoiceRoom(hintRoom)) {
        final actorId = asId(data['userId'], asId(data['memberId']));
        final me = currentUser?.id ?? '';
        final ended =
            asBool(data['oneOnOneEnded']) || actorId.isEmpty || actorId != me;
        if (ended) {
          await endChatVoice(notice: '对方已挂断，语音已结束');
          return;
        }
      }
      if (activeVoiceRoom?.kind == VoiceRoomKind.order &&
          activeVoiceRoom?.live == true &&
          activeVoiceRoom?.roomId == hintRoom) {
        await _syncActiveOrderRoom();
      }
      return;
    }

    if (envelope.event == 'voice.room.presence.changed' &&
        hintRoom.isNotEmpty) {
      if (chatVoiceRooms.containsKey(hintRoom) || isChatVoiceRoom(hintRoom)) {
        await syncChatVoiceRoom(hintRoom);
      }
      if (isChatVoiceRoom(hintRoom)) {
        final oneOnOneEnded = asBool(data['oneOnOneEnded']);
        final actorId = asId(data['userId'], asId(data['memberId']));
        final presenceStatus = asString(data['presenceStatus']).toUpperCase();
        final me = currentUser?.id ?? '';
        final room = chatVoiceRooms[hintRoom];
        final peerOffline =
            room != null && !hasOtherVoiceOnlineMember(room, me);
        final hasRinging = chatCallsByRoom[hintRoom]?.isRinging == true;
        if (oneOnOneEnded ||
            (presenceStatus == 'DISCONNECTED' &&
                actorId != me &&
                peerOffline &&
                !hasRinging)) {
          await endChatVoice(notice: '对方已退出语音');
          return;
        }
      }
      if (activeVoiceRoom?.kind == VoiceRoomKind.order &&
          activeVoiceRoom?.live == true &&
          activeVoiceRoom?.roomId == hintRoom) {
        await _syncActiveOrderRoom();
      }
      return;
    }

    if (hintRoom.isNotEmpty &&
        const {
          'voice.room.changed',
          'voice.room.member.added',
          'voice.room.member.removed',
          'voice.room.member.left',
        }.contains(envelope.event)) {
      _emitConversationPatch(
        ConversationRealtimePatch(roomId: hintRoom, needsFullRefresh: true),
      );
    }

    if (hintRoom.isNotEmpty &&
        (isChatVoiceRoom(hintRoom) || chatVoiceRooms.containsKey(hintRoom))) {
      await syncChatVoiceRoom(hintRoom);
    }

    final session = activeVoiceRoom;
    if (session == null || !session.live) return;
    if (hintRoom.isNotEmpty &&
        hintRoom != session.roomId &&
        hintChat != session.chatRoomId) {
      return;
    }
    if (session.kind == VoiceRoomKind.order) {
      await _syncActiveOrderRoom();
      if (envelope.event == 'voice.room.changed' &&
          session.orderId.isNotEmpty) {
        try {
          await refreshOrder(session.orderId);
        } catch (_) {}
      }
    }
  }

  void _emitConversationPatch(ConversationRealtimePatch patch) {
    if (_disposed || _conversationUpdateController.isClosed) return;
    _conversationUpdateController.add(patch);
  }

  void _handleChatRoomUpdatedForConversations(Map<String, dynamic> data) {
    final chatRoomId = asId(data['id'], asId(data['roomId']));
    if (chatRoomId.isEmpty) return;
    var voiceRoomId = asId(data['voiceRoomId']);
    if (voiceRoomId.isEmpty) {
      final directKey = asString(data['directKey']);
      final match = RegExp(r'^voice-room:(\d+)$').firstMatch(directKey);
      if (match != null) voiceRoomId = match.group(1)!;
    }
    if (voiceRoomId.isEmpty) {
      voiceRoomId = _chatToVoiceRoomId[chatRoomId] ?? '';
    }
    if (voiceRoomId.isNotEmpty) {
      _chatToVoiceRoomId[chatRoomId] = voiceRoomId;
    }
    int? parsedUnread;
    if (data.containsKey('unreadCount') && data['unreadCount'] != null) {
      final raw = asInt(data['unreadCount'], -1);
      if (raw >= 0) parsedUnread = raw;
    }
    final session = noticeSession;
    if (session != null && parsedUnread != null && voiceRoomId.isNotEmpty) {
      if (_chatUnreadSession == session) {
        final previous = _chatUnreadByRoomId[voiceRoomId] ?? 0;
        if (parsedUnread == 0) {
          _chatUnreadByRoomId.remove(voiceRoomId);
        } else {
          _chatUnreadByRoomId[voiceRoomId] = parsedUnread;
        }
        final currentTotal = _chatUnreadTotal;
        if (currentTotal != null) {
          _chatUnreadTotal = (currentTotal - previous + parsedUnread).clamp(
            0,
            1 << 30,
          );
        } else {
          _chatUnreadTotal = _chatUnreadByRoomId.values.fold<int>(
            0,
            (sum, count) => sum + count,
          );
        }
      } else {
        _chatUnreadSession = session;
        _chatUnreadByRoomId.clear();
        if (parsedUnread > 0) {
          _chatUnreadByRoomId[voiceRoomId] = parsedUnread;
        }
        _chatUnreadTotal = parsedUnread;
      }
      notifyListeners();
    }
    final versionRaw = data['voiceRoomVersion'];
    final voiceRoomVersion = versionRaw == null ? null : asInt(versionRaw, -1);
    final lastTime = asString(data['lastMessageTime']);
    final lastSeq = asId(data['lastMessageSeq']);
    _emitConversationPatch(
      ConversationRealtimePatch(
        roomId: voiceRoomId,
        chatRoomId: chatRoomId,
        unreadCount: parsedUnread,
        lastMessagePreview: data.containsKey('lastMessageContent')
            ? data['lastMessageContent']?.toString()
            : null,
        lastCommunicationTime: lastTime.isEmpty ? null : lastTime,
        voiceRoomVersion: voiceRoomVersion != null && voiceRoomVersion >= 0
            ? voiceRoomVersion
            : null,
        lastMessageSeq: lastSeq.isEmpty ? null : lastSeq,
      ),
    );
  }

  void _clearClosedRoomUnread(String roomId) {
    final session = noticeSession;
    if (session != null && _chatUnreadSession == session) {
      final removed = _chatUnreadByRoomId.remove(roomId);
      if (removed != null && _chatUnreadTotal != null) {
        _chatUnreadTotal = (_chatUnreadTotal! - removed).clamp(0, 1 << 30);
      }
    }
    _emitConversationPatch(
      ConversationRealtimePatch(roomId: roomId, unreadCount: 0, closed: true),
    );
  }

  Future<void> _handleVoiceCallCreatedEvent(Map<String, dynamic> data) async {
    var call = mapVoiceCall(data);
    if (call.roomId.isNotEmpty && call.isRinging) {
      _terminationGate.clearRoomTermination(call.roomId);
    }
    if (call.id.isNotEmpty && _container != null) {
      try {
        final fresh = await _container.rooms.getCall(call.id);
        if (fresh.id.isNotEmpty) call = fresh;
      } catch (_) {}
    }
    if (_terminationGate.isSuppressed(call)) return;
    if (!call.isRinging) {
      await _applyTerminalOrAcceptedCall(call);
      return;
    }
    _applyRingingCall(call);
  }

  void _applyRingingCall(VoiceCall call) {
    final me = currentUser?.id ?? '';
    if (call.isIncomingFor(me)) {
      incomingVoiceCalls.removeWhere((item) => item.id == call.id);
      incomingVoiceCalls.insert(0, call);
      if (call.roomId.isNotEmpty) {
        chatCallsByRoom[call.roomId] = call;
        chatBusyByRoom.remove(call.roomId);
      }
    } else if (call.isOutgoingFrom(me) && call.roomId.isNotEmpty) {
      chatCallsByRoom[call.roomId] = call;
    }
    _scheduleCallExpiryTimer();
    notifyListeners();
  }

  Future<void> _handleVoiceCallChangedEvent(Map<String, dynamic> data) async {
    var call = mapVoiceCall(data);
    if (call.status == VoiceCallStatus.unknown &&
        call.id.isNotEmpty &&
        _container != null) {
      try {
        final fresh = await _container.rooms.getCall(call.id);
        if (fresh.id.isNotEmpty) call = fresh;
      } catch (_) {}
    }
    await _applyTerminalOrAcceptedCall(call);
  }

  Future<void> _applyTerminalOrAcceptedCall(VoiceCall call) async {
    if (call.isRinging) {
      if (call.roomId.isNotEmpty) {
        _terminationGate.clearRoomTermination(call.roomId);
      }
      _applyRingingCall(call);
      return;
    }
    if (call.id.isNotEmpty) {
      _terminationGate.markCallTerminated(call.id);
      incomingVoiceCalls.removeWhere((item) => item.id == call.id);
    }
    if (call.roomId.isNotEmpty) {
      chatBusyByRoom.remove(call.roomId);
      chatCallsByRoom[call.roomId] = call;
    }
    if (call.status == VoiceCallStatus.accepted) {
      if (call.roomId.isNotEmpty) {
        await syncChatVoiceRoom(call.roomId);
      }
      _scheduleCallExpiryTimer();
      notifyListeners();
      return;
    }

    final me = currentUser?.id ?? '';
    final outgoing = call.isOutgoingFrom(me);
    final notice = call.statusMessage(outgoing: outgoing);
    if (call.roomId.isNotEmpty && isChatVoiceRoom(call.roomId)) {
      final room = chatVoiceRooms[call.roomId];
      final peerOnline = room != null && hasOtherVoiceOnlineMember(room, me);
      if (outgoing || !peerOnline) {
        await endChatVoice(notice: notice, keepCall: true);
        _scheduleCallExpiryTimer();
        return;
      }
    } else if (call.roomId.isNotEmpty) {
      chatVoiceNotices[call.roomId] = notice;
    }
    _scheduleCallExpiryTimer();
    notifyListeners();
  }

  Future<void> _syncActiveOrderRoom() async {
    final session = activeVoiceRoom;
    if (_container == null ||
        session == null ||
        !session.live ||
        session.kind != VoiceRoomKind.order) {
      return;
    }
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    try {
      final room = await _container.rooms.get(session.roomId);
      if (epoch != _orderRoomEpoch ||
          generation != sessionGeneration ||
          room.id != session.roomId) {
        return;
      }
      _applyActiveOrderRoomSnapshot(room);
      if (room.roomPurpose != 'AUDITION' &&
          epoch == _orderRoomEpoch &&
          activeVoiceRoom?.roomId == room.id) {
        await _loadRoomMessages();
        _joinActiveChatSocket();
      }
    } catch (_) {
      // Keep the last confirmed snapshot until the room can be read again.
    }
  }

  void _applyActiveOrderRoomSnapshot(OrderRoomSnapshot room) {
    final session = activeVoiceRoom;
    if (session == null ||
        session.kind != VoiceRoomKind.order ||
        session.roomId != room.id ||
        room.version < (activeOrderRoom?.version ?? 0)) {
      return;
    }
    if (room.isClosed) {
      _terminationGate.markRoomTerminated(room.id);
      endVoiceRoom();
      return;
    }
    final oldChatRoomId = _activeChatRoomId;
    final chatRoomId = room.chatRoomId.isEmpty
        ? session.chatRoomId
        : room.chatRoomId;
    activeOrderRoom = room.copyWith(chatRoomId: chatRoomId);
    activeVoiceRoom = session.copyWith(
      companionJoined: room.members.any(
        (item) => item.role == '陪玩' && (item.voiceOnline || item.inRoom),
      ),
      chatRoomId: chatRoomId,
    );
    if (oldChatRoomId != _activeChatRoomId) {
      _leaveActiveChatSocket();
      _roomHistoryRequest = null;
      _roomHistoryHint = null;
      roomMessages = const [];
      _joinActiveChatSocket();
      unawaited(_loadRoomMessages());
    }
    notifyListeners();
  }

  Future<void> _loadRoomMessages({BigInt? hint}) {
    final container = _container;
    final chatRoomId = _activeChatRoomId;
    if (container == null || chatRoomId.isEmpty) return Future.value();
    final pending = _roomHistoryRequest;
    if (pending != null) {
      if (hint != null &&
          (_roomHistoryHint == null || hint > _roomHistoryHint!)) {
        _roomHistoryHint = hint;
      }
      return pending;
    }
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    final refreshable = roomMessages.toSet();
    late final Future<void> request;
    request = container.rooms
        .messages(chatRoomId)
        .then((history) {
          if (epoch == _orderRoomEpoch &&
              generation == sessionGeneration &&
              _activeChatRoomId == chatRoomId &&
              identical(_roomHistoryRequest, request)) {
            _mergeRoomMessages(history, refreshable: refreshable);
          }
        })
        .catchError((Object _) {
          // Realtime delivery and voice can continue if history is unavailable.
        })
        .whenComplete(() {
          if (!identical(_roomHistoryRequest, request)) return;
          _roomHistoryRequest = null;
          final latestHint = _roomHistoryHint;
          _roomHistoryHint = null;
          if (epoch == _orderRoomEpoch &&
              generation == sessionGeneration &&
              _activeChatRoomId == chatRoomId &&
              latestHint != null &&
              latestHint > (hint ?? BigInt.zero) &&
              latestHint > (_latestRoomMessageSeq ?? BigInt.zero)) {
            unawaited(_loadRoomMessages(hint: latestHint));
          }
        });
    return _roomHistoryRequest = request;
  }

  Companion _companionForOrder(ClubOrder order) {
    if (order.playmateId.isNotEmpty) {
      for (final item in companions) {
        if (item.id == order.playmateId ||
            item.playmateProfileId == order.playmateId) {
          return item;
        }
      }
    }
    if (isLive || order.playmateName.isNotEmpty) {
      return Companion(
        id: order.playmateId,
        name: order.playmateName.isEmpty ? '待确认陪玩' : order.playmateName,
        avatarUrl: order.playmateAvatarUrl,
        games: const ['不限游戏'],
        specialties: const [],
        intro: '',
        rating: 0,
        orders: 0,
        hourlyPrice: 0,
        availability: CompanionAvailability.online,
      );
    }
    return MockData.companions.firstWhere(
      (item) => item.id == 'provider-echo',
      orElse: () => MockData.companions.first,
    );
  }

  void startCompanionOrderVoice(CompanionWorkOrder order) {
    if (activeVoiceRoom?.kind == VoiceRoomKind.order &&
        activeVoiceRoom?.orderNumber == order.number) {
      expandVoiceRoom();
      return;
    }
    _startOrderVoice(
      orderNumber: order.number,
      playerName: order.playerName,
      companion: _currentCompanion,
      appointmentLabel: order.schedule,
    );
  }

  bool minimizeVoiceRoom() {
    final room = activeVoiceRoom;
    if (room == null || !room.canMinimize) return false;
    if (activeOrderRoom?.roomPurpose == 'AUDITION') return false;
    voiceRoomMinimized = true;
    notifyListeners();
    return true;
  }

  void expandVoiceRoom() {
    if (activeVoiceRoom == null || !voiceRoomMinimized) return;
    voiceRoomMinimized = false;
    notifyListeners();
  }

  Future<void> toggleVoiceMicrophone() async {
    final room = activeVoiceRoom;
    if (room == null || _voiceToggleBusy) return;
    if (voicePhase == 'connecting') return;
    _voiceToggleBusy = true;
    try {
      if (!isVoiceOnline) {
        if (room.roomId.isNotEmpty) {
          await _connectRoomVoiceCore(
            room.roomId,
            isChat: room.kind == VoiceRoomKind.chat,
          );
        }
        return;
      }
      final muted = !voiceMicrophoneMuted;
      await _container?.voice.setMicrophoneEnabled(!muted);
      if (activeVoiceRoom?.id != room.id || !isVoiceOnline) return;
      voiceMicrophoneMuted = muted;
      notifyListeners();
    } finally {
      _voiceToggleBusy = false;
    }
  }

  void toggleVoiceSpeaker() {
    if (activeVoiceRoom == null) return;
    voiceSpeakerEnabled = !voiceSpeakerEnabled;
    notifyListeners();
    final voice = _container?.voice;
    if (voice != null) {
      unawaited(voice.setSpeakerEnabled(voiceSpeakerEnabled));
    }
  }

  void endVoiceRoom() {
    if (activeVoiceRoom?.kind == VoiceRoomKind.chat) {
      unawaited(endChatVoice());
      return;
    }
    final inviteId = activeVoiceRoom?.inviteId;
    if (inviteId != null) {
      _orderStageOverrides[inviteId] = CompanionOrderStage.interviewCompleted;
    }
    unawaited(_disconnectOrderVoice());
    _resetOrderRoomOperations();
    activeVoiceRoom = null;
    activeOrderRoom = null;
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
    voiceConnectedAt = null;
    remoteRtcUserIds = const {};
    speakingRtcUserIds = const {};
    localRtcUserId = null;
    activeChatVoiceCompanion = null;
    notifyListeners();
  }

  void startCompanionOrder(CompanionWorkOrder order) {
    _orderStageOverrides[order.id] = CompanionOrderStage.inProgress;
    notifyListeners();
  }

  void completeCompanionOrder(CompanionWorkOrder order) {
    _orderStageOverrides[order.id] = CompanionOrderStage.completed;
    notifyListeners();
  }

  bool withdrawCompanionIncome(int amount) {
    if (!withdrawalAccountBound || amount <= 0 || amount > companionBalance) {
      return false;
    }
    companionBalance -= amount;
    notifyListeners();
    return true;
  }

  bool convertCompanionIncomeToDiamonds(int amount) {
    if (amount <= 0 || amount > companionBalance) return false;
    companionBalance -= amount;
    balance += amount;
    notifyListeners();
    return true;
  }

  void bindWithdrawalAccount() {
    withdrawalAccountBound = true;
    notifyListeners();
  }

  void updateCompanionHourlyRate(int rate) {
    if (rate <= 0) return;
    companionHourlyRate = rate;
    notifyListeners();
  }

  void updateCompanionProfile({
    required String nickname,
    required String primaryGame,
    required String introduction,
  }) {
    if (nickname.trim().isEmpty ||
        primaryGame.trim().isEmpty ||
        introduction.trim().isEmpty) {
      return;
    }
    companionNickname = nickname.trim();
    companionPrimaryGame = primaryGame.trim();
    companionIntroduction = introduction.trim();
    notifyListeners();
  }

  void updateCompanionSchedule(String day, String availability) {
    if (!companionSchedule.containsKey(day) || availability.trim().isEmpty) {
      return;
    }
    companionSchedule[day] = availability.trim();
    notifyListeners();
  }

  bool pay(String orderId, int amount) {
    if (isLive) return false;
    if (paidOrderIds.contains(orderId)) return true;
    if (balance < amount) return false;
    balance -= amount;
    paidOrderIds.add(orderId);
    notifyListeners();
    return true;
  }

  bool acceptOrder(ClubOrder order) {
    if (order.status != '待验收' && !acceptedOrderIds.contains(order.id)) {
      return false;
    }
    if (acceptedOrderIds.add(order.id)) notifyListeners();
    return true;
  }

  bool submitOrderReview(
    ClubOrder order, {
    required int rating,
    required String comment,
  }) {
    if (!acceptedOrderIds.contains(order.id) ||
        rating < 1 ||
        rating > 5 ||
        _orderReviews.containsKey(order.id)) {
      return false;
    }
    _orderReviews[order.id] = OrderReview(
      rating: rating,
      comment: comment.trim(),
    );
    notifyListeners();
    return true;
  }

  Future<void> start() async {
    if (!isLive || _container == null) return;
    playerCurrencyName = _container.tenant.playerCurrency.name;
    providerCurrencyName = _container.tenant.coachCurrency.name;
    await restoreSession();
    await Future.wait([_refreshTenantQuietly(), loadCatalog()]);
  }

  Future<void> _refreshTenantQuietly() async {
    if (_container == null) return;
    await _container.refreshTenant();
    final nextPlayer = _container.tenant.playerCurrency.name;
    final nextProvider = _container.tenant.coachCurrency.name;
    var changed = false;
    if (nextPlayer.isNotEmpty && nextPlayer != playerCurrencyName) {
      playerCurrencyName = nextPlayer;
      changed = true;
    }
    if (nextProvider.isNotEmpty && nextProvider != providerCurrencyName) {
      providerCurrencyName = nextProvider;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> restoreSession() async {
    if (!isLive || _container == null || !_container.auth.hasSession) return;
    try {
      await _hydrateAccount();
    } on ApiError catch (error) {
      if (error.isUnauthorized) {
        await _container.auth.clearSession();
        _clearAccount();
      }
    }
  }

  Future<void> loadCatalog() async {
    if (!isLive || _container == null) return;
    catalogLoading = true;
    catalogError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _container.home.banners(),
        _container.home.featuredServices(),
        _container.home.starPlaymates(),
        _container.services.page(),
        _container.playmates.page(),
      ]).timeout(_container.config.requestTimeout);
      banners = results[0] as List<HomeBanner>;
      final featured = results[1] as List<ClubService>;
      final stars = results[2] as List<Companion>;
      final catalog = results[3] as ({List<ClubService> list, int total});
      final playmates = results[4] as ({List<Companion> list, int total});
      _services = catalog.list.isNotEmpty ? catalog.list : featured;
      _companions = playmates.list.isNotEmpty ? playmates.list : stars;
      catalogError = null;
    } on ApiError catch (error) {
      catalogError = error.message;
    } catch (_) {
      catalogError = '网络异常，请检查您的网络';
    } finally {
      catalogLoading = false;
      notifyListeners();
    }
  }

  Future<ClubService> hydrateService(
    ClubService service, {
    bool strict = false,
  }) async {
    if (!isLive || _container == null) return service;
    try {
      final owner = noticeSession;
      final detail = await _container.services.get(service.id);
      if (owner != noticeSession) {
        throw const ApiError('账号已切换，请刷新', kind: ApiErrorKind.unauthorized);
      }
      final index = _services.indexWhere((item) => item.id == service.id);
      if (index >= 0 && detail.favorited == null) {
        _services = [..._services]..[index] = detail;
        notifyListeners();
      }
      return detail;
    } on ApiError {
      if (strict) rethrow;
      return service;
    }
  }

  Future<ServiceFilters> serviceFilters() => _container!.services.filters();

  Future<({List<ClubService> list, int total})> servicePage({
    String keyword = '',
    String gameCode = '',
    String category = '',
    List<String> featureTags = const [],
    String sort = 'RECOMMENDED',
    int pageNo = 1,
  }) async => _container!.services.page(
    keyword: keyword,
    gameCode: gameCode,
    category: category,
    featureTags: featureTags,
    sort: sort,
    pageNo: pageNo,
    pageSize: 15,
  );

  Future<({List<Companion> list, int total})> serviceCandidates({
    required ClubService service,
    required ServiceSku sku,
    required String schedule,
    String keyword = '',
    String status = 'ALL',
    String sort = 'RECOMMENDED',
    int pageNo = 1,
  }) async {
    final container = _container;
    if (container == null) return (list: companions, total: companions.length);
    final result = await container.playmates.candidates(
      productId: service.id,
      skuId: sku.id,
      slot: parseBookingSlot(schedule),
      keyword: keyword,
      status: status,
      sort: sort,
      pageNo: pageNo,
    );
    return (
      list: result.list
          .where(
            (item) => item.userId.isEmpty || item.userId != currentUser?.id,
          )
          .toList(),
      total: result.total,
    );
  }

  bool isOwnCompanion(Companion companion) {
    final user = currentUser;
    if (user == null) return false;
    return (companion.userId.isNotEmpty && companion.userId == user.id) ||
        (user.playmateProfileId?.isNotEmpty == true &&
            (companion.id == user.playmateProfileId ||
                companion.playmateProfileId == user.playmateProfileId));
  }

  Future<({List<Companion> list, int total})> companionPage({
    String keyword = '',
    String availability = '',
    String gameCode = '',
    String sort = 'RECOMMENDED',
    int pageNo = 1,
  }) async => _container!.playmates.page(
    keyword: keyword,
    availability: availability,
    gameCode: gameCode,
    sort: sort,
    pageNo: pageNo,
    pageSize: 15,
  );

  Future<Companion> hydrateCompanion(
    Companion companion, {
    bool strict = false,
  }) async {
    if (!isLive || _container == null) return companion;
    try {
      final owner = noticeSession;
      final detail = await _container.playmates.get(companion.id);
      if (owner != noticeSession) {
        throw const ApiError('账号已切换，请刷新', kind: ApiErrorKind.unauthorized);
      }
      final index = _companions.indexWhere((item) => item.id == companion.id);
      if (index >= 0 && detail.followed == null) {
        _companions = [..._companions]..[index] = detail;
        notifyListeners();
      }
      return detail;
    } on ApiError {
      if (strict) rethrow;
      return companion;
    }
  }

  Future<void> login({
    required String mobile,
    required String password,
    String? proof,
  }) async {
    if (_container == null) return;
    sessionBusy = true;
    notifyListeners();
    try {
      await _container.auth.login(
        LoginCommand(mobile: mobile, password: password),
        proof: proof,
      );
      await _hydrateAccount();
    } finally {
      sessionBusy = false;
      notifyListeners();
    }
  }

  Future<RegistrationAgreements> registrationAgreements() async {
    final container = _container;
    if (container == null) throw StateError('服务尚未初始化');
    return container.auth.registrationAgreements(tenantCode);
  }

  Future<void> register(RegisterCommand command) async {
    if (_container == null) throw StateError('服务尚未初始化');
    sessionBusy = true;
    notifyListeners();
    try {
      await _container.auth.register(command);
      await _hydrateAccount();
    } finally {
      sessionBusy = false;
      notifyListeners();
    }
  }

  Future<RegisterCodeDelivery> sendRegisterCode(
    String mobile, {
    String? proof,
  }) {
    return _container!.auth.sendRegisterCode(
      SendRegisterCodeCommand(mobile: mobile),
      proof: proof,
    );
  }

  Future<RegisterCodeDelivery> sendResetCode(String mobile, {String? proof}) =>
      _container!.auth.sendResetCode(mobile, proof: proof);
  Future<String> checkAuthPuzzle(Map<String, dynamic> body) =>
      _container!.auth.checkPuzzle(body);

  Future<void> resetPassword(ResetPasswordCommand command) {
    return _container!.auth.resetPassword(command);
  }

  Future<ClubBrand> loadBrand() {
    return _container!.brand.get(tenantCode);
  }

  Future<void> _hydrateAccount() async {
    if (_container == null) return;
    final user = await _container.auth.currentUser();
    if (!user.enabled) {
      await _container.auth.clearSession();
      throw const ApiError('当前账号已被禁用', kind: ApiErrorKind.business);
    }
    _container.orders.clearCheckoutSession();
    orderBusy = false;
    _container.memeStickers.clearCache();
    _container.gifts.clearAllPendingRoomGifts();
    currentUser = user;
    unawaited(refreshAllUnreadCounts());
    _playerProfile = null;
    _favoriteGameOptions = null;
    _demoAvatarBytes = null;
    _playerWallet = null;
    _walletRequest = null;
    identityBound = true;
    realNameVerified = user.realname;
    if (user.nickname.trim().isNotEmpty) {
      companionNickname = user.nickname.trim();
    }
    if (user.playmate) {
      companionApplicationStatus = CompanionApplicationStatus.approved;
    }
    try {
      await refreshRealname();
    } on ApiError {
      // 实名摘要失败不影响登录，沿用 get-user-info 的 isRealname。
    }
    try {
      final application = await _container.account.playmateApplication();
      companionApplicationStatus = switch (application.status) {
        1 => CompanionApplicationStatus.pending,
        2 => CompanionApplicationStatus.approved,
        3 => CompanionApplicationStatus.rejected,
        _ =>
          user.playmate
              ? CompanionApplicationStatus.approved
              : CompanionApplicationStatus.notApplied,
      };
    } on ApiError {
      if (user.playmate) {
        companionApplicationStatus = CompanionApplicationStatus.approved;
      }
    }
    await _refreshWalletQuietly();
    await loadOrders();
    if (authenticated) _startOrderRealtime();
    appleRecharge?.recoverQuietly();
    notifyListeners();
  }

  @visibleForTesting
  void startRealtimeForTesting() => _startOrderRealtime();

  void _startOrderRealtime() {
    final container = _container;
    if (!isLive || container == null) return;
    _orderRealtime?.detach();
    _orderRealtime = OrderRealtimeCoordinator(
      socket: container.realtime,
      onOrderHint: _applyOrderRealtimeHint,
      onWalletHint: _refreshWalletQuietly,
      onNoticeHint: () => refreshUnreadMessages(invalidated: true),
      onRoomEvent: _applyRoomRealtimeEvent,
      onSocketOpen: () async {
        unawaited(refreshAllUnreadCounts(invalidated: true));
        _leaveActiveChatSocket(sendLeave: false);
        _joinActiveChatSocket();
        unawaited(_loadRoomMessages());
        await loadOrders(silent: true);
        await _refreshWalletQuietly();
        if (activeVoiceRoom?.kind == VoiceRoomKind.chat &&
            activeVoiceRoom!.roomId.isNotEmpty) {
          await syncChatVoiceRoom(activeVoiceRoom!.roomId);
        } else {
          await _syncActiveOrderRoom();
        }
        unawaited(reconcilePendingVoiceCalls());
      },
    )..attach();
    _startVoiceCallPolling();
  }

  void _startVoiceCallPolling() {
    _voiceCallPollTimer?.cancel();
    _voiceCallPollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      unawaited(reconcilePendingVoiceCalls());
    });
  }

  void _stopOrderRealtime() {
    _voiceCallPollTimer?.cancel();
    _voiceCallPollTimer = null;
    _callExpiryTimer?.cancel();
    _callExpiryTimer = null;
    _orderRealtime?.detach();
    _orderRealtime = null;
    _container?.realtime.close(stopReconnect: true);
  }

  Future<void> _applyOrderRealtimeHint(OrderRealtimeHint hint) async {
    final orderId = hint.resolvedOrderId;
    debugPrint(
      '[realtime] order hint id=$orderId version=${hint.resolvedVersion} '
      'matching=${hint.matchingStatus}',
    );
    if (orderId.isNotEmpty) {
      try {
        await refreshOrder(orderId);
        if (activeVoiceRoom?.orderId == orderId) {
          await _syncActiveOrderRoom();
        }
        return;
      } on ApiError {
        // 单笔刷新失败时回退到列表，避免卡在匹配中。
      } catch (_) {
        // 网络抖动时回退到列表。
      }
    }
    await loadOrders(silent: true);
  }

  void _clearAccount() {
    _container?.orders.clearCheckoutSession();
    orderBusy = false;
    _container?.memeStickers.clearCache();
    _container?.gifts.clearAllPendingRoomGifts();
    _resetOrderRoomOperations();
    _stopOrderRealtime();
    currentUser = null;
    _clearUnreadMessages();
    _playerProfile = null;
    _favoriteGameOptions = null;
    _demoAvatarBytes = null;
    _playerWallet = null;
    _walletRequest = null;
    identityBound = false;
    realNameVerified = false;
    companionApplicationStatus = CompanionApplicationStatus.notApplied;
    workspace = UserWorkspace.player;
    balance = 0;
    _orders = const [];
    ordersLoading = false;
    ordersError = null;
    activeVoiceRoom = null;
    activeOrderRoom = null;
    voicePhase = 'idle';
    voiceStatusLabel = '';
    voiceConnectedAt = null;
    remoteRtcUserIds = const {};
    speakingRtcUserIds = const {};
    localRtcUserId = null;
    activeChatVoiceCompanion = null;
    chatCallsByRoom.clear();
    incomingVoiceCalls.clear();
    chatVoiceRooms.clear();
    chatVoiceNotices.clear();
    chatBusyByRoom.clear();
    _terminationGate.clear();
    _timedOutCallIds.clear();
  }

  Future<void> signOut() async {
    demoCompanionChats.clear();
    if (!isLive) {
      _playerProfile = null;
      _demoAvatarBytes = null;
      _demoConversations = List.of(MockData.demoConversations);
      _demoRoomMessages
        ..clear()
        ..addAll(MockData.buildDemoConversationMessages());
    }
    if (isLive && _container != null) {
      try {
        await _container.auth.logout();
      } on ApiError {
        await _container.auth.clearSession();
      }
      _clearAccount();
      notifyListeners();
      return;
    }
    identityBound = false;
    realNameVerified = false;
    workspace = UserWorkspace.player;
    notifyListeners();
  }

  Future<RealnameSummary> refreshRealname() =>
      _updateRealname(() => _container!.account.realname());

  Future<RealnameSummary> submitRealname(
    String name,
    String idCard, {
    required bool retry,
  }) => _updateRealname(
    () => _container!.account.submitRealname(
      name: name,
      idCard: idCard,
      retry: retry,
    ),
  );

  int _realnameRequest = 0;
  Future<RealnameSummary> _updateRealname(
    Future<RealnameSummary> Function() request,
  ) async {
    final owner = noticeSession;
    const expired = ApiError(
      '登录状态已变化，请重新进入认证页面',
      kind: ApiErrorKind.unauthorized,
    );
    if (owner == null) throw expired;
    final sequence = ++_realnameRequest;
    final summary = await request();
    if (noticeSession != owner) throw expired;
    if (sequence == _realnameRequest && realNameVerified != summary.verified) {
      realNameVerified = summary.verified;
      notifyListeners();
    }
    return summary;
  }

  void bindIdentity() {
    if (isLive) return;
    identityBound = true;
    realNameVerified = true;
    notifyListeners();
  }

  Future<void> loadOrders({bool silent = false}) async {
    if (!isLive || _container == null || !authenticated) return;
    if (!silent) {
      ordersLoading = true;
      ordersError = null;
      notifyListeners();
    }
    final owner = noticeSession;
    try {
      final orders = await _container.orders.list();
      if (owner != noticeSession) return;
      final cached = {for (final order in _orders) order.id: order};
      _orders = [
        for (final incoming in orders)
          if (cached[incoming.id] case final current?
              when incoming.isOlderThan(current))
            current
          else
            incoming,
      ];
      ordersError = null;
    } on ApiError catch (error) {
      if (owner != noticeSession) return;
      if (error.isUnauthorized) {
        await _container.auth.clearSession();
        _clearAccount();
        notifyListeners();
      } else if (!silent) {
        ordersError = error.message;
      }
    } catch (_) {
      if (owner == noticeSession && !silent) ordersError = '网络异常，请检查您的网络';
    } finally {
      if (owner == noticeSession && !_disposed) {
        if (!silent) ordersLoading = false;
        notifyListeners();
      }
    }
  }

  Future<ClubOrder> refreshOrder(String id) async {
    if (!isLive || _container == null) {
      return orderById(id) ??
          (throw const ApiError('订单不存在', kind: ApiErrorKind.business));
    }
    final owner = currentUser;
    final generation = sessionGeneration;
    final order = await _container.orders.get(id);
    if (_disposed || owner != currentUser || generation != sessionGeneration) {
      throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
    }
    _upsertOrder(order);
    notifyListeners();
    return orderById(id) ?? order;
  }

  Future<ClubOrder> requestOrderStart(ClubOrder order) async {
    final current = activeVoiceRoomOrder;
    if (_container == null ||
        current?.id != order.id ||
        !canRequestVoiceRoomStart) {
      throw const ApiError('当前订单暂不能通知开始服务，请刷新后重试', kind: ApiErrorKind.business);
    }
    if (orderBusy) {
      throw const ApiError('订单正在处理中，请稍候', kind: ApiErrorKind.business);
    }
    final generation = sessionGeneration;
    final roomId = activeVoiceRoom?.roomId;
    orderBusy = true;
    notifyListeners();
    try {
      final updated = await _container.orders.requestStart(current!);
      if (_disposed || generation != sessionGeneration) return updated;
      _upsertOrder(updated);
      notifyListeners();
      if (activeVoiceRoom?.orderId == order.id &&
          activeVoiceRoom?.roomId == roomId) {
        await _syncActiveOrderRoom();
      }
      return orderById(order.id) ?? updated;
    } on ApiError {
      // Recover stale versions or state changes completed on another device.
      if (!_disposed && generation == sessionGeneration) {
        try {
          await refreshOrder(order.id);
          if (activeVoiceRoom?.orderId == order.id &&
              activeVoiceRoom?.roomId == roomId) {
            await _syncActiveOrderRoom();
          }
        } catch (_) {}
      }
      rethrow;
    } finally {
      if (!_disposed && generation == sessionGeneration) {
        orderBusy = false;
        notifyListeners();
      }
    }
  }

  Future<ClubOrder> cancelOrderStartRequest(ClubOrder order) async {
    final current = activeVoiceRoomOrder;
    if (_container == null ||
        current?.id != order.id ||
        !canCancelVoiceRoomStartRequest) {
      throw const ApiError('当前暂不能取消开始通知，请刷新后重试', kind: ApiErrorKind.business);
    }
    if (orderBusy) {
      throw const ApiError('订单正在处理中，请稍候', kind: ApiErrorKind.business);
    }
    final generation = sessionGeneration;
    final roomId = activeVoiceRoom?.roomId;
    orderBusy = true;
    notifyListeners();
    try {
      final updated = await _container.orders.cancelStartRequest(current!);
      if (_disposed || generation != sessionGeneration) return updated;
      _upsertOrder(updated);
      notifyListeners();
      if (activeVoiceRoom?.orderId == order.id &&
          activeVoiceRoom?.roomId == roomId) {
        await _syncActiveOrderRoom();
      }
      return orderById(order.id) ?? updated;
    } on ApiError {
      if (!_disposed && generation == sessionGeneration) {
        try {
          await refreshOrder(order.id);
          if (activeVoiceRoom?.orderId == order.id &&
              activeVoiceRoom?.roomId == roomId) {
            await _syncActiveOrderRoom();
          }
        } catch (_) {}
      }
      rethrow;
    } finally {
      if (!_disposed && generation == sessionGeneration) {
        orderBusy = false;
        notifyListeners();
      }
    }
  }

  Future<AuditionDetail> loadAudition(String orderId) async =>
      _container!.orders.audition(orderId);

  Future<AuditionQuote> quoteAudition(
    ClubOrder order,
    String candidateId, [
    List<String>? team,
  ]) async => _container!.orders.quoteAudition(order, candidateId, team);

  Future<ClubOrder> payAudition(
    ClubOrder order,
    AuditionQuote quote, {
    required String requestNo,
  }) async {
    final paid = await _container!.orders.payAudition(
      order,
      quote,
      requestNo: requestNo,
    );
    _upsertOrder(paid);
    if (activeVoiceRoom?.orderId == order.id) endVoiceRoom();
    await _refreshWalletQuietly();
    notifyListeners();
    return paid;
  }

  bool isAuditionRoomClosed(String roomId) =>
      _terminationGate.isRoomTerminated(roomId);

  Future<void> refreshAuditionRoom(
    String roomId, {
    required int roomVersion,
    bool manual = false,
  }) async {
    final room = activeOrderRoom;
    if (room == null || room.id != roomId) return;
    final realtimeReady =
        _joinedChatRoomId == _activeChatRoomId &&
        _activeChatRoomId.isNotEmpty &&
        chatSocket?.status == RealtimeSocketStatus.open;
    if (manual ||
        roomVersion > room.version ||
        (roomVersion == 0 && !realtimeReady)) {
      await _syncActiveOrderRoom();
    }
    if (activeOrderRoom?.id != roomId) return;
    _joinActiveChatSocket();
    if (manual || !realtimeReady) await _loadRoomMessages();
  }

  bool get auditionMicBusy => _auditionMicBusy;
  bool get hasUnconfirmedAuditionMic => _unconfirmedAuditionMic != null;

  Future<void> setAuditionOnMic(String roomId, String userId, bool onMic) {
    final room = activeOrderRoom;
    if (room == null || room.id != roomId || _unconfirmedAuditionMic != null) {
      throw const ApiError('请先核对当前试音名单', kind: ApiErrorKind.business);
    }
    return _changeAuditionMic((
      room: room,
      userId: userId,
      onMic: onMic,
      requestNo: const Uuid().v4(),
    ), reconcile: false);
  }

  Future<void> reconcileAuditionMic(String roomId) async {
    final command = _unconfirmedAuditionMic;
    if (command == null || command.room.id != roomId) return;
    await _changeAuditionMic(command, reconcile: true);
  }

  Future<void> _changeAuditionMic(
    ({OrderRoomSnapshot room, String userId, bool onMic, String requestNo})
    command, {
    required bool reconcile,
  }) async {
    final repository = rooms;
    final roomId = command.room.id;
    final epoch = _orderRoomEpoch;
    final generation = sessionGeneration;
    bool current() =>
        epoch == _orderRoomEpoch &&
        generation == sessionGeneration &&
        activeOrderRoom?.id == roomId;

    if (repository == null || !current() || _auditionMicBusy) return;
    _auditionMicBusy = true;
    notifyListeners();
    try {
      if (reconcile) {
        final room = await repository.get(roomId);
        if (!current()) return;
        if (room.id != roomId || room.version < command.room.version) {
          throw const ApiError('试音名单尚未同步，请重试', kind: ApiErrorKind.protocol);
        }
        _applyActiveOrderRoomSnapshot(room);
        if (!current()) return;
        if (activeOrderRoom!.version > command.room.version ||
            !activeOrderRoom!.canControlAuditionMic) {
          _unconfirmedAuditionMic = null;
          return;
        }
      }
      final room = activeOrderRoom!;
      final member = room.members
          .where((item) => item.userId == command.userId && item.userType == 2)
          .firstOrNull;
      if (!isVoiceOnline ||
          member == null ||
          !room.canChangeAuditionMic(member) ||
          room.isOnAuditionMic(member) == command.onMic) {
        throw const ApiError('当前麦位不可操作，请查看试音状态', kind: ApiErrorKind.business);
      }
      try {
        final update = await repository.setAuditionOnMic(
          command.room,
          command.userId,
          command.onMic,
          requestNo: command.requestNo,
        );
        if (!current()) return;
        _unconfirmedAuditionMic = null;
        _applyActiveOrderRoomSnapshot(update);
      } on ApiError catch (error) {
        if (!current()) return;
        if (error.kind == ApiErrorKind.network ||
            error.kind == ApiErrorKind.timeout ||
            error.kind == ApiErrorKind.protocol ||
            (error.status ?? 0) >= 500) {
          _unconfirmedAuditionMic = command;
          throw const ApiError('暂未确认麦位操作结果，请核对麦位', kind: ApiErrorKind.business);
        }
        _unconfirmedAuditionMic = null;
        await _syncActiveOrderRoom();
        rethrow;
      }
    } finally {
      if (current()) {
        _auditionMicBusy = false;
        notifyListeners();
      }
    }
  }

  Future<CustomPolicy> customOrderPolicy() => _container!.orders.customPolicy();
  String? get pendingProductName => _container?.orders.pendingProductName;
  bool get hasPendingCreate => _container?.orders.hasPendingCreate ?? false;
  Future<ClubOrder> retryPendingCreate() async {
    final owner = currentUser;
    final order = await _container!.orders.retryPendingCreate();
    if (owner != currentUser) {
      throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
    }
    _upsertOrder(order);
    notifyListeners();
    return order;
  }

  Future<ClubOrder> createOrder(CreateOrderCommand command) async {
    if (!isLive || _container == null) {
      throw const ApiError('当前为本地演示，不会创建真实订单', kind: ApiErrorKind.business);
    }
    if (command.people.any(isOwnCompanion)) {
      throw const ApiError('不能预约自己的陪玩身份', kind: ApiErrorKind.business);
    }
    final owner = currentUser;
    orderBusy = true;
    notifyListeners();
    try {
      final created = await _container.orders.create(command);
      if (owner != currentUser) {
        throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
      }
      _upsertOrder(created);
      return created;
    } finally {
      orderBusy = false;
      notifyListeners();
    }
  }

  Future<ClubOrder> confirmAndPay(ClubOrder order, {String? requestNo}) async {
    if (!isLive || _container == null) {
      final ok = pay(order.id, order.amount);
      if (!ok) {
        throw const ApiError('当前钻石不足以完成支付，请先充值', kind: ApiErrorKind.business);
      }
      return order;
    }
    orderBusy = true;
    notifyListeners();
    try {
      final paid = await _container.orders.confirmAndPay(
        order,
        requestNo: requestNo,
      );
      _upsertOrder(paid);
      await _refreshWalletQuietly();
      return paid;
    } finally {
      orderBusy = false;
      notifyListeners();
    }
  }

  Future<ClubOrder> cancelRemoteOrder(ClubOrder order) async {
    if (!isLive || _container == null) {
      throw const ApiError('本地演示不支持取消订单', kind: ApiErrorKind.business);
    }
    orderBusy = true;
    notifyListeners();
    try {
      final next = await _container.orders.cancel(order);
      _upsertOrder(next);
      await _refreshWalletQuietly();
      return next;
    } finally {
      orderBusy = false;
      notifyListeners();
    }
  }

  Future<ClubOrder> rematchRemoteOrder(
    ClubOrder order, {
    String? removeCandidateId,
  }) async {
    if (!isLive || _container == null) {
      throw const ApiError('本地演示不支持重新匹配', kind: ApiErrorKind.business);
    }
    orderBusy = true;
    notifyListeners();
    try {
      final next = await _container.orders.rematch(
        order,
        removeCandidateId: removeCandidateId,
      );
      _upsertOrder(next);
      return next;
    } finally {
      orderBusy = false;
      notifyListeners();
    }
  }

  bool canEndOrderService(ClubOrder order) =>
      isLive &&
      currentUser != null &&
      order.customerUserId == currentUser!.id &&
      order.canEndService;

  Future<ReviewOptions> loadEndServiceOptions(
    ClubOrder order, {
    bool ending = true,
  }) async {
    final owner = noticeSession;
    if (owner == null ||
        (ending
            ? !canEndOrderService(order)
            : order.customerUserId != currentUser?.id || !order.canReview)) {
      throw const ApiError('当前订单不能确认服务完成', kind: ApiErrorKind.business);
    }
    final options = await _container!.orders.reviewOptions(order.id);
    if (owner != noticeSession) {
      throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
    }
    if (!options.reviewable || options.endServiceOnSubmit != ending) {
      await refreshOrder(order.id);
      throw const ApiError('订单状态已更新，请查看订单详情', kind: ApiErrorKind.business);
    }
    if (options.orderVersion <= 0 ||
        options.members.any(
          (member) => member.id.isEmpty || member.version <= 0,
        ) ||
        (order.contractVersion >= 2 &&
            options.members.length != order.memberCount)) {
      throw const ApiError('履约信息不完整，请刷新后重试', kind: ApiErrorKind.protocol);
    }
    return options;
  }

  Future<ClubOrder> endOrderService(
    ClubOrder order,
    ReviewOptions options,
    Map<String, OrderReview> reviews, {
    bool ending = true,
  }) async {
    final owner = noticeSession;
    if (owner == null ||
        (ending
            ? !canEndOrderService(order)
            : order.customerUserId != currentUser?.id || !order.canReview)) {
      throw const ApiError('当前订单不能确认服务完成', kind: ApiErrorKind.business);
    }
    final updated = await _container!.orders.endAndReview(
      order,
      options,
      reviews,
      ending: ending,
    );
    if (owner != noticeSession) {
      throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
    }
    if (!updated.reviewSubmitted) {
      throw const ApiError('未收到确认结果，请重试', kind: ApiErrorKind.protocol);
    }
    _upsertOrder(updated);
    notifyListeners();
    if (activeVoiceRoom?.orderId == order.id) unawaited(_loadRoomMessages());
    return orderById(order.id) ?? updated;
  }

  Future<ClubOrder> _playerMutation(
    ClubOrder order,
    Future<ClubOrder> Function(OrderRepository) write,
  ) async {
    final owner = noticeSession;
    if (owner == null || order.customerUserId != currentUser?.id || orderBusy) {
      throw const ApiError('当前不能操作该订单', kind: ApiErrorKind.business);
    }
    orderBusy = true;
    notifyListeners();
    try {
      final next = await write(_container!.orders);
      if (noticeSession != owner || next.id != order.id) {
        throw const ApiError('订单或账号已变化', kind: ApiErrorKind.protocol);
      }
      _upsertOrder(next);
      return next;
    } finally {
      if (owner == noticeSession) {
        orderBusy = false;
        notifyListeners();
      }
    }
  }

  Future<ClubOrder> changeServiceState(ClubOrder order, String action) =>
      _playerMutation(order, (repo) => repo.playerAction(order, action));
  Future<Map<String, dynamic>> afterSaleDetail(String id) =>
      _container!.orders.afterSaleDetail(id);
  Future<String> uploadAfterSaleImage(ChatPickedImage image) =>
      _container!.orders.uploadAfterSaleImage(image);
  Future<ClubOrder> cancelPlayerAfterSale(ClubOrder order, String caseId) =>
      _playerMutation(order, (repo) => repo.cancelAfterSale(order, caseId));

  Future<ClubOrder> submitRemoteAfterSale(
    ClubOrder order, {
    required String reasonCode,
    required String remark,
    List<String> evidenceIds = const [],
  }) => _playerMutation(
    order,
    (repo) => repo.submitAfterSale(
      order,
      AfterSaleSubmitCommand(
        reasonCode: reasonCode,
        remark: remark,
        evidenceIds: evidenceIds,
      ),
    ),
  );

  Future<WalletSummary> readPlayerWallet({bool refresh = false}) {
    final pending = _walletRequest;
    if (pending != null) return pending;
    final cached = _playerWallet;
    if (!refresh && cached != null) return Future.value(cached);
    final owner = currentUser;
    final generation = sessionGeneration;
    _requireProfileOwner(owner);
    return _walletRequest = _container!.wallet
        .summary()
        .then((summary) {
          _requireProfileOwner(owner);
          if (generation != sessionGeneration) {
            throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
          }
          _playerWallet = summary;
          balance = summary.availableBalance;
          if (summary.fundName.isNotEmpty) {
            playerCurrencyName = summary.fundName;
          }
          notifyListeners();
          return summary;
        })
        .whenComplete(() {
          if (currentUser == owner) _walletRequest = null;
        });
  }

  Future<WalletSummary> refreshWalletAfterRecharge() async {
    final owner = currentUser;
    final generation = sessionGeneration;
    try {
      await _walletRequest;
    } on ApiError {
      // This request may have started before the payment settled.
    }
    _requireProfileOwner(owner);
    if (generation != sessionGeneration) {
      throw const ApiError('登录状态已变化', kind: ApiErrorKind.unauthorized);
    }
    return readPlayerWallet(refresh: true);
  }

  Future<void> _refreshWalletQuietly() async {
    if (currentUser == null || _container == null) return;
    try {
      await readPlayerWallet(refresh: true);
    } on ApiError {
      // 余额刷新失败不影响订单动作结果。
    }
  }

  void _upsertOrder(ClubOrder order) {
    final next = [..._orders];
    final index = next.indexWhere((item) => item.id == order.id);
    if (index >= 0) {
      final current = next[index];
      if (order.isOlderThan(current)) return;
      next[index] = order;
    } else {
      next.insert(0, order);
    }
    _orders = next;
  }

  @override
  void dispose() {
    _disposed = true;
    _speakers.dispose();
    appleRecharge?.dispose();
    _clearUnreadMessages();
    unawaited(_conversationUpdateController.close());
    _presenceHeartbeat?.cancel();
    unawaited(_voiceEngineSub?.cancel());
    _voiceEngineSub = null;
    unawaited(_disconnectOrderVoice());
    _resetOrderRoomOperations();
    _stopOrderRealtime();
    _terminationGate.clear();
    _container?.voice.dispose();
    _container?.realtime.dispose();
    super.dispose();
  }

  Companion get _currentCompanion => companions.firstWhere(
    (item) => item.name == companionNickname,
    orElse: () =>
        companions.isNotEmpty ? companions.first : MockData.companions.first,
  );

  Companion _companionForInterview(CompanionWorkOrder order) {
    final companionId = order.companionId;
    if (companionId == null) return _currentCompanion;
    return companions.firstWhere(
      (item) => item.id == companionId,
      orElse: () => _currentCompanion,
    );
  }

  void _startOrderVoice({
    required String orderNumber,
    required String playerName,
    required Companion companion,
    required String appointmentLabel,
  }) {
    activeVoiceRoom = VoiceRoomSession(
      id: 'voice-order-$orderNumber',
      kind: VoiceRoomKind.order,
      playerName: playerName,
      companionId: companion.id,
      companionName: companion.name,
      companionAvatarAsset: companion.avatarAsset,
      startedAt: DateTime.now(),
      companionJoined: true,
      orderNumber: orderNumber,
      appointmentLabel: appointmentLabel,
    );
    voiceRoomMinimized = false;
    voiceMicrophoneMuted = false;
    voiceSpeakerEnabled = true;
    notifyListeners();
  }
}

class ClubScope extends InheritedNotifier<ClubState> {
  const ClubScope({
    super.key,
    required ClubState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static ClubState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ClubScope>();
    assert(scope != null, 'ClubScope is missing above this context');
    return scope!.notifier!;
  }

  static ClubState? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ClubScope>()?.notifier;
  }
}
