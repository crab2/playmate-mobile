import 'package:flutter/foundation.dart' show listEquals;
import '../../core/models.dart';
import '../../core/order_quote.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/fund_amount.dart';

class AuditionCandidate {
  AuditionCandidate.fromJson(Map<String, dynamic> dto)
    : id = asId(dto['playmateId']),
      userId = asId(dto['playmateUserId']),
      name = asString(dto['displayName'], '陪玩师'),
      avatarUrl = asString(dto['avatarUrl']),
      intro = asString(dto['intro']),
      rating = asDouble(dto['totalRating']),
      actions = asStringList(dto['availableActions']);

  final String id, userId, name, avatarUrl, intro;
  final double rating;
  final List<String> actions;
  bool get canSelect => actions.contains('SELECT_AND_PAY');
}

class AuditionDetail {
  AuditionDetail.fromJson(Map<String, dynamic> dto)
    : version = asInt(dto['orderVersion']),
      roomVersion = asInt(dto['auditionRoomVersion']),
      status = asString(dto['auditionStatus']),
      expiresAt = asString(dto['auditionExpiresAt']),
      candidates = (dto['candidates'] as List? ?? [])
          .whereType<Map>()
          .map((raw) => AuditionCandidate.fromJson(asJsonMap(raw)))
          .toList();

  final int version;
  final int roomVersion;
  final String status, expiresAt;
  final List<AuditionCandidate> candidates;
}

class AuditionQuote {
  AuditionQuote.fromJson(Map<String, dynamic> dto)
    : token = asString(dto['quoteToken']),
      candidateId = asId(dto['candidatePlaymateId']),
      orderId = asId(dto['orderId']),
      orderVersion = int.tryParse('${dto['orderVersion']}'),
      selectionVersion = int.tryParse('${dto['selectionVersion']}'),
      ids = asStringList(dto['candidatePlaymateIds']),
      team = TeamCandidate.parse(dto['candidates']),
      membership = MemberPrice.fromJson(asJsonMap(dto['membershipQuote'])),
      quotedAmount = readFundAmount(dto['payAmount']),
      expiresAt = DateTime.tryParse(asString(dto['expiresAt']));

  final String token, candidateId, orderId;
  final MemberPrice membership;
  final int? quotedAmount, orderVersion, selectionVersion;
  int? get amount => membership.finalAmount ?? quotedAmount;
  final List<String> ids;
  final List<TeamCandidate> team;
  bool matches(ClubOrder order, List<String> selected) =>
      valid &&
      orderId == order.id &&
      selected.length == order.memberCount &&
      selected.first == candidateId &&
      ((orderVersion == null && order.contractVersion < 2) ||
          orderVersion == order.version) &&
      (ids.isEmpty && selected.length == 1 || listEquals(ids, selected)) &&
      (order.memberCount == 1 ||
          TeamCandidate.complete(team, order.memberCount) &&
              listEquals(team.map((r) => r.playmateId).toList(), selected));
  final DateTime? expiresAt;
  bool get valid =>
      token.isNotEmpty &&
      amount != null &&
      amount!.isFinite &&
      amount! >= 0 &&
      expiresAt != null &&
      expiresAt!.isAfter(DateTime.now());
}
