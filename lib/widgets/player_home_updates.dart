import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/ranking/live_leaderboard_models.dart';
import '../screens/live_leaderboard_screen.dart';
import 'home_ranking_dual_row.dart';
import 'origin_ui.dart';

/// 首页实时俱乐部榜单模块：
/// - 绑定租户与登录会话代次读取 `/client/leaderboard/home-preview`，丢弃旧作用域迟到回执；
/// - 复用纯扁平电竞 Bento 色卡行 [HomeLiveRankingRow]，按默认周期（周榜优先）展示已配置榜种，
///   避免将多周期榜单纵向平铺撑爆首页首屏；
/// - 加载中展示等高骨架占位，失败时保留真实错误与恢复重试入口，不回退 Mock 或伪造上榜数据。
class PlayerHomeUpdates extends StatefulWidget {
  const PlayerHomeUpdates({
    super.key,
    required this.state,
    this.height,
  });

  final ClubState state;
  final double? height;

  @override
  State<PlayerHomeUpdates> createState() => _PlayerHomeUpdatesState();
}

class _PlayerHomeUpdatesState extends State<PlayerHomeUpdates> {
  LiveLeaderboardSummary? _summary;
  bool _loading = true;
  String? _error;
  int _requestGen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PlayerHomeUpdates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _load();
    }
  }

  Future<void> _load() async {
    final state = widget.state;
    final gen = ++_requestGen;
    final ownerTenant = state.tenantCode;
    final ownerSession = state.noticeSession;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final summary = await state.playerLibrary.leaderboardHomePreview();
      if (!mounted ||
          gen != _requestGen ||
          widget.state.tenantCode != ownerTenant ||
          widget.state.noticeSession != ownerSession) {
        return;
      }
      setState(() {
        _summary = summary;
        _loading = false;
        _error = null;
      });
    } on ApiError catch (error) {
      if (!mounted ||
          gen != _requestGen ||
          widget.state.tenantCode != ownerTenant ||
          widget.state.noticeSession != ownerSession) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message.trim().isNotEmpty
            ? error.message.trim()
            : '俱乐部榜单加载失败';
      });
    } catch (_) {
      if (!mounted ||
          gen != _requestGen ||
          widget.state.tenantCode != ownerTenant ||
          widget.state.noticeSession != ownerSession) {
        return;
      }
      setState(() {
        _loading = false;
        _error = '俱乐部榜单暂不可用，请重试';
      });
    }
  }

  void _openLeaderboard(
    BuildContext context,
    LiveLeaderboardSummary summary,
    LiveLeaderboardBoard board,
  ) {
    pushScreen(
      context,
      LiveLeaderboardScreen(
        initialSummary: summary,
        initialTrackCode: board.trackCode,
        initialPeriodType: board.periodType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedHeight = widget.height ?? 112.0;

    if (_loading && _summary == null) {
      return HomeLiveRankingSkeletonRow(
        key: const Key('home-live-ranking-skeleton'),
        height: resolvedHeight,
      );
    }

    if (_error != null && _summary == null) {
      return _LiveRankingErrorBanner(
        key: const Key('home-live-ranking-error'),
        height: resolvedHeight,
        message: _error!,
        onRetry: _load,
      );
    }

    final summary = _summary;
    if (summary == null || !summary.configured) {
      return const SizedBox.shrink();
    }

    final boards = summary.homePreviewBoards;
    if (boards.isEmpty) {
      return const SizedBox.shrink();
    }

    return HomeLiveRankingRow(
      boards: boards,
      height: resolvedHeight,
      onTapBoard: (board) => _openLeaderboard(context, summary, board),
    );
  }
}

class _LiveRankingErrorBanner extends StatelessWidget {
  const _LiveRankingErrorBanner({
    super.key,
    required this.height,
    required this.message,
    required this.onRetry,
  });

  final double height;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OriginColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: OriginColors.raised,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.leaderboard_rounded,
              size: 19,
              color: OriginColors.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '俱乐部榜单暂不可用',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: OriginColors.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('home-live-ranking-retry'),
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: OriginColors.limeSoft,
              foregroundColor: OriginColors.accentDeep,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('重新加载'),
          ),
        ],
      ),
    );
  }
}
