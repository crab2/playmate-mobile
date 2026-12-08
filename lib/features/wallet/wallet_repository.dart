import '../../core/api/api_client.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import 'membership_models.dart';

export 'membership_models.dart';

class WalletSummary {
  const WalletSummary({
    required this.fundName,
    required this.availableBalance,
    required this.frozenBalance,
    required this.balance,
    required this.unitsPerCny,
    this.displayText = '',
  });

  final String fundName;
  final int availableBalance;
  final int frozenBalance;
  final int balance;
  final int unitsPerCny;
  final String displayText;
}

typedef WalletEntry = ({
  String title,
  String detail,
  String time,
  int? change,
  String currency,
});

class WalletRepository {
  WalletRepository(this._api);

  final ApiClient _api;

  Future<MemberBenefits> memberBenefits() async {
    final dto = asJsonMap(
      await _api.get<dynamic>('/client/membership/summary'),
    );
    final member = asJsonMap(dto['summary']);
    if (member.isEmpty) {
      throw const ApiError('会员权益暂不可用', kind: ApiErrorKind.protocol);
    }
    final discount = int.tryParse('${dto['discountBps']}');
    final games = dto['gameBenefits'];
    return MemberBenefits(
      asString(member['name']),
      asString(member['badgeText']),
      [
        if (discount != null && discount >= 0 && discount < 10000)
          '订单 ${discount / 1000} 折',
        if (asInt(dto['dispatchPriority']) > 0) '优先派单',
        if (games is List)
          for (final item in games.whereType<Map>())
            if (asString(item['instruction']).isNotEmpty)
              asString(item['instruction']),
      ],
      asString(asJsonMap(dto['nextLevel'])['name']),
      growthFen: asString(member['growthExactFen']),
      thresholdFen: asString(
        asJsonMap(dto['nextLevel'])['thresholdExactFen'],
        asString(member['nextThresholdExactFen']),
      ),
    );
  }

  Future<MemberCardOverview> memberCardOverview() async {
    final dto = asJsonMap(
      await _api.get<dynamic>('/client/membership/home-overview'),
    );
    final cards = _cards(dto['deck']);
    final total = int.tryParse(asString(dto['totalCount']));
    if (total == null || total < cards.length || total > 0 && cards.isEmpty) {
      throw const ApiError('会员卡概览格式异常', kind: ApiErrorKind.protocol);
    }
    return MemberCardOverview(total, cards);
  }

  static const cardPageSize = 20;

  Future<PageResult<MemberCard>> memberCardPage(int page) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/membership/fund-page',
        query: {'pageNo': page, 'pageSize': cardPageSize},
      ),
    );
    final cards = _cards(dto['list']);
    return PageResult(list: cards, total: asInt(dto['total'], cards.length));
  }

  List<MemberCard> _cards(dynamic raw) {
    if (raw is! List || raw.any((item) => item is! Map)) {
      throw const ApiError('会员卡列表格式异常', kind: ApiErrorKind.protocol);
    }
    return [for (final item in raw) MemberCard.fromJson(asJsonMap(item))];
  }

  Future<PageResult<WalletEntry>> flows(int page) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/account/wallet/flow-page',
        query: {'pageNo': page, 'pageSize': 20, 'historyRange': 'ALL'},
      ),
    );
    final list = dto['list'];
    if (list is! List) {
      throw const ApiError('账户流水格式异常', kind: ApiErrorKind.protocol);
    }
    return PageResult(
      list: [
        for (final item in list.whereType<Map>())
          (
            title: asString(
              item['title'],
              asString(item['flowTypeName'], '账户变动'),
            ),
            detail: asString(item['description']),
            time: asString(item['occurredTime']),
            change: readFundAmount(item['changeAmount']),
            currency: asString(item['fundName']),
          ),
      ],
      total: asInt(dto['total'], list.length),
    );
  }

  Future<WalletSummary> summary() async {
    final json = asJsonMap(
      await _api.get<dynamic>('/client/account/wallet/summary'),
    );
    final conversion = asJsonMap(json['conversion']);
    final available = readFundAmount(json['availableBalance']);
    if (available == null) {
      throw const ApiError('未取得可用余额', kind: ApiErrorKind.protocol);
    }
    return WalletSummary(
      fundName: asString(json['fundName']),
      availableBalance: available,
      frozenBalance: asInt(json['frozenBalance']),
      balance: asInt(json['balance'], asInt(json['availableBalance'])),
      unitsPerCny: asInt(conversion['unitsPerCny'], 1),
      displayText: asString(conversion['displayText']),
    );
  }
}
