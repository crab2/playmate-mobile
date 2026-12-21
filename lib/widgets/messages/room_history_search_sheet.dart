import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_error.dart';
import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../features/chat/conversation_presentation.dart';
import '../../features/orders/room_models.dart';
import '../../features/orders/room_repository.dart';
import '../chat/chat_message_content.dart';
import '../twitch_discovery_ui.dart';

/// 房间历史记录搜索弹层：使用服务端授权搜索接口（离线演示模式本地检索），
/// 严格遵守 `roomAccessMode == 2` 与 `messageVisibleRanges`，只读不标已读。
Future<void> showRoomHistorySearchSheet(
  BuildContext context, {
  required ClubState state,
  required OrderRoomSnapshot room,
  required String roomTitle,
  List<RoomChatMessage> demoFallbackMessages = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _RoomHistorySearchSheet(
      state: state,
      room: room,
      roomTitle: roomTitle,
      demoFallbackMessages: demoFallbackMessages,
    ),
  );
}

enum _HistoryTypeFilter {
  all('全部', null),
  media('图片与视频', [4, 6]),
  file('文件', [5]);

  const _HistoryTypeFilter(this.label, this.messageTypes);
  final String label;
  final List<int>? messageTypes;
}

class _RoomHistorySearchSheet extends StatefulWidget {
  const _RoomHistorySearchSheet({
    required this.state,
    required this.room,
    required this.roomTitle,
    required this.demoFallbackMessages,
  });

  final ClubState state;
  final OrderRoomSnapshot room;
  final String roomTitle;
  final List<RoomChatMessage> demoFallbackMessages;

  @override
  State<_RoomHistorySearchSheet> createState() =>
      _RoomHistorySearchSheetState();
}

class _RoomHistorySearchSheetState extends State<_RoomHistorySearchSheet> {
  final TextEditingController _controller = TextEditingController();
  late final NoticeSession? _ownerSession = widget.state.noticeSession;
  _HistoryTypeFilter _typeFilter = _HistoryTypeFilter.all;
  List<RoomChatMessage> _results = const [];
  Timer? _debounce;
  int _queryId = 0;
  int _pageNo = 0;
  int _total = 0;
  bool _loading = false;
  bool _hasMore = false;
  String? _error;

  bool get _sameSession =>
      mounted &&
      (!widget.state.isLive || _ownerSession == widget.state.noticeSession);

