import 'dart:convert';
import '../../core/purchase_quantity.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/http_transport.dart';
import '../chat/chat_attachment_models.dart';
import '../../core/models.dart';
import 'booking_slot.dart';
import 'companion_booking.dart';
import 'order_mappers.dart';
import 'order_requirements.dart';
import 'audition_models.dart';

typedef CustomPolicy = ({bool selfCreate, bool autoMatch});
typedef _PendingCreate = ({
  String fingerprint,
  String productName,
  String path,
  Map<String, dynamic> body,
});

class CreateOrderCommand {
  const CreateOrderCommand({
    required this.service,
    required this.sku,
    required this.scheduleLabel,
    this.companion,
    this.otherCompanions = const [],
    this.homepagePlaymateId,
    this.recommendationMessageId,
    this.quantity,
    this.extraAmount = 0,
    this.fixedAmount,
    this.customRequirement = '',
    this.customPolicy,
    this.requirementValues = const {},
    this.note = '',
    this.requirementSchemaVersion,
    this.purchaseMode = 'DIRECT',
    this.requestNo,
  });

  final ClubService service;
  final ServiceSku sku;
  final String scheduleLabel;
  final Companion? companion;
  final List<Companion> otherCompanions;
  final String? homepagePlaymateId, recommendationMessageId;
  final BigInt? quantity;
  final int extraAmount;
  final int? fixedAmount;
  final String customRequirement;
  final CustomPolicy? customPolicy;
  List<Companion> get people => [?companion, ...otherCompanions];
  final Map<String, String> requirementValues;
  final String note;
  final int? requirementSchemaVersion;
  final String purchaseMode;
  final String? requestNo;
}

class AfterSaleSubmitCommand {
  const AfterSaleSubmitCommand({
    required this.reasonCode,
    required this.remark,
    this.evidenceIds = const [],
  });

  final List<String> evidenceIds;
  final String reasonCode;
  final String remark;
}

class ReviewOptions {
  const ReviewOptions({
    required this.configVersion,
    required this.reviewable,
    required this.dimensions,
    this.endServiceOnSubmit = false,
    this.orderVersion = 0,
    this.roundId = '',
    this.members = const [],
  });

  final int configVersion;
  final bool reviewable;
  final List<ReviewDimension> dimensions;
  final bool endServiceOnSubmit;
  final int orderVersion;
  final String roundId;
  final List<ReviewMember> members;
}

class ReviewMember {
  const ReviewMember(this.id, this.version, this.name);

  final String id;
  final int version;
  final String name;
}

class ReviewDimension {
  const ReviewDimension({
    required this.code,
    required this.label,
    required this.type,
    required this.required,
  });

  final String code;
  final String label;
  final String type;
  final bool required;
}

class OrderRepository {
  OrderRepository(this._api);

  final ApiClient _api;

  Future<AuditionDetail> audition(String orderId) async =>
      AuditionDetail.fromJson(
        asJsonMap(
          await _api.get<dynamic>(
            '/client/order/audition/get',
            query: {'orderId': orderId},
          ),
        ),
      );

  Future<AuditionQuote> quoteAudition(
    ClubOrder order,
    String candidateId, [
    List<String>? team,
  ]) async {
    final ids = team ?? [candidateId];
    if (candidateId.isEmpty ||
        ids.length != order.memberCount ||
        ids.first != candidateId ||
        ids.toSet().length != ids.length ||
        ids.contains('')) {
      _reject('请按规格选齐不同的试音陪玩师');
    }
    final result = AuditionQuote.fromJson(
      asJsonMap(
        await _api.post<dynamic>(
          '/client/order/audition/playmate/quote',
          body: {
            'orderId': order.id,
            'candidatePlaymateId': candidateId,
            'candidatePlaymateIds': ids,
            'expectedOrderVersion': order.version,
            'requestNo': _requestNo(),
          },
        ),
      ),
    );
    if (!result.matches(order, ids)) _reject('试音名单或报价已变化，请重新获取');
    return result;
  }

