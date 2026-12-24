import '../../core/order_quote.dart';
import 'dart:convert';

import '../../core/api/json_codec.dart';
import '../../core/api/fund_amount.dart';
import '../../core/models.dart';
import 'order_service_timing.dart';

int parseFundAmount(dynamic value) {
  return readFundAmount(value) ?? 0;
}

String mapOrderStatusLabel(int statusCode, String statusName) {
  if (statusName.isNotEmpty) {
    return switch (statusName) {
      '待付款' => '待支付',
      '待抢单' || '待派单' => '匹配中',
      _ => statusName,
    };
  }
  return switch (statusCode) {
    10 => '审核中',
    20 || 30 => '匹配中',
    40 => '待接单',
    50 => '待支付',
    60 => '待开始',
    70 => '服务中',
    80 => '待验收',
    90 => '已完成',
    100 => '售后中',
    110 => '已取消',
    120 => '履约异常',
    _ => '处理中',
  };
}

OrderTone mapOrderTone(String status) {
  return switch (status) {
    '待支付' || '待验收' || '待完单资料' || '待接单' || '售后中' => OrderTone.warning,
    '匹配中' || '审核中' || '待客服确认' || '处理中' => OrderTone.accent,
    '服务中' || '待开始' || '已支付' || '已完成' => OrderTone.success,
    '履约异常' => OrderTone.danger,
    '已取消' || _ => OrderTone.muted,
  };
}

String mapOrderAction(String status, List<String> actions) {
  if (actions.contains('CONFIRM_MATCH_AND_PAY') ||
      actions.contains('CONFIRM_DESIGNATED_AND_PAY')) {
    return '去支付';
  }
  if (actions.contains('CONFIRM_ACCEPTANCE_WITH_REVIEW')) {
    return '去验收';
  }
  if (actions.contains('SUBMIT_REVIEW')) {
    return '去评价';
  }
  if (actions.contains('ENTER_ORDER_ROOM') ||
      actions.contains('ENTER_AUDITION_TEXT_ROOM')) {
    return '进入订单房';
  }
  return switch (status) {
    '待支付' => '去支付',
    '待开始' || '服务中' => '进入订单房',
    '待验收' => '去验收',
    _ => '查看详情',
  };
}

String mapOrderDescription(String status, {String matchingStatus = ''}) {
  if (matchingStatus.toUpperCase() == 'PLAYER_CONFIRMING') {
    return '陪玩已接单，请确认报价并支付。';
  }
  return switch (status) {
    '匹配中' => '正按预约时间和规格条件推送给合适陪玩师。',
    '待接单' => '已指定陪玩，等待对方确认接单。',
    '待支付' => '报价已确认，请在有效期内完成支付。',
    '待开始' => '支付已确认，陪玩将在开始前与你确认服务安排。',
    '服务中' => '陪玩已开始服务，结束后进入验收。',
    '待验收' => '服务已结束，请确认验收。',
    '待完单资料' => '服务已结束，等待陪玩提交完单资料。',
    '已完成' => '订单已完成。',
    '售后中' => '售后申请处理中，订单进度以客服结果为准。',
    '履约异常' => '订单存在履约异常，处理进度以客服结果为准。',
    '已取消' => '订单已取消。',
    _ => '查看订单处理进度。',
  };
}

String mapAppointment(Map<String, dynamic> dto) {
  final scheduled = asString(dto['scheduledStartTime']);
  if (scheduled.isNotEmpty && scheduled != '立即开始') {
    return scheduled.length >= 16 ? scheduled.substring(5, 16) : scheduled;
  }
  return asString(dto['startMode']).toUpperCase() == 'SCHEDULED'
      ? scheduled
      : '立即开始';
}

List<String> mapAvailableActions(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((item) => asString(item).toUpperCase())
      .where((item) => item.isNotEmpty)
      .toList();
}