  @override
  void initState() {
    super.initState();
    unawaited(Future.microtask(() {
      if (mounted) return _search();
    }));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      unawaited(_search());
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) unawaited(_search());
    });
  }

  void _selectType(_HistoryTypeFilter filter) {
    if (_typeFilter == filter) return;
    setState(() => _typeFilter = filter);
    unawaited(_search());
  }

  Future<void> _search({bool more = false}) async {
    if (!_sameSession || (more && (_loading || !_hasMore))) return;
    final queryId = ++_queryId;
    final keyword = _controller.text.trim();
    final nextPage = more ? _pageNo + 1 : 1;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _results = const [];
        _pageNo = 0;
        _hasMore = false;
      }
    });

    if (!widget.state.isLive) {
      final filtered = widget.demoFallbackMessages.reversed.where((message) {
        if (!widget.room.isMessageVisible(message)) return false;
        if (_typeFilter.messageTypes != null &&
            !_typeFilter.messageTypes!.contains(message.messageType)) {
          return false;
        }
        if (keyword.isEmpty) return true;
        final lower = keyword.toLowerCase();
        return message.displayContent.toLowerCase().contains(lower) ||
            message.senderName.toLowerCase().contains(lower);
      }).toList();
      if (!_sameSession || _queryId != queryId) return;
      setState(() {
        _results = filtered;
        _total = filtered.length;
        _pageNo = 1;
        _hasMore = false;
        _loading = false;
      });
      return;
    }

    try {
      final page = await widget.state.rooms!.searchMessages(
        chatRoomId: widget.room.chatRoomId,
        pageNo: nextPage,
        pageSize: RoomRepository.messageSearchPageSize,
        keyword: keyword.isEmpty ? null : keyword,
        messageTypes: _typeFilter.messageTypes,
      );
      if (!_sameSession || _queryId != queryId) return;
      final visible = page.list
          .where((message) => widget.room.isMessageVisible(message))
          .toList();
      final combined = more
          ? {
              for (final item in [..._results, ...visible])
                item.id.isNotEmpty ? item.id : item.clientMessageId: item,
            }.values.toList()
          : visible;
      setState(() {
        _results = combined;
        _total = page.total;
        _pageNo = nextPage;
        _hasMore =
            page.list.isNotEmpty &&
            nextPage * RoomRepository.messageSearchPageSize < page.total;
        _loading = false;
      });
    } catch (failure) {
      if (!_sameSession || _queryId != queryId) return;
      setState(() {
        _error = failure is ApiError ? failure.message : '搜索历史消息失败，请重试';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyword = _controller.text.trim();
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Container(
          height: MediaQuery.sizeOf(context).height * 0.82,
          decoration: const BoxDecoration(
            color: OriginColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: TwitchDiscoveryColors.pillBorder),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.pillBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '查找聊天记录',
                            style: TextStyle(
                              color: OriginColors.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            widget.roomTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  key: const Key('room-history-search-input'),
                  controller: _controller,
                  maxLength: 80,
                  textInputAction: TextInputAction.search,
                  onChanged: _onQueryChanged,
                  onSubmitted: (_) {
                    _debounce?.cancel();
                    unawaited(_search());
                  },
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    isDense: true,
                    hintText: '搜索聊天内容关键词',
                    hintStyle: const TextStyle(color: OriginColors.muted),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: OriginColors.muted,
                    ),
                    suffixIcon: keyword.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空',
                            onPressed: () {
                              _controller.clear();
                              _debounce?.cancel();
                              unawaited(_search());
                            },
                            icon: const Icon(Icons.close_rounded, size: 17),
                          ),
                    filled: true,
                    fillColor: TwitchDiscoveryColors.pillBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    for (final filter in _HistoryTypeFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TwitchCategoryPill(
                          label: filter.label,
                          selected: _typeFilter == filter,
                          selectedColor: OriginColors.signal,
                          selectedTextColor: OriginColors.ink,
                          onTap: () => _selectType(filter),
                        ),
                      ),
                    const Spacer(),
                    if (!_loading && _error == null && _results.isNotEmpty)
                      Text(
                        '共 $_total 条',
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, color: OriginColors.border),
              Expanded(child: _buildBody(keyword)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(String keyword) {
    if (_loading && _results.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: TwitchEmptyState(
            icon: Icons.error_outline_rounded,
            title: '搜索历史消息失败',
            subtitle: _error,
            actionLabel: '重试',
            onAction: () => _search(),
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: TwitchEmptyState(
            icon: Icons.manage_search_rounded,
            title: keyword.isEmpty ? '暂无历史消息' : '未找到匹配的历史消息',
            subtitle: keyword.isEmpty ? null : '可以尝试更换关键词或切换筛选类型',
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      itemCount: _results.length + 1,
      itemBuilder: (context, index) {
        if (index == _results.length) {
          if (_loading) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (_error != null) {
            return Center(
              child: TextButton(
                onPressed: () => _search(more: true),
                child: Text('加载更多失败：$_error，点击重试'),
              ),
            );
          }
          if (_hasMore) {
            return Center(
              child: TextButton(
                onPressed: () => _search(more: true),
                child: const Text('加载更多记录'),
              ),
            );
          }
          return const SizedBox.shrink();
        }
        final message = _results[index];
        final sender = message.system
            ? '系统消息'
            : conversationParticipantName(
                message.senderName,
                userType: message.senderUserType,
              );
        final time = formatChatMessageTime(message.sendTime);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TwitchCard(
            backgroundColor: TwitchDiscoveryColors.cardBg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sender,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: message.mine
                              ? OriginColors.accent
                              : OriginColors.infoDeep,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (message.messageType == 4 ||
                    message.messageType == 5 ||
                    message.messageType == 6 ||
                    message.messageType == 9)
                  ChatMessageContent(
                    message: message,
                    apiBaseUrl: widget.state.apiBaseUrl,
                  )
                else
                  _HighlightedText(
                    text: message.displayContent,
                    keyword: keyword,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({required this.text, required this.keyword});

  final String text;
  final String keyword;

  @override
  Widget build(BuildContext context) {
    if (keyword.isEmpty) {
      return Text(
        text,
        style: const TextStyle(
          color: OriginColors.text,
          fontSize: 13.5,
          height: 1.45,
        ),
      );
    }
    final lowerText = text.toLowerCase();
    final lowerKey = keyword.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final hit = lowerText.indexOf(lowerKey, start);
      if (hit < 0) {
        if (start < text.length) {
          spans.add(TextSpan(text: text.substring(start)));
        }
        break;
      }
      if (hit > start) {
        spans.add(TextSpan(text: text.substring(start, hit)));
      }
      spans.add(
        TextSpan(
          text: text.substring(hit, hit + keyword.length),
          style: const TextStyle(
            color: OriginColors.accentDeep,
            backgroundColor: OriginColors.limeSoft,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      start = hit + keyword.length;
    }
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: OriginColors.text,
          fontSize: 13.5,
          height: 1.45,
        ),
        children: spans,
      ),
    );
  }
}