  Future<ClubOrder> payAudition(
    ClubOrder order,
    AuditionQuote quote, {
    required String requestNo,
  }) async {
    if (!quote.matches(
          order,
          quote.ids.isEmpty ? [quote.candidateId] : quote.ids,
        ) ||
        quote.orderId != order.id ||
        quote.candidateId.isEmpty ||
        !order.isOpenAudition) {
      throw const ApiError('试音报价已失效，请重新获取报价', kind: ApiErrorKind.business);
    }
    final dto = await _api.post<dynamic>(
      '/client/order/audition/playmate/select-and-pay',
      body: {
        'orderId': order.id,
        'candidatePlaymateId': quote.candidateId,
        'candidatePlaymateIds': quote.ids.isEmpty
            ? [quote.candidateId]
            : quote.ids,
        'selectionVersion': ?quote.selectionVersion,
        if (quote.membership.token.isNotEmpty)
          'memberQuoteToken': quote.membership.token,
        'quoteToken': quote.token,
        'expectedOrderVersion': order.version,
        'requestNo': requestNo,
      },
    );
    return mapClientOrderDetail(asJsonMap(dto));
  }

  Future<List<ClubOrder>> list() async {
    final results = await Future.wait([
      _api.get<dynamic>('/client/order/active-list'),
      _api.get<dynamic>(
        '/client/order/page',
        query: {'pageNo': 1, 'pageSize': 50},
      ),
    ]);
    final active = asJsonMap(results[0]);
    final history = asJsonMap(results[1]);
    final unique = <String, ClubOrder>{};
    for (final raw in [
      ..._asMaps(active['items']),
      ..._asMaps(history['list']),
    ]) {
      final order = mapClientOrderDetail(raw);
      final current = unique[order.id];
      if (order.id.isNotEmpty &&
          (current == null || !order.isOlderThan(current))) {
        unique[order.id] = order;
      }
    }
    final items = unique.values.toList()
      ..sort((left, right) => right.updatedAt.compareTo(left.updatedAt));
    return items;
  }

  Future<ClubOrder> get(String id) async {
    final dto = await _api.get<dynamic>('/client/order/get', query: {'id': id});
    return mapClientOrderDetail(asJsonMap(dto));
  }

  Future<CustomPolicy> customPolicy() async {
    final data = asJsonMap(
      await _api.get<dynamic>('/client/order/custom/policy'),
    );
    final self = data['customOrderSelfCreateEnabled'],
        grab = data['customOrderGrabEnabled'];
    if (![0, 1].contains(self) || ![0, 1].contains(grab)) {
      throw const ApiError('自定义订单策略暂不可用', kind: ApiErrorKind.protocol);
    }
    return (selfCreate: self == 1, autoMatch: grab == 1);
  }

  _PendingCreate? _pendingCreate;
  final Map<String, String> _pendingOrderCommands = <String, String>{};
  bool _creating = false;
  int _scope = 0;
  void clearCheckoutSession() {
    _scope++;
    _pendingCreate = null;
    _pendingOrderCommands.clear();
    _creating = false;
  }

  Future<ClubOrder> retryPendingCreate() async {
    final pending = _pendingCreate;
    if (pending == null || _creating) _reject('当前没有可重试的请求');
    final scope = _scope;
    _creating = true;
    try {
      return await _sendCreate(pending, scope);
    } finally {
      if (scope == _scope) _creating = false;
    }
  }

  bool get hasPendingCreate => _pendingCreate != null;
  String? get pendingProductName => _pendingCreate?.productName;

  Future<ClubOrder> _sendCreate(_PendingCreate pending, int scope) async {
    if (scope != _scope) _reject('登录状态已变化，请重新打开服务');
    _pendingCreate = pending;
    try {
      final raw = asJsonMap(
        await _api.post<dynamic>(pending.path, body: pending.body),
      );
      if (asId(raw['id']).isEmpty) {
        throw const ApiError('订单结果待确认，请重试原请求', kind: ApiErrorKind.protocol);
      }
      final order = mapClientOrderDetail(raw);
      if (scope != _scope) _reject('登录状态已变化');
      _pendingCreate = null;
      return order;
    } on ApiError catch (error) {
      if (scope == _scope && error.kind == ApiErrorKind.business) {
        _pendingCreate = null;
      }
      rethrow;
    }
  }

  Never _reject(String message) =>
      throw ApiError(message, kind: ApiErrorKind.business);