ClubOrder mapClientOrderDetail(Map<String, dynamic> dto) {
  final statusCode = asInt(dto['status']);
  final review = asJsonMap(dto['reviewSummary']);
  final status = statusCode == 80 && asString(review['status']) == 'SUBMITTED'
      ? '待完单资料'
      : mapOrderStatusLabel(statusCode, asString(dto['statusName']));
  final actions = mapAvailableActions(dto['availableActions']);
  final payAmount = parseFundAmount(dto['payFundAmount']);
  final guideAmount = parseFundAmount(dto['guideFundAmount']);
  final quote = asJsonMap(dto['candidateQuote']);
  final playmate = asJsonMap(dto['playmate']);
  final matching = asJsonMap(dto['matching']);
  final room = asJsonMap(dto['room']);
  final afterSale = asJsonMap(dto['afterSaleSummary']);
  final playmateId = asId(playmate['id'], asId(dto['designatedPlaymateId']));
  final membership = MemberPrice.fromJson(asJsonMap(dto['membershipQuote']));
  final confirmed =
      membership.finalAmount ??
      readFundAmount(quote['payFundAmount']) ??
      (payAmount > 0 ? payAmount : null);
  final extra = readFundAmount(dto['extraDiamondAmount']) ?? 0;
  final amount =
      membership.finalAmount ??
      (payAmount > 0
          ? payAmount
          : readFundAmount(quote['payFundAmount']) ?? guideAmount + extra);
  return ClubOrder(
    id: asId(dto['id'], asId(dto['orderNo'])),
    number: asString(dto['orderNo'], asId(dto['id'])),
    productId: asId(dto['productId']),
    skuId: asId(dto['skuId']),
    serviceName: asString(dto['productName'], '服务'),
    skuName: asString(dto['skuName'], asString(dto['skuUnit'], '规格')),
    status: status,
    description: mapOrderDescription(
      status,
      matchingStatus: asString(matching['status']),
    ),
    appointment: mapAppointment(dto),
    amount: amount,
    action: mapOrderAction(status, actions),
    tone: mapOrderTone(status),
    updatedAt: asString(dto['createdAt']),
    timeline: _mapTimeline(dto['timeline']),
    version: asInt(dto['version']),
    statusCode: statusCode,
    purchaseMode: asString(dto['purchaseMode'], 'DIRECT').toUpperCase(),
    fulfillmentMode: asString(dto['fulfillmentMode']).toUpperCase(),
    assignmentMode: asString(dto['assignmentMode']).toUpperCase(),
    availableActions: actions,
    playmateId: playmateId,
    playmateName: asString(
      playmate['displayName'],
      asString(dto['designatedPlaymateName']),
    ),
    playmateAvatarUrl: asString(playmate['avatarUrl']),
    quoteToken: asString(
      quote['quoteToken'],
      asString(matching['teamQuoteToken']),
    ),
    memberCount: asInt(dto['memberCount'], 1),
    contractVersion: asInt(dto['orderContractVersion']),
    matchedCount: asInt(matching['matchedCount']),
    team: TeamCandidate.parse(matching['candidates']),
    teamVersion: int.tryParse('${matching['teamVersion']}'),
    teamQuoteToken: asString(matching['teamQuoteToken']),
    memberQuoteToken: membership.token,
    hasFinalPrice: confirmed != null,
    paymentExpiresAt: DateTime.tryParse(
      asString(asJsonMap(dto['payment'])['paymentExpiresAt']),
    ),
    coverUrl: asString(dto['productCoverUrl']),
    gameName: asString(dto['gameName']),
    fundName: asString(dto['fundName'], '钻石'),
    reviewStatus: asString(review['status']),
    reviewScore: review['overallScore'] == null
        ? null
        : asInt(review['overallScore']),
    reviewContent: asString(review['content']),
    requirementSnapshots: _mapSnapshots(dto),
    note: _playerNote(dto['note']),
    designatedPlaymateId: asId(dto['designatedPlaymateId'], playmateId),
    afterSaleNo: asString(afterSale['afterSaleNo'], asId(afterSale['id'])),
    afterSaleStatus: asString(afterSale['status']),
    afterSaleRemark: asString(afterSale['reasonRemark']),
    orderRoomId: asId(
      dto['orderRoomId'],
      asId(room['roomId'], asId(room['id'])),
    ),
    auditionRoomId: asId(dto['auditionRoomId']),
    customerUserId: asId(dto['customerUserId']),
    currentRoundId: asId(dto['currentRoundId']),
    startConfirmationStatus: asString(
      asJsonMap(dto['startConfirmation'])['status'],
      'NOT_REQUESTED',
    ).toUpperCase(),
    fulfillments: _mapFulfillments(dto['fulfillments']),
    serviceTiming: _mapServiceTiming(asJsonMap(dto['serviceTiming'])),
    durationMinutes: _timedDurationMinutes(dto),
  );
}

