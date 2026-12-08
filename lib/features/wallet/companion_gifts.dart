import 'package:uuid/uuid.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import '../../core/api/json_codec.dart';

typedef CompanionGift = ({String id, String name, int price});
typedef GiftIntent = ({CompanionGift gift, int quantity, String key});

class CompanionGifts {
  CompanionGifts(this.api);
  final ApiClient api;
  final _pending = <(String, String), GiftIntent>{};
  GiftIntent? pending(String sender, String receiver) =>
      _pending[(sender, receiver)];

  Future<List<CompanionGift>> catalogue() async {
    final raw = await api.get<dynamic>('/client/gift/skus');
    if (raw is! List) {
      throw const ApiError('礼物目录加载失败', kind: ApiErrorKind.protocol);
    }
    return [
      for (final row in raw.whereType<Map>())
        if (asId(row['id']).isNotEmpty)
          if (readFundAmount(row['faceDiamond']) case final int price
              when price > 0)
            (
              id: asId(row['id']),
              name: asString(row['name'], '礼物'),
              price: price,
            ),
    ];
  }

  Future<int?> send({
    required String sender,
    required String receiver,
    required CompanionGift gift,
    required int quantity,
  }) async {
    final scope = (sender, receiver);
    final request = _pending[scope] ??= (
      gift: gift,
      quantity: quantity,
      key: const Uuid().v4(),
    );
    try {
      final dto = asJsonMap(
        await api.post<dynamic>(
          '/client/gift/send',
          body: {
            'receiverPlaymateUserId': receiver,
            'skuId': request.gift.id,
            'quantity': request.quantity,
            'idempotencyKey': request.key,
            'ackConfirmed': true,
          },
        ),
      );
      if (asId(dto['giftNo']).isEmpty ||
          asId(dto['receiverPlaymateUserId']) != receiver ||
          asId(dto['skuId']) != request.gift.id) {
        throw const ApiError('赠礼结果待确认', kind: ApiErrorKind.protocol);
      }
      final balance = readFundAmount(dto['balanceAfter']);
      _pending.remove(scope);
      return balance;
    } on ApiError catch (error) {
      if (error.kind == ApiErrorKind.business ||
          error.kind == ApiErrorKind.forbidden) {
        _pending.remove(scope);
      }
      rethrow;
    }
  }
}
