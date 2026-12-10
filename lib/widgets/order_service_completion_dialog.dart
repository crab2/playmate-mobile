import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../features/orders/order_repository.dart';
import 'origin_ui.dart' show showOriginMessage;

Future<void> showOrderServiceCompletion(
  BuildContext context,
  ClubState state,
  ClubOrder order, {
  bool expired = false,
}) async {
  final owner = state.noticeSession;
  if (owner == null || !state.canEndOrderService(order)) return;
  final updated = await showDialog<ClubOrder>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ServiceCompletionDialog(
      state: state,
      order: order,
      expired: expired,
      owner: owner,
    ),
  );
  if (updated == null || !context.mounted || owner != state.noticeSession) {
    return;
  }
  showOriginMessage(
    context,
    updated.statusCode == 80 ? '已确认服务完成，等待陪玩提交完单资料' : '已确认服务完成',
  );
}

class _ServiceCompletionDialog extends StatefulWidget {
  const _ServiceCompletionDialog({
    required this.state,
    required this.order,
    required this.expired,
    required this.owner,
  });

  final ClubState state;
  final ClubOrder order;
  final bool expired;
  final NoticeSession owner;

  @override
  State<_ServiceCompletionDialog> createState() =>
      _ServiceCompletionDialogState();
}

class _ServiceCompletionDialogState extends State<_ServiceCompletionDialog> {
  final _ratings = <String, int>{};
  final _comments = <String, String>{};
  ReviewOptions? _options;
  String? _error;
  bool _loading = true;
  bool _submitting = false;
  bool _retrySubmission = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await widget.state.loadEndServiceOptions(widget.order);
      if (mounted) setState(() => _options = options);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit(
    ReviewOptions options,
    List<ReviewMember> members,
  ) async {
    if (_submitting || widget.owner != widget.state.noticeSession) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final updated = await widget.state
          .endOrderService(widget.order, options, {
            for (final member in members)
              member.id: OrderReview(
                rating: _ratings[member.id]!,
                comment: _comments[member.id] ?? '',
              ),
          });
      if (mounted) Navigator.of(context).pop(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _message(error);
        _retrySubmission =
            error is! ApiError || error.kind != ApiErrorKind.business;
        if (!_retrySubmission) _options = null;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _message(Object error) =>
      error is ApiError ? error.message : '暂时无法确认，请稍后重试';

  @override
  Widget build(BuildContext context) {
    if (ClubScope.of(context).noticeSession != widget.owner) {
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route?.isActive == true) route!.navigator?.removeRoute(route);
      });
      return const SizedBox.shrink();
    }
    final options = _options;
    final members = options == null || options.members.isEmpty
        ? [
            ReviewMember(
              '',
              0,
              widget.order.playmateName.isEmpty
                  ? '陪玩师'
                  : widget.order.playmateName,
            ),
          ]
        : options.members;
    final canEdit = !_submitting && !_retrySubmission;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        key: const Key('order-service-completion-dialog'),
        title: const Text('确认服务完成'),
        scrollable: true,
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.order.serviceName),
              Text(
                widget.order.number,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                widget.expired
                    ? '约定服务时长已到。确认并提交评价后，陪玩即可提交完单资料。'
                    : '确认并提交评价后，陪玩即可提交完单资料。',
              ),
              if (_loading) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
              if (options != null)
                for (final member in members) ...[
                  const SizedBox(height: 16),
                  Text('为 ${member.name} 评分'),
                  Wrap(
                    children: [
                      for (var rating = 1; rating <= 5; rating++)
                        IconButton(
                          key: ValueKey(
                            'completion-rating-${member.id}-$rating',
                          ),
                          tooltip: '$rating 星',
                          icon: Icon(
                            rating <= (_ratings[member.id] ?? 0)
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                          ),
                          color: colors.primary,
                          onPressed: canEdit
                              ? () =>
                                    setState(() => _ratings[member.id] = rating)
                              : null,
                        ),
                    ],
                  ),
                  TextFormField(
                    key: ValueKey('completion-comment-${member.id}'),
                    initialValue: _comments[member.id],
                    onChanged: (value) => _comments[member.id] = value,
                    readOnly: !canEdit,
                    maxLength: 500,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '补充评价（选填）'),
                  ),
                ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: colors.error)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('稍后确认'),
          ),
          if (options == null && !_loading && _error != null)
            FilledButton(onPressed: _load, child: const Text('重新加载')),
          if (options != null)
            FilledButton(
              key: const Key('confirm-service-completion'),
              onPressed:
                  !_submitting &&
                      members.every((member) => _ratings.containsKey(member.id))
                  ? () => _submit(options, members)
                  : null,
              child: Text(
                _submitting
                    ? '提交中…'
                    : _retrySubmission
                    ? '重试确认'
                    : '确认完成',
              ),
            ),
        ],
      ),
    );
  }
}