OrderServiceTiming? _mapServiceTiming(Map<String, dynamic> timing) {
  final status = switch (asString(timing['status'])) {
    'NOT_STARTED' => OrderServiceTimingStatus.notStarted,
    'RUNNING' => OrderServiceTimingStatus.running,
    'PAUSED' => OrderServiceTimingStatus.paused,
    'FINISHED' => OrderServiceTimingStatus.finished,
    _ => null,
  };
  if (status == null) return null;
  final seconds = int.tryParse(asString(timing['elapsedSeconds']));
  return OrderServiceTiming(
    status: status,
    elapsedSeconds: seconds != null && seconds >= 0 ? seconds : null,
    sampledAt: DateTime.tryParse(asString(timing['sampledAt'])),
  );
}

int? _timedDurationMinutes(Map<String, dynamic> dto) {
  final minutes = int.tryParse(asString(dto['durationMinutes']));
  if (minutes == null || minutes <= 0) return null;
  if (asInt(dto['orderContractVersion']) >= 2) return minutes;

  // Legacy DTOs may put quantities such as 局/单 in durationMinutes.
  // Only a timed SKU can supply a deadline for those orders.
  final unit = asString(dto['skuUnit']).toUpperCase();
  final unitCode = asString(
    asJsonMap(dto['productSnapshot'])['unitCode'],
  ).toUpperCase();
  final isTimed =
      unit.contains('小时') ||
      unit.contains('分钟') ||
      unit.contains('HOUR') ||
      unit.contains('MINUTE') ||
      unitCode.contains('HOUR') ||
      unitCode.contains('MINUTE');
  return isTimed ? minutes : null;
}

List<OrderFulfillmentProgress> _mapFulfillments(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((item) {
        final json = asJsonMap(item);
        return OrderFulfillmentProgress(
          id: asId(json['id']),
          playmateName: asString(json['playmateName'], '陪玩师'),
          statusCode: asInt(json['status']),
          startConfirmationStatus: asString(
            asJsonMap(json['startConfirmation'])['status'],
            'NOT_REQUESTED',
          ).toUpperCase(),
        );
      })
      .where((item) => item.id.isNotEmpty)
      .toList();
}

List<(String, String)> _mapTimeline(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((item) {
    final json = asJsonMap(item);
    final title = asString(json['label'], '节点');
    final desc = asString(json['desc'], asString(json['time']));
    return (title, desc.isEmpty ? title : desc);
  }).toList();
}

List<(String, String)> _mapSnapshots(Map<String, dynamic> dto) {
  final snapshots = dto['requirementSnapshots'];
  if (snapshots is List) {
    return snapshots
        .whereType<Map>()
        .map((item) {
          final json = asJsonMap(item);
          return (
            asString(json['label'], asString(json['key'])),
            asString(json['value']),
          );
        })
        .where((item) => item.$1.isNotEmpty && item.$2.isNotEmpty)
        .toList();
  }
  final values = dto['requirementValues'];
  if (values is Map) {
    return values.entries
        .map((entry) => (entry.key.toString(), asString(entry.value)))
        .where((item) => item.$1.isNotEmpty && item.$2.isNotEmpty)
        .toList();
  }
  return const [];
}

String _playerNote(dynamic raw) {
  final text = asString(raw);
  if (text.isEmpty || !text.startsWith('{')) return text;
  try {
    final parsed = jsonDecode(text);
    if (parsed is! Map) return text;
    final json = asJsonMap(parsed);
    if (json.containsKey('completionSummary') ||
        json.containsKey('completionResult') ||
        json.containsKey('summary')) {
      return asString(json['playerNote']);
    }
  } catch (_) {}
  return text;
}