  Future<ClubOrder> create(CreateOrderCommand command) async {
    final service = command.service;
    final sku = service.skus
        .where((s) => s.available && s.id == command.sku.id)
        .firstOrNull;
    if (!service.detailsLoaded ||
        sku == null ||
        sku.id.isEmpty ||
        !command.sku.available) {
      _reject('服务规格未就绪，请返回详情页重新选择');
    }
    final policy = service.quantityPolicy ?? PurchaseQuantity.single;
    final quantity = command.quantity ?? policy.min;
    final custom = command.purchaseMode == 'CUSTOM';
    final audition = command.purchaseMode == 'AUDITION';
    if (!['DIRECT', 'AUDITION', 'CUSTOM'].contains(command.purchaseMode)) {
      _reject('无效的下单方式');
    }
    if ((service.productDefinitionVersion != null ||
            sku.members > 1 ||
            quantity != PurchaseQuantity.scale ||
            custom) &&
        (service.orderContractVersion < 2 ||
            service.productDefinitionVersion == null)) {
      _reject('商品发布信息不完整，请刷新详情');
    }
    if (service.orderContractVersion >= 2 &&
        !custom &&
        (service.requirementSchemaVersion == null ||
            service.requirementFields.isEmpty)) {
      _reject('下单填写规则尚未完整加载，请刷新详情');
    }
    BookingSlot slot;
    try {
      slot = parseBookingSlot(command.scheduleLabel);
    } on FormatException catch (e) {
      _reject(e.message);
    }
    if (!isFutureBooking(slot) ||
        (service.orderContractVersion >= 2 && !validPublishedBooking(slot)) ||
        (slot.isImmediate && !service.instantAvailable)) {
      _reject('预约时间已失效或服务不支持立即开始，请重新选择');
    }
    final members = command.people;
    final ids = members.map(_playmateId).toList();
    final designated = ids.isNotEmpty;
    if (ids.any((id) => id.isEmpty) ||
        ids.length > sku.members ||
        ids.toSet().length != ids.length) {
      _reject('请按规格人数选择不同的陪玩师');
    }
    if (command.homepagePlaymateId != null &&
        (sku.members != 1 ||
            ids.length != 1 ||
            ids.single != command.homepagePlaymateId ||
            audition)) {
      _reject('请从该陪玩师主页重新选择服务');
    }
    final restricted = <String>[];
    for (final member in members) {
      String? reason;
      if (slot.isImmediate &&
          member.availability != CompanionAvailability.online) {
        reason = member.availability == CompanionAvailability.offline
            ? '已离线'
            : '已暂停接单';
      } else if (!slot.isImmediate &&
          (member.detailsLoaded
              ? !isCompanionAvailableAt(member, slot)
              : member.scheduledSlotAvailable != true)) {
        reason = '未开放所选档期';
      } else if (member.detailsLoaded &&
              !(member.serviceIds?.contains(service.id) ?? false) ||
          member.quoteFor(service.id, sku.id) == null) {
        reason = '当前服务或规格报价不可用';
      }
      if (reason != null) restricted.add('${member.name}：$reason');
    }
    if (restricted.isNotEmpty) {
      _reject(
        "${restricted.join('；')}。${command.homepagePlaymateId == null ? '请换人或调整时间' : '请重新核对服务与档期'}",
      );
    }

    if (audition && (!slot.isImmediate || designated)) {
      _reject('试音仅支持立即开始和系统匹配');
    }
    final common = <String, dynamic>{
      'productId': service.id,
      'skuId': sku.id,
      'quantity': custom ? 1 : PurchaseQuantity.wireValue(quantity),
      'productDefinitionVersion': ?service.productDefinitionVersion,
      'homepagePlaymateId': ?command.homepagePlaymateId,
      'fulfillmentMode': designated ? 'DESIGNATED_PLAYMATE' : 'AUTO_MATCH',
      if (designated) 'designatedPlaymateId': ids.first,
      if (designated) 'designatedPlaymateIds': ids,
      'startMode': slot.startMode,
      'scheduledStartTime': ?slot.scheduledStartTime,
    };
    if (custom) {
      final rules = command.customPolicy;
      if (rules == null ||
          !rules.selfCreate ||
          (!rules.autoMatch && ids.length != sku.members)) {
        _reject('请按俱乐部策略选择全部陪玩师或联系客服');
      }
      final requirement = command.customRequirement.trim();
      if (requirement.isEmpty || requirement.length > 2000) {
        _reject('自定义需求须填写且不能超过 2000 字');
      }
      if ((command.fixedAmount ?? 0) < 1 ||
          command.fixedAmount! > 9007199254740991) {
        _reject('整单价须为有效正整数');
      }
      common.addAll({
        'requirementDescription': requirement,
        'fixedDiamondAmount': command.fixedAmount,
      });
    } else {
      if (command.extraAmount < 0 ||
          command.extraAmount > 9007199254740991 ||
          !policy.allows(quantity) ||
          (service.orderContractVersion >= 2 &&
              policy.total(sku.price, quantity, command.extraAmount) == null)) {
        _reject('购买数量或加价无效，合计须为有效整数');
      }
      for (final field in service.requirementFields) {
        final error = validateRequirement(
          field,
          command.requirementValues[field.key] ?? '',
        );
        if (error != null) _reject(error);
      }
      if (command.note.trim().length > 300) _reject('补充说明不能超过 300 字');
      common.addAll({
        'purchaseMode': command.purchaseMode,
        'extraDiamondAmount': command.extraAmount,
        'requirementSchemaVersion':
            ?(command.requirementSchemaVersion ??
            service.requirementSchemaVersion),
        'requirementValues': command.requirementValues,
      });
    }
    final body = {
      ...common,
      if (!custom && command.note.trim().isNotEmpty)
        'note': command.note.trim(),
      if (!custom && !audition)
        'recommendationMessageId': ?command.recommendationMessageId,
    };
    final path = custom
        ? '/client/order/custom/create'
        : audition
        ? '/client/order/audition/create'
        : '/client/order/create';
    final fingerprint = jsonEncode([path, body]);
    if (_creating) _reject('订单正在提交');
    final pending = _pendingCreate;
    if (pending != null) {
      if (pending.fingerprint != fingerprint) _reject('上一笔订单结果待确认，请先重试原请求');
      return retryPendingCreate();
    }
    _creating = true;
    final scope = _scope;
    try {
      if (designated && !custom) {
        final quote = asJsonMap(
          await _api.post<dynamic>('/client/order/quote', body: common),
        );
        final token = asString(quote['intentQuoteToken']);
        if (token.isEmpty) _reject('意向报价失败，请重试');
        body['intentQuoteToken'] = token;
      }
      body['requestNo'] = command.requestNo ?? _requestNo();
      return await _sendCreate((
        fingerprint: fingerprint,
        productName: service.name,
        path: path,
        body: body,
      ), scope);
    } finally {
      if (scope == _scope) _creating = false;
    }
  }

