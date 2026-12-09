import 'package:uuid/uuid.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import '../../core/api/json_codec.dart';
import '../../core/config/app_config.dart';
import '../chat/chat_gift_policy.dart';
import '../orders/room_models.dart';
import '../orders/room_repository.dart';

class CompanionGift {
  const CompanionGift({
    required this.id,
    required this.name,
    this.icon = '♡',
    required this.price,
    this.sort = 0,
    this.skuCode = '',
  });

  final String id;
  final String name;
  final String icon;
  final int price;
  final int sort;
  final String skuCode;

  @override
  bool operator ==(Object other) =>
      other is CompanionGift &&
      other.id == id &&
      other.name == name &&
      other.icon == icon &&
      other.price == price &&
      other.sort == sort &&
      other.skuCode == skuCode;

  @override
  int get hashCode => Object.hash(id, name, icon, price, sort, skuCode);
}

typedef GiftIntent = ({CompanionGift gift, int quantity, String key});

final _httpIconSchemePattern = RegExp(r'^https?://', caseSensitive: false);

bool isGiftIconUrl(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return false;
  return _httpIconSchemePattern.hasMatch(trimmed) || trimmed.startsWith('/');
}

String resolveGiftIconUrl(String value, {String? apiBaseUrl}) {
  final trimmed = value.trim();
  if (_httpIconSchemePattern.hasMatch(trimmed)) return trimmed;
  final baseRaw = (apiBaseUrl ?? AppConfig.current.apiBaseUrl).trim();
  final parsedBase = Uri.tryParse(baseRaw);
  final base = parsedBase != null && parsedBase.hasScheme
      ? parsedBase
      : Uri.base.resolve(baseRaw);
  if (trimmed.startsWith('//')) {
    return '${base.scheme}:$trimmed';
  }
  if (trimmed.startsWith('/')) {
    return base.resolve(trimmed).toString();
  }
  return trimmed;
}

String formatGiftCardQuantity(int quantity) {
  if (quantity < 10000) {
    if (quantity < 1000) return '$quantity';
    final thousands = quantity ~/ 1000;
    final remainder = (quantity % 1000).toString().padLeft(3, '0');
    return '$thousands,$remainder';
  }
  final unit = quantity >= 100000000 ? 100000000 : 10000;
  final precision = quantity < unit * 100 ? 10 : 1;
  final step = unit ~/ precision;
  final scaled = quantity ~/ step;
  final approx = quantity % step != 0 ? '≈' : '';
  final suffix = unit == 100000000 ? '亿' : '万';
  final numberText = precision == 1
      ? '$scaled'
      : scaled % 10 == 0
      ? '${scaled ~/ 10}'
      : '${scaled ~/ 10}.${scaled % 10}';
  return '$approx$numberText$suffix';
}

class CompanionGifts {
  CompanionGifts(this.api);
  final ApiClient api;
  final _pending = <(String, String), GiftIntent>{};
  final _pendingRoomGifts = <(String, int, String), PendingRoomGiftCommand>{};

  GiftIntent? pending(String sender, String receiver) =>
      _pending[(sender, receiver)];

  PendingRoomGiftCommand? pendingRoomGift(
    String sender,
    int sessionGeneration,
    String chatRoomId,
  ) => _pendingRoomGifts[(sender, sessionGeneration, chatRoomId)];

  void savePendingRoomGift(
    String sender,
    int sessionGeneration,
    PendingRoomGiftCommand command,
  ) {
    final key = (sender, sessionGeneration, command.chatRoomId);
    final prior = _pendingRoomGifts[key];
    if (prior != null && prior.idempotencyKey != command.idempotencyKey) {
      throw const ApiError('原赠礼仍待确认，请先处理', kind: ApiErrorKind.business);
    }
    _pendingRoomGifts[key] = command;
  }

  void clearPendingRoomGift(
    String sender,
    int sessionGeneration,
    String chatRoomId,
  ) {
    _pendingRoomGifts.remove((sender, sessionGeneration, chatRoomId));
  }

  void clearAllPendingRoomGifts() {
    _pendingRoomGifts.clear();
  }

  Future<List<RoomGiftRecipient>> roomRecipients(String chatRoomId) async {
    final raw = await api.get<dynamic>(
      '/client/gift/room-recipients',
      query: {'chatRoomId': chatRoomId},
    );
    if (raw is! List) return const [];
    final items = <RoomGiftRecipient>[];
    for (final row in raw.whereType<Map>()) {
      final map = asJsonMap(row);
      final userId = asId(map['userId']);
      if (userId.isEmpty) continue;
      items.add(
        RoomGiftRecipient(
          userId: userId,
          name: asString(map['name'], '房间成员'),
          avatarUrl: asString(map['avatarUrl']),
        ),
      );
    }
    return items;
  }

  Future<bool> isRoomGiftCommitted(
    String chatRoomId,
    String idempotencyKey,
  ) async {
    final raw = await api.get<dynamic>(
      '/client/gift/room-result',
      query: {'chatRoomId': chatRoomId, 'idempotencyKey': idempotencyKey},
    );
    return asBool(raw);
  }

  Future<RoomChatMessage> sendRoomGift(PendingRoomGiftCommand command) async {
    final dto = asJsonMap(
      await api.post<dynamic>('/client/gift/room-send', body: command.toJson()),
    );
    final message = mapRoomChatMessage(dto);
    if (message.id.isEmpty && message.clientMessageId.isEmpty) {
      throw const ApiError('赠礼结果待确认', kind: ApiErrorKind.protocol);
    }
    return message;
  }

  Future<List<CompanionGift>> catalogue() async {
    final raw = await api.get<dynamic>('/client/gift/skus');
    if (raw is! List) {
      throw const ApiError('礼物目录加载失败', kind: ApiErrorKind.protocol);
    }
    final indexed = <(int, CompanionGift)>[];
    for (final row in raw.whereType<Map>()) {
      final id = asId(row['id']);
      if (id.isEmpty) continue;
      final price = readFundAmount(row['faceDiamond']);
      if (price == null || price <= 0) continue;
      indexed.add((
        indexed.length,
        CompanionGift(
          id: id,
          skuCode: asString(row['skuCode']),
          name: asString(row['name'], '礼物'),
          icon: asString(row['icon'], '♡'),
          price: price,
          sort: asInt(row['sort']),
        ),
      ));
    }
    indexed.sort((a, b) {
      final bySort = a.$2.sort.compareTo(b.$2.sort);
      return bySort != 0 ? bySort : a.$1.compareTo(b.$1);
    });
    return [for (final item in indexed) item.$2];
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
