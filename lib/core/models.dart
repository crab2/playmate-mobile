import 'package:flutter/material.dart';

import '../features/orders/order_service_timing.dart';
import 'purchase_quantity.dart';
import 'order_quote.dart';

typedef SkuOption = ({
  String dimension,
  String label,
  String value,
  String text,
});

class ServiceSku {
  const ServiceSku({
    this.id = '',
    required this.name,
    required this.description,
    required this.durationMinutes,
    required this.price,
    this.available = true,
    this.members = 1,
    this.adjustable = false,
    this.players = 1,
    this.unit = '',
    this.introduction = '',
    this.options = const [],
  });

  final String id;
  final String name;
  final String description;
  final int durationMinutes;
  final int price;
  final bool available, adjustable;
  final int members, players;
  final String unit, introduction;
  final List<SkuOption> options;
}

class ServiceRequirementField {
  const ServiceRequirementField({
    required this.key,
    required this.label,
    this.type = 'TEXT',
    this.required = false,
    this.placeholder = '',
    this.options = const [],
    this.optionValues = const [],
    this.maxLength,
    this.validationPattern,
  });

  final String key;
  final String label;
  final String type;
  final bool required;
  final String placeholder;
  final List<String> options;
  final List<String> optionValues;
  final int? maxLength;
  final String? validationPattern;

  String valueAt(int index) => optionValues.length == options.length
      ? optionValues[index]
      : options[index];
}

class ClubService {
  const ClubService({
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.description,
    this.coverAsset = '',
    this.coverUrl = '',
    required this.game,
    this.gameCode = '',
    this.categoryCode = '',
    this.storeCategoryId = '',
    this.primaryCategory = '',
    this.gameplay = '',
    this.featured = false,
    this.favorited,
    this.soldCount,
    this.priceAvailable = true,
    this.productDefinitionVersion,
    this.orderContractVersion = 0,
    this.quantityPolicy,
    this.specificationOrder = const [],
    required this.category,
    required this.startingPrice,
    required this.tags,
    required this.skus,
    required this.schedule,
    required this.requirementLabels,
    this.requirementFields = const [],
    this.requirementSchemaVersion,
    this.instantAvailable = true,
    this.detailsLoaded = true,
  });

  final String id;
  final String name;
  final String shortDescription;
  final String description;
  final String coverAsset;
  final String coverUrl;
  final String game;
  final String gameCode;
  final String categoryCode, storeCategoryId, primaryCategory, gameplay;
  final bool featured, priceAvailable;
  final bool? favorited;
  final int? soldCount, productDefinitionVersion;
  final int orderContractVersion;
  final PurchaseQuantity? quantityPolicy;
  final List<String> specificationOrder;
  final String category;
  final int startingPrice;
  final List<String> tags;
  final List<ServiceSku> skus;
  final List<String> schedule;
  final List<String> requirementLabels;
  final List<ServiceRequirementField> requirementFields;
  final int? requirementSchemaVersion;
  final bool instantAvailable;
  final bool detailsLoaded;
}

enum CompanionAvailability { online, busy, offline }

class Companion {
  const Companion({
    required this.id,
    required this.name,
    this.avatarAsset = '',
    this.avatarUrl = '',
    this.playmateProfileId = '',
    required this.games,
    required this.specialties,
    required this.intro,
    required this.rating,
    required this.orders,
    required this.hourlyPrice,
    required this.availability,
    this.scheduleLabels = const [],
    this.gallery = const [],
    this.audioUrl = '',
    this.videoUrl = '',
    this.technicalRatings = const [],
    this.punctualityRate,
    this.followed,
    this.repurchaseRate,
    this.userId = '',
    this.skuPrices = const {},
    this.scheduledSlotAvailable,
    this.serviceIds,
    this.featuredServiceId = '',
    this.schedule = const {},
    this.nextWeekSchedule = const {},
    this.detailsLoaded = false,
  });

  final String id;
  final String name;
  final String avatarAsset;
  final String avatarUrl;
  final String playmateProfileId;
  final List<String> games;
  final List<String> specialties;
  final String intro;
  final double rating;
  final int orders;
  final int? hourlyPrice;
  final List<String> gallery, technicalRatings;
  final String audioUrl, videoUrl;
  final bool? followed;
  final double? punctualityRate, repurchaseRate;
  final CompanionAvailability availability;
  final List<String> scheduleLabels;
  final String userId;
  final Map<String, int> skuPrices;

  // Candidate rows carry one SKU. Profile quotes are scoped to a product.
  int? quoteFor(String productId, String? skuId) =>
      skuId == null ? null : skuPrices['$productId:$skuId'] ?? skuPrices[skuId];
  final bool? scheduledSlotAvailable;
  final List<String>? serviceIds;
  final String featuredServiceId;
  final Map<String, List<String>> schedule;
  final Map<String, List<String>> nextWeekSchedule;
  final bool detailsLoaded;

