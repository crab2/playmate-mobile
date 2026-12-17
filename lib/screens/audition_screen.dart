import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import 'identity_screen.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/chat/chat_attachment_models.dart';
import '../features/chat/chat_presets.dart';
import '../features/chat/meme_sticker_repository.dart';
import '../features/orders/audition_models.dart';
import '../features/orders/room_models.dart';
import '../widgets/chat/chat_composer_bar.dart';
import '../widgets/chat/chat_image_source_sheet.dart';
import '../widgets/chat/chat_message_content.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';

class AuditionScreen extends StatefulWidget {
  const AuditionScreen({super.key, required this.order});
  final ClubOrder order;

  @override
  State<AuditionScreen> createState() => _AuditionScreenState();
}

class _AuditionScreenState extends State<AuditionScreen> {
  ClubState? state;
  AuditionDetail? detail;
  final selected = <String>{};
  Timer? timer;
  bool refreshing = false;
  bool leaving = false;
  bool canPop = false;
  bool sending = false;
  String? error;
  final message = TextEditingController();
  final Set<String> _favoritedStickerIds = {};
  String? _favoriteBusyMessageId;

  ClubOrder get order => state?.orderById(widget.order.id) ?? widget.order;

  String _friendlyError(Object failure, String fallback) =>
      failure is ApiError ? failure.message : fallback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      state = ClubScope.of(context);
      await _refresh(manual: true);
      if (!mounted) return;
      timer = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
    });
  }

  Future<void> _refresh({bool manual = false}) async {
    if (refreshing || state == null || leaving) return;
    refreshing = true;
    try {
      final latest = await state!.refreshOrder(widget.order.id);
      final next = latest.isOpenAudition
          ? await state!.loadAudition(latest.id)
          : null;
      if (!mounted) return;
      if (!latest.isOpenAudition &&
          state!.activeVoiceRoom?.orderId == latest.id) {
        state!.endVoiceRoom();
      }
      setState(() {
        detail = next;
        selected.removeWhere(
          (id) =>
              !(next?.candidates.any((c) => c.id == id && c.canSelect) ??
                  false),
        );
        error = null;
      });
      if (!latest.isOpenAudition ||
          state!.isAuditionRoomClosed(latest.auditionRoomId)) {
        return;
      }
      if (manual && state!.activeOrderRoom?.id != latest.auditionRoomId) {
        await state!.enterPlayerOrderRoom(latest);
      } else {
        await state!.refreshAuditionRoom(
          latest.auditionRoomId,
          roomVersion: next?.roomVersion ?? 0,
          manual: manual,
        );
      }
    } catch (failure) {
      if (mounted) {
        setState(() => error = _friendlyError(failure, '试音状态同步失败，请刷新'));
      }
    } finally {
      refreshing = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    message.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (leaving || state == null) return;
    if (order.isOpenAudition &&
        !state!.isAuditionRoomClosed(order.auditionRoomId)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('结束试音？'),
          content: const Text('退出将取消本次未支付订单并关闭试音房。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('继续试音'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('结束试音'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() => leaving = true);
      try {
        await state!.cancelRemoteOrder(order);
      } catch (failure) {
        if (mounted) {
          setState(() => leaving = false);
          showOriginMessage(context, _friendlyError(failure, '结束试音失败，请重试'));
        }
        return;
      }
    }
    if (!mounted) return;
    if (state!.activeVoiceRoom?.orderId == order.id) state!.endVoiceRoom();
    setState(() => canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _choose(List<AuditionCandidate> candidates) async {
    final paid = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: TwitchDiscoveryColors.cardBg,
      barrierColor: const Color(0xB3070B10),
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: OriginColors.borderStrong),
      ),
      builder: (_) => _AuditionQuoteSheet(
        state: state!,
        order: order,
        candidates: candidates,
      ),
    );
    if (!mounted) return;
    await _refresh();
    if (paid == true && mounted) {
      showOriginMessage(context, '支付成功，可从订单详情进入履约房');
      await _leave();
    }
  }

  Future<void> _toggleMicrophone() async {
    try {
      await ClubScope.of(context).toggleVoiceMicrophone();
    } catch (_) {
      if (mounted) showOriginMessage(context, '麦克风切换失败，请重试');
    }
  }

  Future<void> _send() async {
    final draft = message.text;
    if (sending || draft.trim().isEmpty || state == null) return;
    setState(() => sending = true);
    try {
      await state!.sendActiveRoomMessage(draft, roomId: order.auditionRoomId);
      if (mounted && message.text == draft) message.clear();
    } catch (failure) {
      if (mounted) {
        showOriginMessage(context, _friendlyError(failure, '消息发送失败，请重试'));
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _sendSticker(MemeSticker sticker) async {
    if (state == null) return;
    try {
      await state!.sendActiveRoomSticker(sticker, roomId: order.auditionRoomId);
    } catch (failure) {
      if (mounted) {
        showOriginMessage(context, _friendlyError(failure, '表情发送失败，请重试'));
      }
    }
  }

  Future<void> _pickAndSendImages() async {
    if (state == null) return;
    List<ChatPickedImage> picked;
    try {
      picked = await pickChatImages(context, state!.chatImagePicker);
    } catch (_) {
      if (mounted) showOriginMessage(context, '读取图片失败，请重试');
      return;
    }
    if (!mounted || picked.isEmpty) return;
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
      unawaited(
        state!
            .sendActiveRoomImage(image, roomId: order.auditionRoomId)
            .catchError((failure) {
              if (!mounted) return;
              showOriginMessage(context, _friendlyError(failure, '图片发送失败，请重试'));
            }),
      );
    }
  }

  void _retryActiveMessage(RoomChatMessage item) {
    if (state == null) return;
    unawaited(
      state!.retryActiveRoomMessage(item.clientMessageId).catchError((failure) {
        if (!mounted) return;
        showOriginMessage(context, _friendlyError(failure, '发送失败，请重试'));
      }),
    );
  }

  Future<void> _favoriteBubbleSticker(
    RoomChatMessage item,
    String stickerId,
  ) async {
    final stickers = state?.memeStickers;
    if (stickers == null || _favoriteBusyMessageId != null) return;
    setState(() => _favoriteBusyMessageId = item.id);
    try {
      await stickers.setFavorite(stickerId, true);
      if (!mounted) return;
      setState(() => _favoritedStickerIds.add(stickerId));
      showOriginMessage(context, '已收藏表情包');
    } catch (failure) {
      if (mounted) {
        showOriginMessage(context, _friendlyError(failure, '收藏表情包失败，请稍后重试'));
      }
    } finally {
      if (mounted) setState(() => _favoriteBusyMessageId = null);
    }
  }

  Future<void> _runMicAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (failure) {
      if (mounted) {
        showOriginMessage(context, _friendlyError(failure, '麦位操作失败，请重试'));
      }
    }
  }

  String _micStatus(OrderRoomSnapshot? room, OrderRoomMember? member) {
    if (room == null || member == null) return '等待进房';
    if (room.isOnAuditionMic(member)) {
      return member.microphoneEnabled ? '已上麦' : '已上麦 · 静音';
    }
    if (!member.auditionVoiceReady) return '语音未连接';
    if (room.auditionQueuePaused) return '发言已暂停';
    if (member.auditionQueueState == 'DONE') return '已听过';
    return '等待上麦';
  }

  @override
  Widget build(BuildContext context) {
    final club = ClubScope.of(context);
    final roomId = order.auditionRoomId;
    final active = order.isOpenAudition && !club.isAuditionRoomClosed(roomId);
    final room = club.activeOrderRoom?.id == roomId
        ? club.activeOrderRoom
        : null;
    final messages = room == null
        ? const <RoomChatMessage>[]
        : club.roomMessages;
    final canChat =
        active &&
        room?.chatRoomId.isNotEmpty == true &&
        room?.joined == true &&
        room?.canReadMessages != false &&
        !leaving;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: DefaultTabController(
        length: 2,
        child: AppFrame(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      active ? '试音房' : '试音已结束',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(width: 8),
                    const TwitchLiveBadge(
                      label: '试音中',
                      background: TwitchDiscoveryColors.liveRed,
                    ),
                  ],
                ],
              ),
              leadingWidth: 58,
              leading: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Center(
                  child: IconButton(
                    tooltip: '退出试音',
                    onPressed: leaving ? null : _leave,
                    icon: const Icon(Icons.arrow_back_rounded, size: 20),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(40, 40),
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
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    tooltip: '刷新',
                    onPressed: () => _refresh(manual: true),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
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
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(46),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Color(0xFF1F2A37)),
                      bottom: BorderSide(color: Color(0xFF232E3C)),
                    ),
                  ),
                  child: TabBar(
                    indicatorColor: OriginColors.signal,
                    indicatorWeight: 2.5,
                    labelColor: Colors.white,
                    unselectedLabelColor: OriginColors.secondary,
                    labelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                    tabs: [
                      Tab(text: '候选陪玩 ${detail?.candidates.length ?? 0}'),
                      const Tab(text: '房间沟通'),
                    ],
                  ),
                ),
              ),
            ),
            body: AppBackdrop(
              safeTop: false,
              scene: BackdropScene.find,
              child: Column(
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                      child: TwitchNoticeBanner(
                        message: error!,
                        tone: OriginColors.danger,
                        icon: Icons.error_outline_rounded,
                        actionLabel: '刷新',
                        onAction: () => _refresh(manual: true),
                      ),
                    ),
                  if (active)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: TwitchDiscoveryColors.cardGlass,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: club.isVoiceOnline
                                ? TwitchDiscoveryColors.supportMint.withValues(
                                    alpha: .48,
                                  )
                                : TwitchDiscoveryColors.pillBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: TwitchDiscoveryColors.supportMint,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                detail?.expiresAt.isNotEmpty == true
                                    ? '试音截止 ${detail!.expiresAt}'
                                    : '等待陪玩加入',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: club.voiceMicrophoneMuted
                                  ? '开启麦克风'
                                  : '关闭麦克风',
                              onPressed: room != null && club.isVoiceOnline
                                  ? _toggleMicrophone
                                  : null,
                              icon: Icon(
                                club.voiceMicrophoneMuted
                                    ? Icons.mic_off_rounded
                                    : Icons.mic_rounded,
                                size: 19,
                                color: !club.isVoiceOnline
                                    ? OriginColors.muted
                                    : club.voiceMicrophoneMuted
                                    ? OriginColors.danger
                                    : OriginColors.signal,
                              ),
                              style: IconButton.styleFrom(
                                minimumSize: const Size(40, 40),
                                backgroundColor: TwitchDiscoveryColors.pillBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: !club.isVoiceOnline
                                        ? TwitchDiscoveryColors.pillBorder
                                        : club.voiceMicrophoneMuted
                                        ? OriginColors.danger.withValues(
                                            alpha: .55,
                                          )
                                        : OriginColors.signal.withValues(
                                            alpha: .55,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (active && room != null && club.voicePhase == 'failed')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                      child: TwitchNoticeBanner(
                        message: club.voiceStatusLabel.isEmpty
                            ? '语音连接失败，可点击重试'
                            : club.voiceStatusLabel,
                        tone: OriginColors.danger,
                        icon: Icons.mic_off_rounded,
                        actionLabel: '重连语音',
                        onAction: club.retryOrderVoice,
                      ),
                    ),
                  if (active && room != null && club.hasUnconfirmedAuditionMic)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                      child: TwitchNoticeBanner(
                        message: '麦位状态待核对，请先同步最新麦位。',
                        tone: OriginColors.warning,
                        icon: Icons.sync_problem_rounded,
                        actionLabel: '核对麦位',
                        onAction: club.auditionMicBusy || leaving
                            ? null
                            : () => _runMicAction(
                                () => club.reconcileAuditionMic(roomId),
                              ),
                      ),
                    ),
                  if (active && order.memberCount > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.groups_rounded, size: 18),
                          onPressed:
                              selected.length == order.memberCount &&
                                  detail != null &&
                                  error == null
                              ? () => _choose([
                                  for (final id in selected)
                                    detail!.candidates.firstWhere(
                                      (c) => c.id == id,
                                    ),
                                ])
                              : null,
                          label: Text(
                            '核对团队报价（${selected.length}/${order.memberCount}）',
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        !active
                            ? const Center(
                                child: Padding(
                                  padding: pagePadding,
                                  child: TwitchEmptyState(
                                    icon: Icons.headphones_rounded,
                                    title: '试音已结束，请返回订单查看后续安排',
                                  ),
                                ),
                              )
                            : detail == null
                            ? const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 12),
                                    Text(
                                      '正在读取试音候选',
                                      style: TextStyle(
                                        color: OriginColors.secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : detail!.candidates.isEmpty
                            ? const Center(
                                child: Padding(
                                  padding: pagePadding,
                                  child: TwitchEmptyState(
                                    icon: Icons.person_search_rounded,
                                    title: '等待符合条件的陪玩加入',
                                    subtitle: '陪玩加入后会默认闭麦，你可随时点击「上麦」开启试音沟通。',
                                    accent: TwitchDiscoveryColors.supportMint,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  10,
                                  14,
                                  24,
                                ),
                                itemCount: detail!.candidates.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final candidate = detail!.candidates[index];
                                  final member = room?.members
                                      .where(
                                        (item) =>
                                            item.userId == candidate.userId &&
                                            item.userType == 2 &&
                                            item.role == '陪玩' &&
                                            item.inRoom,
                                      )
                                      .firstOrNull;
                                  final onMic =
                                      member != null &&
                                      room!.isOnAuditionMic(member);
                                  final canControl =
                                      member != null &&
                                      room!.canChangeAuditionMic(member) &&
                                      club.isVoiceOnline &&
                                      !club.auditionMicBusy &&
                                      !club.hasUnconfirmedAuditionMic &&
                                      !leaving;
                                  final isPicked = selected.contains(
                                    candidate.id,
                                  );
                                  final micLabel = _micStatus(room, member);
                                  final micTone = onMic
                                      ? TwitchDiscoveryColors.supportMint
                                      : member?.auditionQueueState == 'DONE'
                                      ? TwitchDiscoveryColors.violetText
                                      : OriginColors.secondary;

                                  return TwitchCard(
                                    backgroundColor:
                                        TwitchDiscoveryColors.cardGlass,
                                    borderColor: isPicked
                                        ? OriginColors.signal
                                        : onMic
                                        ? TwitchDiscoveryColors.supportMint
                                              .withValues(alpha: .72)
                                        : TwitchDiscoveryColors.pillBorder,
                                    glowColor: isPicked
                                        ? OriginColors.signal
                                        : onMic
                                        ? TwitchDiscoveryColors.supportMint
                                        : null,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 52,
                                              height: 60,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: onMic
                                                      ? TwitchDiscoveryColors
                                                            .supportMint
                                                      : TwitchDiscoveryColors
                                                            .pillBorder,
                                                  width: onMic ? 1.8 : 1,
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(8.5),
                                                child: OriginMedia(
                                                  url: candidate.avatarUrl,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    candidate.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15.5,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    children: [
                                                      TwitchFrostedStatPill(
                                                        icon:
                                                            Icons.star_rounded,
                                                        iconColor:
                                                            OriginColors.warning,
                                                        label:
                                                            '${candidate.rating.toStringAsFixed(1)} 分',
                                                      ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 7,
                                                              vertical: 4,
                                                            ),
                                                        decoration:
                                                            BoxDecoration(
                                                              color: micTone
                                                                  .withValues(
                                                                    alpha: .14,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    6,
                                                                  ),
                                                              border: Border.all(
                                                                color: micTone
                                                                    .withValues(
                                                                      alpha: .48,
                                                                    ),
                                                              ),
                                                            ),
                                                        child: Text(
                                                          micLabel,
                                                          style: TextStyle(
                                                            color: micTone,
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (room?.canControlAuditionMic ==
                                                true)
                                              FilledButton.tonalIcon(
                                                onPressed: canControl
                                                    ? () => _runMicAction(
                                                        () => club
                                                            .setAuditionOnMic(
                                                              roomId,
                                                              candidate.userId,
                                                              !onMic,
                                                            ),
                                                      )
                                                    : null,
                                                style: FilledButton.styleFrom(
                                                  minimumSize: const Size(
                                                    0,
                                                    40,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                      ),
                                                  backgroundColor: onMic
                                                      ? OriginColors.danger
                                                            .withValues(
                                                              alpha: .16,
                                                            )
                                                      : TwitchDiscoveryColors
                                                            .supportMint
                                                            .withValues(
                                                              alpha: .16,
                                                            ),
                                                  foregroundColor: onMic
                                                      ? OriginColors.danger
                                                      : TwitchDiscoveryColors
                                                            .supportMint,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          9,
                                                        ),
                                                  ),
                                                ),
                                                icon: Icon(
                                                  onMic
                                                      ? Icons.mic_off_rounded
                                                      : Icons.mic_rounded,
                                                  size: 16,
                                                ),
                                                label: Text(
                                                  onMic ? '下麦' : '上麦',
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (candidate.intro.isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color:
                                                  TwitchDiscoveryColors.pillBg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: TwitchDiscoveryColors
                                                    .pillBorder,
                                              ),
                                            ),
                                            child: Text(
                                              candidate.intro,
                                              style: const TextStyle(
                                                color: OriginColors.secondary,
                                                fontSize: 12.5,
                                                height: 1.45,
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          width: double.infinity,
                                          height: 42,
                                          child: isPicked
                                              ? OutlinedButton.icon(
                                                  onPressed:
                                                      candidate.canSelect &&
                                                          error == null
                                                      ? () => setState(
                                                          () => selected.remove(
                                                            candidate.id,
                                                          ),
                                                        )
                                                      : null,
                                                  icon: const Icon(
                                                    Icons
                                                        .remove_circle_outline_rounded,
                                                    size: 17,
                                                  ),
                                                  label: const Text('移出团队'),
                                                )
                                              : OutlinedButton.icon(
                                                  onPressed:
                                                      candidate.canSelect &&
                                                          error == null
                                                      ? () {
                                                          if (order
                                                                  .memberCount ==
                                                              1) {
                                                            _choose([
                                                              candidate,
                                                            ]);
                                                            return;
                                                          }
                                                          setState(() {
                                                            if (selected.length <
                                                                order
                                                                    .memberCount) {
                                                              selected.add(
                                                                candidate.id,
                                                              );
                                                            }
                                                          });
                                                        }
                                                      : null,
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        OriginColors.signal,
                                                    side: BorderSide(
                                                      color: OriginColors.signal
                                                          .withValues(
                                                            alpha: .55,
                                                          ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.receipt_long_rounded,
                                                    size: 17,
                                                  ),
                                                  label: Text(
                                                    order.memberCount == 1
                                                        ? '查看报价'
                                                        : '选入团队',
                                                  ),
                                                ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                        Column(
                          children: [
                            Expanded(
                              child: messages.isEmpty
                                  ? const Center(
                                      child: Padding(
                                        padding: pagePadding,
                                        child: TwitchEmptyState(
                                          icon: Icons
                                              .chat_bubble_outline_rounded,
                                          title: '暂无房间消息',
                                          subtitle: '可在这里和候选陪玩文字沟通游戏偏好或试音要求。',
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        12,
                                        14,
                                        16,
                                      ),
                                      reverse: true,
                                      itemCount: messages.length,
                                      itemBuilder: (_, i) {
                                        final item =
                                            messages[messages.length - 1 - i];
                                        final bareMedia =
                                            item.messageType == 4 ||
                                            item.messageType == 9;
                                        final content = ChatMessageContent(
                                          message: item,
                                          apiBaseUrl: club.apiBaseUrl,
                                          favoritedStickerIds:
                                              _favoritedStickerIds,
                                          favoriteBusyMessageId:
                                              _favoriteBusyMessageId,
                                          onFavoriteSticker: club.isLive && canChat
                                              ? _favoriteBubbleSticker
                                              : null,
                                          onCancelUpload: (msg) =>
                                              club.cancelActiveRoomUpload(
                                                msg.clientMessageId,
                                              ),
                                          onRetryMessage: _retryActiveMessage,
                                        );
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                          ),
                                          child: Align(
                                            alignment: item.mine
                                                ? Alignment.centerRight
                                                : Alignment.centerLeft,
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                maxWidth:
                                                    MediaQuery.sizeOf(
                                                      context,
                                                    ).width *
                                                    0.78,
                                              ),
                                              child: bareMedia
                                                  ? Column(
                                                      crossAxisAlignment:
                                                          item.mine
                                                          ? CrossAxisAlignment
                                                                .end
                                                          : CrossAxisAlignment
                                                                .start,
                                                      children: [
                                                        if (!item.mine &&
                                                            item
                                                                .senderName
                                                                .isNotEmpty) ...[
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  left: 4,
                                                                  bottom: 4,
                                                                ),
                                                            child: Text(
                                                              item.senderName,
                                                              style: const TextStyle(
                                                                color:
                                                                    TwitchDiscoveryColors
                                                                        .violetText,
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                        content,
                                                      ],
                                                    )
                                                  : Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 13,
                                                            vertical: 9,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: item.mine
                                                            ? TwitchDiscoveryColors
                                                                  .violet
                                                                  .withValues(
                                                                    alpha: .22,
                                                                  )
                                                            : TwitchDiscoveryColors
                                                                  .cardBg,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                        border: Border.all(
                                                          color: item.mine
                                                              ? TwitchDiscoveryColors
                                                                    .violet
                                                                    .withValues(
                                                                      alpha: .6,
                                                                    )
                                                              : TwitchDiscoveryColors
                                                                    .pillBorder,
                                                        ),
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          if (!item.mine &&
                                                              item
                                                                  .senderName
                                                                  .isNotEmpty) ...[
                                                            Text(
                                                              item.senderName,
                                                              style: const TextStyle(
                                                                color:
                                                                    TwitchDiscoveryColors
                                                                        .violetText,
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              height: 3,
                                                            ),
                                                          ],
                                                          content,
                                                        ],
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                            if (canChat)
                              // 试音房属于多人群聊，按规则不提供送礼物入口，仅保留表情与图片发送。
                              ChatComposerBar(
                                controller: message,
                                hintText: '发送消息…',
                                onSend: _send,
                                shortcuts: roomChatShortcuts,
                                userId: club.currentUser?.id ?? '',
                                stickerRepository: club.isLive
                                    ? club.memeStickers
                                    : null,
                                onSelectSticker: club.isLive
                                    ? _sendSticker
                                    : null,
                                onPickImages: _pickAndSendImages,
                                sending: sending,
                                compactSendIcon: true,
                              ),
                          ],
                        ),
                      ],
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

class _AuditionQuoteSheet extends StatefulWidget {
  const _AuditionQuoteSheet({
    required this.state,
    required this.order,
    required this.candidates,
  });
  final ClubState state;
  final ClubOrder order;
  final List<AuditionCandidate> candidates;
  List<String> get ids => candidates.map((c) => c.id).toList();
  @override
  State<_AuditionQuoteSheet> createState() => _AuditionQuoteSheetState();
}

class _AuditionQuoteSheetState extends State<_AuditionQuoteSheet> {
  AuditionQuote? quote;
  ClubOrder? quotedOrder;
  bool loading = true;
  bool paying = false;
  bool confirmed = false;
  bool unresolved = false;
  String? error;
  String requestNo = const Uuid().v4();
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    _load();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
      confirmed = false;
      quote = null;
    });
    try {
      final order = await widget.state.refreshOrder(widget.order.id);
      if (!mounted) return;
      if (order.isPaid) {
        Navigator.pop(context, true);
        return;
      }
      final next = await widget.state.quoteAudition(
        order,
        widget.ids.first,
        widget.ids,
      );
      if (!mounted) return;
      setState(() {
        quotedOrder = order;
        quote = next;
        unresolved = false;
        requestNo = const Uuid().v4();
      });
    } catch (failure) {
      if (mounted) {
        setState(
          () => error = failure is ApiError ? failure.message : '报价获取失败，请刷新重试',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _pay() async {
    if (paying ||
        !confirmed ||
        unresolved ||
        quote?.valid != true ||
        quotedOrder == null) {
      return;
    }
    if (widget.state.isLive && !widget.state.realNameVerified) {
      await showIdentityPrompt(context);
      return;
    }
    setState(() => paying = true);
    try {
      await widget.state.payAudition(
        quotedOrder!,
        quote!,
        requestNo: requestNo,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      try {
        final latest = await widget.state.refreshOrder(widget.order.id);
        if (!mounted) return;
        if (latest.isPaid) {
          widget.state.endVoiceRoom();
          Navigator.pop(context, true);
          return;
        }
        setState(() {
          error = failure is ApiError ? failure.message : '支付未完成，请刷新报价重试';
          quote = null;
          confirmed = false;
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            unresolved = true;
            error = '支付结果尚未确认，请刷新订单核实后再操作';
          });
        }
      }
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.state.orderById(widget.order.id);
    final valid =
        quote?.valid == true &&
        current?.version == quotedOrder?.version &&
        quote?.matches(current!, widget.ids) == true &&
        quote?.orderId == widget.order.id;
    final currency = widget.state.playerCurrencyName;

    return PopScope(
      canPop: !paying,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: OriginColors.signal,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.candidates.map((c) => c.name).join('、'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.order.serviceName} · ${widget.order.skuName}',
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              TwitchCard(
                backgroundColor: TwitchDiscoveryColors.pillBg,
                borderColor: valid
                    ? OriginColors.signal.withValues(alpha: .55)
                    : TwitchDiscoveryColors.pillBorder,
                child: loading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: LinearProgressIndicator(),
                      )
                    : valid
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '实时应付报价',
                            style: TextStyle(
                              color: OriginColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${quote!.amount} $currency',
                            style: const TextStyle(
                              color: OriginColors.signal,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '报价有效期至 ${quote!.expiresAt}',
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      )
                    : const Row(
                        children: [
                          Icon(
                            Icons.timer_off_outlined,
                            color: OriginColors.warning,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            '报价未就绪或已失效',
                            style: TextStyle(
                              color: OriginColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                TwitchNoticeBanner(
                  message: error!,
                  tone: OriginColors.danger,
                  icon: Icons.error_outline_rounded,
                ),
              ],
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: confirmed,
                onChanged: !valid || paying
                    ? null
                    : (v) => setState(() => confirmed = v ?? false),
                title: const Text(
                  '已核对陪玩、服务规格和应付金额',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                label: paying
                    ? '正在确认支付…'
                    : valid
                    ? '确认支付 ${quote!.amount} $currency'
                    : '等待有效报价',
                icon: Icons.lock_rounded,
                onPressed:
                    !valid || paying || !confirmed || unresolved || loading
                    ? null
                    : _pay,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: paying || loading ? null : _load,
                      child: Text(unresolved ? '核实支付结果' : '刷新报价'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton(
                      onPressed: paying ? null : () => Navigator.pop(context),
                      child: const Text('返回试音'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
