import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../features/chat/conversation_presentation.dart';
import '../../features/orders/room_models.dart';
import '../../features/orders/room_repository.dart';
import '../../screens/room_text_chat_screen.dart';
import '../origin_ui.dart';
import '../twitch_discovery_ui.dart';
import 'conversation_list_tile.dart';

enum ConversationFilter {
  all('全部'),
  privateChat('私聊'),
  groupChat('群聊');

  const ConversationFilter(this.label);
  final String label;
}

/// 消息中心「对话消息」面板：支持私聊 / 群聊筛选、关键词检索历史会话与群组、
/// 分页加载更多、实时消息上浮与未读角标同步。
class ConversationListPane extends StatefulWidget {
  const ConversationListPane({
    super.key,
    required this.state,
    required this.session,
  });

  final ClubState state;
  final NoticeSession? session;

  @override
  State<ConversationListPane> createState() => _ConversationListPaneState();
}

class _ConversationListPaneState extends State<ConversationListPane> {
  final TextEditingController _searchController = TextEditingController();
  ConversationFilter _filter = ConversationFilter.all;
  String _committedKeyword = '';
  List<OrderRoomSnapshot> _rooms = const [];
  Timer? _searchDebounce;
  Timer? _realtimeRefreshTimer;
  StreamSubscription<ConversationRealtimePatch>? _updateSub;

  int _queryId = 0;
  int _pageNo = 0;
  int _groupOrderPageNo = 0;
  int _groupAuditionPageNo = 0;
  bool _hasMore = false;
  bool _hasMoreGroupOrder = false;
  bool _hasMoreGroupAudition = false;
  bool _loading = false;
  ({String message, bool more})? _loadError;

  ClubState get _state => widget.state;
  bool get _sameSession =>
      mounted && (!_state.isLive || widget.session == _state.noticeSession);

