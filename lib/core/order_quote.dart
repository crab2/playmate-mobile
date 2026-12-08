import 'api/api_error.dart';
import 'api/fund_amount.dart';
import 'api/json_codec.dart';

class TeamCandidate {
  TeamCandidate.fromJson(Map<String, dynamic> data)
    : id = asId(data['id']),
      playmateId = asId(data['playmateId']),
      seat = asId(data['seatId']),
      name = asString(data['displayName']),
      eligible = data['eligible'] == true;
  final String id, playmateId, seat, name;
  final bool eligible;
  static List<TeamCandidate> parse(dynamic raw) => [
    for (final item in raw as List? ?? [])
      TeamCandidate.fromJson(asJsonMap(item)),
  ];
  static bool complete(List<TeamCandidate> rows, int count) =>
      rows.length == count &&
      rows.every(
        (r) =>
            r.eligible &&
            r.id.isNotEmpty &&
            r.playmateId.isNotEmpty &&
            r.seat.isNotEmpty,
      ) &&
      rows.map((r) => r.id).toSet().length == count &&
      rows.map((r) => r.playmateId).toSet().length == count &&
      rows.map((r) => r.seat).toSet().length == count;
}

class MemberPrice {
  MemberPrice.fromJson(Map<String, dynamic> data)
    : token = asString(data['confirmationToken']),
      finalAmount = readFundAmount(data['finalAmount']) {
    final version = data['pricingPolicyVersion'];
    if (version == null || version == 1) return;
    final amounts = [
      for (final key in [
        'serviceOriginalAmount',
        'extraAmount',
        'originalAmount',
        'serviceDiscountedAmount',
        'extraDiscountedAmount',
        'discountAmount',
        'finalAmount',
      ])
        BigInt.tryParse('${data[key]}'),
    ];
    if (version != 2 || amounts.any((n) => n == null || n < BigInt.zero)) {
      _invalid();
    }
    final [service, extra, original, serviceNet, extraNet, discount, net] =
        amounts.cast<BigInt>();
    final bps = asInt(data['discountBps']);
    if (bps < 1 ||
        bps > 10000 ||
        original != service + extra ||
        net != serviceNet + extraNet ||
        original != discount + net ||
        serviceNet > service ||
        extraNet > extra) {
      _invalid();
    }
  }
  final String token;
  final int? finalAmount;
  Never _invalid() =>
      throw const ApiError('会员报价已变化，请刷新后重新确认', kind: ApiErrorKind.protocol);
}