  Future<ClubOrder> confirmAndPay(ClubOrder order, {String? requestNo}) async {
    final playmateId = order.playmateId.isNotEmpty
        ? order.playmateId
        : order.designatedPlaymateId;
    if (!order.canPay ||
        order.isAudition ||
        (order.memberCount == 1 && playmateId.isEmpty) ||
        !order.completeTeamQuote ||
        !order.hasFinalPrice ||
        (order.paymentExpiresAt != null &&
            !order.paymentExpiresAt!.isAfter(DateTime.now())) ||
        order.quoteToken.isEmpty) {
      throw const ApiError('当前订单还不能支付，请刷新后重试', kind: ApiErrorKind.business);
    }
    final path = order.isDesignated
        ? '/client/order/designated/confirm-and-pay'
        : '/client/order/match/confirm-and-pay';
    final playmateKey = order.isDesignated
        ? 'designatedPlaymateId'
        : 'candidatePlaymateId';
    final dto = await _api.post<dynamic>(
      path,
      body: {
        'orderId': order.id,
        if (playmateId.isNotEmpty) playmateKey: playmateId,
        if (order.memberQuoteToken.isNotEmpty)
          'memberQuoteToken': order.memberQuoteToken,
        if (order.memberCount > 1) ...{
          'orderContractVersion': 2,
          'candidateIds': order.team.map((r) => r.id).toList(),
          'candidatePlaymateIds': order.team.map((r) => r.playmateId).toList(),
          'teamQuoteToken': order.teamQuoteToken,
          'expectedTeamVersion': order.teamVersion,
        },
        'quoteToken': order.quoteToken,
        'expectedVersion': order.version,
        'requestNo': requestNo ?? _requestNo(),
      },
    );
    return mapClientOrderDetail(asJsonMap(dto));
  }

  Future<ClubOrder> _postIdempotentOrderCommand(
    String path,
    Map<String, dynamic> body, {
    bool afterSaleEnvelope = false,
  }) async {
    final key = jsonEncode([path, body]);
    final scope = _scope;
    final requestNo = _pendingOrderCommands.putIfAbsent(key, _requestNo);
    try {
      final dto = await _api.post<dynamic>(
        path,
        body: {...body, 'requestNo': requestNo},
      );
      final raw = asJsonMap(dto);
      final order = afterSaleEnvelope
          ? (raw['order'] is Map
                ? mapClientOrderDetail(asJsonMap(raw['order']))
                : await get(asId(body['orderId'])))
          : mapClientOrderDetail(raw);
      if (order.id != asId(body['orderId'])) {
        throw const ApiError('未收到订单确认结果，请重试', kind: ApiErrorKind.protocol);
      }
      if (scope == _scope) _pendingOrderCommands.remove(key);
      return order;
    } on ApiError catch (error) {
      if (scope == _scope && error.kind == ApiErrorKind.business) {
        _pendingOrderCommands.remove(key);
      }
      rethrow;
    }
  }