  String get statusLabel => switch (availability) {
    CompanionAvailability.online => '可约',
    CompanionAvailability.busy => '服务中',
    CompanionAvailability.offline => '离线',
  };
}

enum OrderTone { warning, accent, success, muted, danger }

class OrderFulfillmentProgress {
  const OrderFulfillmentProgress({
    required this.id,
    required this.playmateName,
    this.statusCode = 0,
    this.startConfirmationStatus = 'NOT_REQUESTED',
  });

  final String id;
  final String playmateName;
  final int statusCode;
  final String startConfirmationStatus;

  bool get isStartReady =>
      startConfirmationStatus == 'READY' ||
      startConfirmationStatus == 'CONFIRMED' ||
      statusCode == 70;
}

class ClubOrder {
  const ClubOrder({
    required this.id,
    required this.number,
    required this.serviceName,
    required this.skuName,
    required this.status,
    required this.description,
    required this.appointment,
    required this.amount,
    required this.action,
    required this.tone,
    required this.updatedAt,
    required this.timeline,
    this.version = 0,
    this.statusCode = 0,
    this.productId = '',
    this.skuId = '',
    this.purchaseMode = 'DIRECT',
    this.fulfillmentMode = '',
    this.assignmentMode = '',
    this.availableActions = const [],
    this.playmateId = '',
    this.playmateName = '',
    this.playmateAvatarUrl = '',
    this.quoteToken = '',
    this.teamQuoteToken = '',
    this.memberCount = 1,
    this.teamVersion,
    this.matchedCount = 0,
    this.contractVersion = 0,
    this.team = const [],
    this.memberQuoteToken = '',
    this.paymentExpiresAt,
    this.hasFinalPrice = true,
    this.coverUrl = '',
    this.gameName = '',
    this.fundName = '钻石',
    this.reviewStatus = '',
    this.reviewScore,
    this.reviewContent = '',
    this.requirementSnapshots = const [],
    this.note = '',
    this.designatedPlaymateId = '',
    this.afterSaleNo = '',
    this.afterSaleStatus = '',
    this.afterSaleRemark = '',
    this.orderRoomId = '',
    this.auditionRoomId = '',
    this.customerUserId = '',
    this.currentRoundId = '',
    this.startConfirmationStatus = 'NOT_REQUESTED',
    this.fulfillments = const [],
    this.serviceTiming,
    this.durationMinutes,
  });

  final String id;
  final String number;
  final String serviceName;
  final String skuName;
  final String status;
  final String description;
  final String appointment;
  final int amount;
  final String action;
  final OrderTone tone;
  final String updatedAt;
  final List<(String, String)> timeline;
  final int version;
  final int statusCode;
  final String productId, skuId;
  final String purchaseMode;
  final String fulfillmentMode;
  final String assignmentMode;
  final List<String> availableActions;
  final String playmateId;
  final String playmateName;
  final String playmateAvatarUrl;
  final String quoteToken;
  final int memberCount, contractVersion, matchedCount;
  final int? teamVersion;
  final DateTime? paymentExpiresAt;
  final bool hasFinalPrice;
  final String teamQuoteToken, memberQuoteToken;
  final List<TeamCandidate> team;
  bool get completeTeamQuote =>
      memberCount == 1 ||
      contractVersion >= 2 &&
          teamVersion != null &&
          teamQuoteToken.isNotEmpty &&
          matchedCount == memberCount &&
          TeamCandidate.complete(team, memberCount);

  final String coverUrl;
  final String gameName;
  final String fundName;
  final String reviewStatus;
  final int? reviewScore;
  final String reviewContent;
  final List<(String, String)> requirementSnapshots;
  final String note;
  final String designatedPlaymateId;
  final String afterSaleNo;
  final String afterSaleStatus;
  final String afterSaleRemark;
  final String orderRoomId;
  final String auditionRoomId;
  final String customerUserId;
  final String currentRoundId;
  final String startConfirmationStatus;
  final List<OrderFulfillmentProgress> fulfillments;
  final OrderServiceTiming? serviceTiming;
  final int? durationMinutes;

  bool get canEndService =>
      statusCode == 70 && availableActions.contains('PLAYER_END_SERVICE');