  @override
  void initState() {
    super.initState();
    _updateSub = _state.conversationUpdates.listen(_handleRealtimePatch);
    if (_state.isLive) {
      unawaited(Future.microtask(() {
        if (mounted) return _refresh();
      }));
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _realtimeRefreshTimer?.cancel();
    _updateSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() =>
      Future.wait([_loadPage(), _state.refreshChatUnreadSummary(invalidated: true)]);

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _commitKeyword('');
      return;
    }
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _commitKeyword(trimmed);
    });
  }

  void _commitKeyword(String keyword) {
    if (_committedKeyword == keyword) {
      if (mounted) setState(() {});
      return;
    }
    setState(() {
      _committedKeyword = keyword;
      _rooms = const [];
      _pageNo = 0;
      _groupOrderPageNo = 0;
      _groupAuditionPageNo = 0;
      _hasMore = false;
      _hasMoreGroupOrder = false;
      _hasMoreGroupAudition = false;
      _loadError = null;
    });
    if (_state.isLive) unawaited(_loadPage());
  }

  void _selectFilter(ConversationFilter filter) {
    if (_filter == filter) return;
    setState(() {
      _filter = filter;
      _rooms = const [];
      _pageNo = 0;
      _groupOrderPageNo = 0;
      _groupAuditionPageNo = 0;
      _hasMore = false;
      _hasMoreGroupOrder = false;
      _hasMoreGroupAudition = false;
      _loadError = null;
    });
    if (_state.isLive) unawaited(_loadPage());
  }

  bool _matchesActiveFilter(OrderRoomSnapshot room) {
    if (room.isRetiredAfterSale) return false;
    return switch (_filter) {
      ConversationFilter.all => true,
      ConversationFilter.privateChat => room.isPrivateConversation,
      ConversationFilter.groupChat => room.isGroupConversation,
    };
  }

  Future<void> _loadPage({bool more = false}) async {
    if (!_sameSession || (more && (_loading || !_hasMore))) return;
    final queryId = ++_queryId;
    final keyword = _committedKeyword;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      if (_filter == ConversationFilter.groupChat) {
        await _loadGroupPage(queryId: queryId, keyword: keyword, more: more);
      } else {
        final nextPage = more ? _pageNo + 1 : 1;
        final roomCategory = _filter == ConversationFilter.privateChat
            ? 'ONE_ON_ONE'
            : null;
        final page = await _state.rooms!.page(
          pageNo: nextPage,
          pageSize: RoomRepository.conversationPageSize,
          roomCategory: roomCategory,
          keyword: keyword.isEmpty ? null : keyword,
        );
        if (!_sameSession || _queryId != queryId) return;
        for (final room in page.list) {
          _state.registerConversationRoomMapping(room);
        }
        final merged = _mergeRoomLists(more ? _rooms : const [], page.list);
        setState(() {
          _rooms = merged;
          _pageNo = nextPage;
          _hasMore =
              page.list.isNotEmpty &&
              nextPage * RoomRepository.conversationPageSize < page.total;
          _loading = false;
        });
      }
    } catch (failure) {
      if (!_sameSession || _queryId != queryId) return;
      setState(() {
        _loadError = (
          message: failure is ApiError ? failure.message : '会话加载失败',
          more: more,
        );
        _loading = false;
      });
    }
  }

  Future<void> _loadGroupPage({
    required int queryId,
    required String keyword,
    required bool more,
  }) async {
    final fetchOrder = !more || _hasMoreGroupOrder;
    final fetchAudition = !more || _hasMoreGroupAudition;
    final nextOrderPage = more ? _groupOrderPageNo + 1 : 1;
    final nextAuditionPage = more ? _groupAuditionPageNo + 1 : 1;

    final futures = <Future<({String bucket, PageResult<OrderRoomSnapshot> page})>>[
      if (fetchOrder)
        _state.rooms!
            .page(
              pageNo: nextOrderPage,
              pageSize: RoomRepository.conversationPageSize,
              roomCategory: 'ORDER_FULFILLMENT',
              keyword: keyword.isEmpty ? null : keyword,
            )
            .then((page) => (bucket: 'ORDER', page: page)),
      if (fetchAudition)
        _state.rooms!
            .page(
              pageNo: nextAuditionPage,
              pageSize: RoomRepository.conversationPageSize,
              roomCategory: 'FIND_PLAYMATE',
              keyword: keyword.isEmpty ? null : keyword,
            )
            .then((page) => (bucket: 'AUDITION', page: page)),
    ];

    final results = await Future.wait(futures);
    if (!_sameSession || _queryId != queryId) return;

    var orderPageNo = _groupOrderPageNo;
    var auditionPageNo = _groupAuditionPageNo;
    var hasMoreOrder = _hasMoreGroupOrder;
    var hasMoreAudition = _hasMoreGroupAudition;
    final incoming = <OrderRoomSnapshot>[];

    for (final result in results) {
      for (final room in result.page.list) {
        _state.registerConversationRoomMapping(room);
      }
      incoming.addAll(result.page.list);
      final bucketHasMore =
          result.page.list.isNotEmpty &&
          (result.bucket == 'ORDER' ? nextOrderPage : nextAuditionPage) *
                  RoomRepository.conversationPageSize <
              result.page.total;
      if (result.bucket == 'ORDER') {
        orderPageNo = nextOrderPage;
        hasMoreOrder = bucketHasMore;
      } else {
        auditionPageNo = nextAuditionPage;
        hasMoreAudition = bucketHasMore;
      }
    }

    final merged = sortRoomsByLastCommunication(
      _mergeRoomLists(more ? _rooms : const [], incoming),
    );
    setState(() {
      _rooms = merged;
      _groupOrderPageNo = orderPageNo;
      _groupAuditionPageNo = auditionPageNo;
      _hasMoreGroupOrder = hasMoreOrder;
      _hasMoreGroupAudition = hasMoreAudition;
      _hasMore = hasMoreOrder || hasMoreAudition;
      _loading = false;
    });
  }

  List<OrderRoomSnapshot> _mergeRoomLists(
    List<OrderRoomSnapshot> current,
    List<OrderRoomSnapshot> incoming,
  ) {
    final byId = <String, OrderRoomSnapshot>{
      for (final room in current) room.id: room,
    };
    for (final room in incoming) {
      if (room.id.isNotEmpty && !room.isRetiredAfterSale) {
        byId[room.id] = room;
      }
    }
    return byId.values.toList();
  }

  void _handleRealtimePatch(ConversationRealtimePatch patch) {
    if (!_sameSession || !_state.isLive) return;
    if (patch.needsFullRefresh) {
      _realtimeRefreshTimer?.cancel();
      _realtimeRefreshTimer = Timer(const Duration(milliseconds: 250), () {
        if (_sameSession && !_loading) unawaited(_loadPage());
      });
      return;
    }
    final index = _rooms.indexWhere(
      (room) =>
          (patch.roomId.isNotEmpty && room.id == patch.roomId) ||
          (patch.chatRoomId.isNotEmpty && room.chatRoomId == patch.chatRoomId),
    );
    if (index >= 0) {
      final existing = _rooms[index];
      if (existing.messageVisibilityVersion == 1 &&
          patch.voiceRoomVersion != null &&
          patch.voiceRoomVersion != existing.version) {
        return;
      }
      final nextUnread = patch.closed
          ? 0
          : (patch.unreadCount ?? existing.unreadCount);
      final nextTime = patch.lastCommunicationTime ?? existing.lastCommunicationTime;
      final nextPreview = patch.lastMessagePreview ?? existing.lastMessagePreview;
      final updated = existing.copyWith(
        status: patch.closed ? 'CLOSED' : existing.status,
        unreadCount: nextUnread,
        lastCommunicationTime: nextTime,
        lastMessagePreview: nextPreview,
      );
      final list = [..._rooms]..[index] = updated;
      final shouldSort =
          patch.lastCommunicationTime != null &&
          patch.lastCommunicationTime != existing.lastCommunicationTime;
      setState(() {
        _rooms = shouldSort ? sortRoomsByLastCommunication(list) : list;
      });
      return;
    }

    if (!patch.closed &&
        patch.roomId.isNotEmpty &&
        _committedKeyword.isEmpty &&
        !_loading) {
      unawaited(_fetchUnknownRoom(patch.roomId));
    }
  }

  Future<void> _fetchUnknownRoom(String targetRoomId) async {
    try {
      final detail = await _state.rooms!.get(targetRoomId);
      if (!_sameSession || !_matchesActiveFilter(detail)) return;
      _state.registerConversationRoomMapping(detail);
      setState(() {
        _rooms = sortRoomsByLastCommunication(
          _mergeRoomLists(_rooms, [detail]),
        );
      });
    } catch (_) {
      // 忽略单房补拉失败，用户下拉刷新可恢复完整列表。
    }
  }

  Future<void> _openConversation(OrderRoomSnapshot room) async {
    await openChatVoiceRoom(
      context,
      _state,
      roomId: room.id,
      support: room.isSupportRoom,
      initialRoom: room,
    );
    if (_sameSession && _state.isLive) {
      unawaited(_state.refreshChatUnreadSummary(invalidated: true));
    }
  }

  List<OrderRoomSnapshot> _demoVisibleRooms() {
    final userId = _state.currentUser?.id ?? '2608';
    final keyword = _committedKeyword.toLowerCase();
    final filtered = _state.demoConversations.where((room) {
      if (!_matchesActiveFilter(room)) return false;
      if (keyword.isEmpty) return true;
      final title = conversationDisplayTitle(room, userId).toLowerCase();
      final preview = conversationMessagePreview(
        room.lastMessagePreview,
      ).toLowerCase();
      final memberMatch = room.members.any(
        (m) => m.name.toLowerCase().contains(keyword),
      );
      return title.contains(keyword) ||
          room.name.toLowerCase().contains(keyword) ||
          room.orderNo.toLowerCase().contains(keyword) ||
          preview.contains(keyword) ||
          memberMatch;
    }).toList();
    return sortRoomsByLastCommunication(filtered);
  }

  @override
  Widget build(BuildContext context) {
    final isLive = _state.isLive;
    final visibleRooms = isLive ? _rooms : _demoVisibleRooms();
    final currentUserId = _state.currentUser?.id ?? (isLive ? '' : '2608');
    final unreadByRoomId = _state.chatUnreadByRoomId;
    final activeVoiceRoomId = _state.isVoiceOnline
        ? _state.activeVoiceRoom?.roomId
        : null;

    final list = ListView.builder(
      key: const Key('conversation-list-view'),
      padding: pagePadding,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: visibleRooms.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) return _buildHeader();
        if (index == visibleRooms.length + 1) {
          return _buildFooter(visibleRooms.length);
        }
        final room = visibleRooms[index - 1];
        final unread = room.isHistoryOnly
            ? 0
            : (unreadByRoomId[room.id] ?? room.unreadCount);
        return ConversationListTile(
          room: room,
          currentUserId: currentUserId,
          unreadCount: unread,
          voiceActive: activeVoiceRoomId == room.id,
          onTap: () => _openConversation(room),
        );
      },
    );

    return isLive ? RefreshIndicator(onRefresh: _refresh, child: list) : list;
  }

  Widget _buildHeader() {
    final hasText = _searchController.text.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('conversation-search-input'),
          controller: _searchController,
          maxLength: 80,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          onSubmitted: (value) {
            _searchDebounce?.cancel();
            _commitKeyword(value.trim());
          },
          style: const TextStyle(color: OriginColors.text, fontSize: 14),
          decoration: InputDecoration(
            counterText: '',
            isDense: true,
            hintText: '搜索私聊、群组、历史会话或订单号',
            hintStyle: const TextStyle(
              color: OriginColors.muted,
              fontSize: 13,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 19,
              color: OriginColors.muted,
            ),
            suffixIcon: hasText
                ? IconButton(
                    key: const Key('conversation-search-clear'),
                    tooltip: '清空搜索',
                    onPressed: () {
                      _searchController.clear();
                      _searchDebounce?.cancel();
                      _commitKeyword('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 17),
                  )
                : null,
            filled: true,
            fillColor: OriginColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: TwitchDiscoveryColors.pillBorder,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: TwitchDiscoveryColors.pillBorder,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: OriginColors.accent,
                width: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 11),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in ConversationFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TwitchCategoryPill(
                    key: Key('conversation-filter-${filter.name}'),
                    label: filter.label,
                    selected: _filter == filter,
                    selectedColor: OriginColors.signal,
                    selectedTextColor: OriginColors.ink,
                    onTap: () => _selectFilter(filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildFooter(int count) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError case final error?) {
      return TwitchEmptyState(
        icon: Icons.error_outline_rounded,
        title: error.more ? '加载更多会话失败' : '会话加载失败',
        subtitle: error.message == '会话加载失败' ? null : error.message,
        actionLabel: '重试',
        onAction: error.more ? () => _loadPage(more: true) : _refresh,
      );
    }
    if (count == 0) {
      final hasKeyword = _committedKeyword.isNotEmpty;
      return TwitchEmptyState(
        icon: hasKeyword
            ? Icons.manage_search_rounded
            : _filter == ConversationFilter.groupChat
            ? Icons.groups_outlined
            : Icons.chat_bubble_outline_rounded,
        title: hasKeyword
            ? '未找到匹配的会话'
            : switch (_filter) {
                ConversationFilter.all => '暂无对话消息',
                ConversationFilter.privateChat => '暂无私聊会话',
                ConversationFilter.groupChat => '暂无群聊会话',
              },
        subtitle: hasKeyword
            ? '可以尝试搜索昵称、群名或订单编号'
            : '和陪玩、客服或订单队友的私聊与群聊记录都会显示在这里',
      );
    }
    if (_hasMore) {
      return Center(
        child: TextButton(
          key: const Key('conversation-load-more'),
          onPressed: () => _loadPage(more: true),
          child: const Text('加载更多'),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