  Future<ClubOrder> requestStart(ClubOrder order) async {
    if (order.version <= 0) {
      throw const ApiError('订单版本缺失，请刷新后重试', kind: ApiErrorKind.business);
    }
    if (!order.needsPlayerStartRequest) {
      throw const ApiError('开始服务状态已变化，请刷新后重试', kind: ApiErrorKind.business);
    }
    return _postIdempotentOrderCommand('/client/order/start/request', {
      'orderId': order.id,
      if (order.currentRoundId.isNotEmpty) 'roundId': order.currentRoundId,
      'expectedVersion': order.version,
    });
  }

  Future<ClubOrder> cancelStartRequest(ClubOrder order) async {
    if (order.version <= 0) {
      throw const ApiError('订单版本缺失，请刷新后重试', kind: ApiErrorKind.business);
    }
    if (!order.awaitingPlaymatesStartConfirmation) {
      throw const ApiError('开始通知状态已变化，请刷新后重试', kind: ApiErrorKind.business);
    }
    return _postIdempotentOrderCommand('/client/order/start/cancel', {
      'orderId': order.id,
      if (order.currentRoundId.isNotEmpty) 'roundId': order.currentRoundId,
      'expectedVersion': order.version,
    });
  }

  Future<ClubOrder> rematch(
    ClubOrder order, {
    String? removeCandidateId,
  }) async {
    final dto = await _api.post<dynamic>(
      '/client/order/match/rematch',
      body: {
        'orderId': order.id,
        'removeCandidateId': ?removeCandidateId,
        'expectedTeamVersion': ?order.teamVersion,
        if (order.team.isNotEmpty)
          'expectedCandidateIds': order.team.map((r) => r.id).toList(),
        if (order.playmateId.isNotEmpty)
          'expectedCandidatePlaymateId': order.playmateId,
        'expectedVersion': order.version,
        'requestNo': _requestNo(),
      },
    );
    return mapClientOrderDetail(asJsonMap(dto));
  }

  Future<ClubOrder> cancel(ClubOrder order) async {
    final path = order.isAudition
        ? '/client/order/audition/cancel'
        : order.isDesignated
        ? '/client/order/designated/cancel'
        : '/client/order/match/cancel';
    final dto = await _api.post<dynamic>(
      path,
      body: {
        'orderId': order.id,
        'expectedVersion': order.version,
        'requestNo': _requestNo(),
      },
    );
    return mapClientOrderDetail(asJsonMap(dto));
  }

  Future<ReviewOptions> reviewOptions(String orderId) async {
    final json = asJsonMap(
      await _api.get<dynamic>(
        '/client/order/review/options',
        query: {'orderId': orderId},
      ),
    );
    final dimensions = json['dimensions'];
    return ReviewOptions(
      configVersion: asInt(json['configVersion'], 1),
      reviewable: asBool(json['reviewable'], true),
      endServiceOnSubmit: asBool(json['endServiceOnSubmit']),
      orderVersion: asInt(json['orderVersion']),
      roundId: asId(json['roundId']),
      members: _asMaps(json['members'])
          .map(
            (member) => ReviewMember(
              asId(member['fulfillmentId']),
              asInt(member['fulfillmentVersion']),
              asString(member['playmateName'], '陪玩师'),
            ),
          )
          .toList(growable: false),
      dimensions: dimensions is List
          ? dimensions
                .whereType<Map>()
                .map((item) {
                  final field = asJsonMap(item);
                  return ReviewDimension(
                    code: asString(field['code']),
                    label: asString(field['label']),
                    type: asString(field['type'], 'TEXT').toUpperCase(),
                    required: asBool(field['required']),
                  );
                })
                .where((item) => item.code.isNotEmpty)
                .toList()
          : const [],
    );
  }