  Duration? get remainingServiceTime {
    final minutes = durationMinutes;
    final timing = serviceTiming;
    final elapsed = timing?.elapsed;
    if (minutes == null ||
        minutes <= 0 ||
        elapsed == null ||
        timing?.status != OrderServiceTimingStatus.running) {
      return null;
    }
    final remaining = Duration(minutes: minutes) - elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool isOlderThan(ClubOrder other) {
    if (version != other.version) return version < other.version;
    final sampledAt = serviceTiming?.sampledAt;
    final otherSampledAt = other.serviceTiming?.sampledAt;
    return sampledAt != null &&
        otherSampledAt != null &&
        sampledAt.isBefore(otherSampledAt);
  }

  bool get needsPlayerStartRequest {
    if (status == '待开始') {
      return startConfirmationStatus == 'NOT_REQUESTED' ||
          startConfirmationStatus.isEmpty;
    }
    if (status == '服务中') {
      return availableActions.contains('REQUEST_START_SERVICE') &&
          startConfirmationStatus != 'AWAITING_PLAYMATES';
    }
    return false;
  }

  bool get awaitingPlaymatesStartConfirmation {
    if (status != '待开始' && status != '服务中') return false;
    if (startConfirmationStatus == 'AWAITING_PLAYMATES') return true;
    return availableActions.contains('CANCEL_START_SERVICE_REQUEST');
  }

  int get pendingStartFulfillmentTotal {
    final pending = fulfillments.where((item) => item.statusCode == 60);
    if (pending.isNotEmpty) return pending.length;
    return fulfillments.length;
  }

  int get pendingStartFulfillmentReady {
    final pending = fulfillments.where((item) => item.statusCode == 60);
    final scope = pending.isNotEmpty ? pending : fulfillments;
    return scope.where((item) => item.isStartReady).length;
  }

  bool get isAudition => purchaseMode.toUpperCase() == 'AUDITION';
  bool get isPaid =>
      statusCode >= 60 && statusCode <= 100 ||
      const ['待开始', '服务中', '待验收', '已完成', '售后中'].contains(status);
  bool get isOpenAudition =>
      isAudition &&
      !isPaid &&
      statusCode < 60 &&
      status != '已取消' &&
      auditionRoomId.isNotEmpty;

  bool get isDesignated {
    final fulfillment = fulfillmentMode.toUpperCase();
    final assignment = assignmentMode.toUpperCase();
    return fulfillment.contains('DESIGNATED') ||
        assignment.contains('DESIGNATED');
  }

  bool get canPay => availableActions.any(
    (action) =>
        action == 'CONFIRM_MATCH_AND_PAY' ||
        action == 'CONFIRM_DESIGNATED_AND_PAY',
  );

  bool get canCancel => availableActions.any(
    (action) =>
        action == 'CANCEL_MATCH' ||
        action == 'CANCEL_DESIGNATED' ||
        action == 'CANCEL_AUDITION' ||
        action == 'CANCEL',
  );

  bool get canRematch => availableActions.contains('REMATCH');

  bool get canReview => availableActions.any(
    (action) =>
        action == 'CONFIRM_ACCEPTANCE_WITH_REVIEW' || action == 'SUBMIT_REVIEW',
  );

  bool get canSubmitAfterSale => availableActions.contains('AFTER_SALE_SUBMIT');

  bool get reviewSubmitted => reviewStatus.toUpperCase() == 'SUBMITTED';

  String get resolvedRoomId {
    if (isOpenAudition) {
      return auditionRoomId;
    }
    return orderRoomId;
  }

  bool get canEnterOrderRoom {
    if (availableActions.contains('ENTER_ORDER_ROOM') ||
        availableActions.contains('ENTER_AUDITION_TEXT_ROOM')) {
      return true;
    }
    if (resolvedRoomId.isEmpty) return false;
    return status == '待开始' ||
        status == '服务中' ||
        status == '待验收' ||
        status == '待完单资料' ||
        status == '已完成' ||
        (isAudition && status == '待支付');
  }
}

class OrderReview {
  const OrderReview({
    required this.rating,
    required this.comment,
    this.anonymous = true,
    this.tagIds = const [],
  });
  final bool anonymous;
  final List<String> tagIds;

  final int rating;
  final String comment;
}

enum MessageCategory { order, payment, afterSale, system }

class ClubMessage {
  const ClubMessage({
    required this.id,
    required this.category,
    required this.title,
    required this.content,
    required this.time,
    this.orderId,
  });

  final String id;
  final MessageCategory category;
  final String title;
  final String content;
  final String time;
  final String? orderId;

  String get categoryLabel => switch (category) {
    MessageCategory.order => '订单',
    MessageCategory.payment => '支付',
    MessageCategory.afterSale => '售后',
    MessageCategory.system => '系统',
  };

  IconData get icon => switch (category) {
    MessageCategory.order => Icons.receipt_long_rounded,
    MessageCategory.payment => Icons.account_balance_wallet_rounded,
    MessageCategory.afterSale => Icons.support_agent_rounded,
    MessageCategory.system => Icons.shield_outlined,
  };
}

class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.imageUrl,
    required this.tag,
    required this.title,
    required this.content,
    required this.jumpType,
    this.targetTag = '',
    this.targetTags = const [],
    this.targetId = '',
    this.externalUrl = '',
  });

  final String id;
  final String imageUrl;
  final String tag;
  final String title;
  final String content;
  final String jumpType;
  final String targetTag;
  final List<String> targetTags;
  final String targetId;
  final String externalUrl;
}