  Future<ClubOrder> endAndReview(
    ClubOrder order,
    ReviewOptions options,
    Map<String, OrderReview> reviews, {
    bool ending = true,
  }) {
    final legacyReview = options.members.isEmpty ? reviews[''] : null;
    return _postIdempotentOrderCommand(
      ending
          ? '/client/order/service/end-and-review'
          : '/client/order/review/submit',
      {
        'orderId': order.id,
        'roundId': options.roundId.isEmpty ? null : options.roundId,
        'expectedVersion': options.orderVersion,
        'reviewConfigVersion': options.configVersion,
        if (legacyReview != null) ...{
          'score': legacyReview.rating,
          'anonymous': legacyReview.anonymous,
          if (legacyReview.tagIds.isNotEmpty) 'tagIds': legacyReview.tagIds,
          'reviewContent': legacyReview.comment.trim(),
        } else
          'memberReviews': [
            for (final member in options.members)
              {
                'fulfillmentId': member.id,
                'expectedFulfillmentVersion': member.version,
                'score': reviews[member.id]!.rating,
                'anonymous': reviews[member.id]!.anonymous,
                if (reviews[member.id]!.tagIds.isNotEmpty)
                  'tagIds': reviews[member.id]!.tagIds,
                'content': reviews[member.id]!.comment.trim(),
              },
          ],
      },
    );
  }

  Future<ClubOrder> playerAction(ClubOrder order, String action) {
    final path = const {
      'PAUSE_SERVICE': '/client/order/service/pause',
      'RESUME_SERVICE': '/client/order/service/resume',
      'CANCEL_RESUME_SERVICE_REQUEST': '/client/order/service/resume/cancel',
    }[action];
    if (path == null ||
        order.version <= 0 ||
        !order.availableActions.contains(action)) {
      throw const ApiError('当前不能执行此操作，请刷新订单', kind: ApiErrorKind.business);
    }
    return _postIdempotentOrderCommand(path, {
      'orderId': order.id,
      'expectedVersion': order.version,
      if (order.currentRoundId.isNotEmpty) 'roundId': order.currentRoundId,
    });
  }

  Future<String> uploadAfterSaleImage(ChatPickedImage image) async {
    if (image.bytes.isEmpty ||
        image.bytes.length > 20 * 1024 * 1024 ||
        !RegExp(
          r'\.(jpe?g|png|gif|webp)$',
          caseSensitive: false,
        ).hasMatch(image.fileName)) {
      throw const ApiError(
        '请选择 20 MB 以内的 JPG、PNG、GIF 或 WebP 图片',
        kind: ApiErrorKind.business,
      );
    }
    final dto = asJsonMap(
      await _api.upload<dynamic>(
        '/client/infra/file/upload',
        MultipartFileUpload(
          fieldName: 'file',
          fileName: image.fileName,
          bytes: image.bytes,
          mimeType: image.mimeType,
          fields: {'fileName': image.fileName, 'subBucket': 'after-sale'},
        ),
      ),
    );
    final id = asId(dto['fileId']);
    if (id.isEmpty) {
      throw const ApiError('未收到图片上传结果', kind: ApiErrorKind.protocol);
    }
    return id;
  }

  Future<Map<String, dynamic>> afterSaleDetail(String orderId) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/order/after-sale/get',
        query: {'orderId': orderId},
      ),
    );
    if (asId(dto['orderId']) != orderId || asId(dto['afterSaleId']).isEmpty) {
      throw const ApiError('售后详情不完整，请重试', kind: ApiErrorKind.protocol);
    }
    return dto;
  }

  Future<ClubOrder> cancelAfterSale(ClubOrder order, String caseId) =>
      _postIdempotentOrderCommand('/client/order/after-sale/cancel', {
        'orderId': order.id,
        'afterSaleId': caseId,
        'expectedVersion': order.version,
        if (order.currentRoundId.isNotEmpty) 'roundId': order.currentRoundId,
      });

  Future<ClubOrder> submitAfterSale(
    ClubOrder order,
    AfterSaleSubmitCommand command,
  ) async {
    return _postIdempotentOrderCommand('/client/order/after-sale/submit', {
      'orderId': order.id,
      if (order.currentRoundId.isNotEmpty) 'roundId': order.currentRoundId,
      'expectedVersion': order.version,
      'reasonCode': command.reasonCode,
      'reasonRemark': command.remark,
      'evidenceFileIds': command.evidenceIds,
    }, afterSaleEnvelope: true);
  }

  String _playmateId(Companion? companion) {
    if (companion == null) return '';
    return companion.playmateProfileId.isNotEmpty
        ? companion.playmateProfileId
        : companion.id;
  }

  String _requestNo() => const Uuid().v4();

  List<Map<String, dynamic>> _asMaps(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map(asJsonMap).toList();
  }
}
