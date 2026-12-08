import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/fund_amount.dart';
import '../../core/models.dart';
import 'catalog_mappers.dart';
import '../orders/booking_slot.dart';

class PlaymateCatalogRepository {
  PlaymateCatalogRepository(this._api, this._tenantCode);

  final ApiClient _api;
  final String _tenantCode;

  Future<({List<Companion> list, int total})> candidates({
    required String productId,
    required String skuId,
    required BookingSlot slot,
    String keyword = '',
    String status = 'ALL',
    String sort = 'RECOMMENDED',
    int pageNo = 1,
  }) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/catalog/playmate/candidate-page',
        query: {
          'tenantCode': _tenantCode,
          'productId': productId,
          'skuId': skuId,
          'startMode': slot.isImmediate ? 'INSTANT' : 'SCHEDULED',
          if (!slot.isImmediate) 'scheduledStartTime': slot.scheduledStartTime,
          if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
          'status': status,
          'sort': sort,
          'pageNo': pageNo,
          'pageSize': 15,
        },
      ),
    );
    final list = dto['list'];
    return (
      list: list is List
          ? list
                .whereType<Map>()
                .map((raw) => mapCandidate(asJsonMap(raw)))
                .toList()
          : <Companion>[],
      total: asInt(dto['total']),
    );
  }

  Future<({List<Companion> list, int total})> page({
    String? keyword,
    String? availability,
    String gameCode = '',
    int pageNo = 1,
    int pageSize = 50,
    String sort = 'RECOMMENDED',
  }) async {
    final dto = await _api.get<dynamic>(
      '/client/playmate/page',
      query: {
        'tenantCode': _tenantCode,
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
        if (gameCode.isNotEmpty) 'gameCode': gameCode,
        if (availability != null && availability.isNotEmpty)
          'availability': availability,
        'sort': sort,
        'pageNo': pageNo,
        'pageSize': pageSize,
      },
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    final list = json['list'];
    return (
      list: list is List
          ? list
                .whereType<Map>()
                .map((item) => mapPlaymate(asJsonMap(item)))
                .toList()
          : const <Companion>[],
      total: asInt(json['total']),
    );
  }

  Future<Map<String, String>> games() async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/playmate/filter-options',
        query: {'tenantCode': _tenantCode},
        options: const HttpRequestOptions(auth: false),
      ),
    );
    if (dto['gameOptions'] is! List) {
      throw const ApiError('游戏筛选暂不可用', kind: ApiErrorKind.protocol);
    }
    return _options(dto['gameOptions']);
  }

  Future<PlaymateServicePage> services(
    String profileId, {
    String productId = '',
    String keyword = '',
    String gameCode = '',
    String category = '',
    String sort = 'RECOMMENDED',
    int pageNo = 1,
  }) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/playmate/services/page',
        query: {
          'tenantCode': _tenantCode,
          'playmateProfileId': profileId,
          if (productId.isNotEmpty) 'productId': productId,
          if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
          if (gameCode.isNotEmpty) 'gameCode': gameCode,
          if (category.isNotEmpty) 'category': category,
          'sort': sort,
          'pageNo': pageNo,
          'pageSize': productId.isEmpty ? 10 : 1,
        },
      ),
    );
    final rows = dto['list'];
    if (rows is! List || dto['total'] == null) {
      throw const ApiError('陪玩服务列表加载失败，请重试', kind: ApiErrorKind.protocol);
    }
    final featured = asId(dto['featuredServiceId']);
    return PlaymateServicePage(
      list: [
        for (final row in rows.whereType<Map>())
          _mapOffer(asJsonMap(row), featured),
      ],
      total: asInt(dto['total']),
      games: _options(dto['gameOptions']),
      categories: _options(dto['categoryOptions']),
      referencePrice: readFundAmount(dto['referencePrice']),
    );
  }

  Future<Map<String, dynamic>> _profile(String id) async {
    final dto = asJsonMap(
      await _api.get<dynamic>(
        '/client/playmate/get',
        query: {'tenantCode': _tenantCode, 'id': id},
      ),
    );
    if (asId(dto['playmateProfileId']) != id) {
      throw const ApiError('陪玩资料已变更，请重新进入', kind: ApiErrorKind.protocol);
    }
    return dto;
  }

  Future<Companion> get(String id) async =>
      mapPlaymate(await _profile(id), detailsLoaded: true);

  Future<Companion> bookingProfile(String profileId, ClubService detail) async {
    late final Map<String, dynamic> profile;
    late final PlaymateServicePage page;
    await Future.wait<void>([
      _profile(profileId).then((value) {
        profile = value;
      }),
      services(profileId, productId: detail.id).then((value) {
        page = value;
      }),
    ]);
    final offer = page.list.where((s) => s.id == detail.id).firstOrNull;
    if (offer == null ||
        !asStringList(profile['serviceIds']).contains(detail.id)) {
      throw const ApiError('TA已下架此服务，请返回选择其他服务', kind: ApiErrorKind.business);
    }
    if (offer.productDefinitionVersion != detail.productDefinitionVersion) {
      throw const ApiError('服务内容已更新，请重新查看', kind: ApiErrorKind.business);
    }
    final eligibleIds = detail.skus
        .where((s) => s.available && s.members == 1)
        .map((s) => s.id)
        .toSet();
    final quotes = {
      for (final sku in offer.skus)
        if (eligibleIds.contains(sku.id)) '${detail.id}:${sku.id}': sku.price,
    };
    if (quotes.isEmpty) {
      throw const ApiError(
        'TA暂无此服务的有效规格报价，请返回重新选择',
        kind: ApiErrorKind.business,
      );
    }
    return mapPlaymate({
      ...profile,
      'serviceIds': [detail.id],
      'skuPrices': quotes,
    }, detailsLoaded: true);
  }
}

class PlaymateServicePage {
  const PlaymateServicePage({
    required this.list,
    required this.total,
    required this.games,
    required this.categories,
    this.referencePrice,
  });
  final List<ClubService> list;
  final int total;
  final int? referencePrice;
  final Map<String, String> games, categories;
}

Map<String, String> _options(dynamic raw) => {
  if (raw is List)
    for (final option in raw.whereType<Map>())
      if (asId(option['id']).isNotEmpty && asString(option['name']).isNotEmpty)
        asId(option['id']): asString(option['name']),
};

ClubService _mapOffer(Map<String, dynamic> row, String featured) {
  final id = asId(row['productId']);
  if (id.isEmpty) throw const ApiError('服务缺少商品编号', kind: ApiErrorKind.protocol);
  final price = readFundAmount(row['minSalePrice']);
  final games = row['applicableGames'];
  final game = games is List ? games.whereType<Map>().firstOrNull : null;
  final skus = <ServiceSku>[];
  if (row['skus'] case final List items) {
    for (final sku in items.whereType<Map>()) {
      if (!asBool(sku['enabled'], true) || asInt(sku['memberCount'], 1) != 1) {
        continue;
      }
      final quote = readFundAmount(sku['playmatePrice'] ?? sku['salePrice']);
      final skuId = asId(sku['skuId']);
      if (quote != null && quote >= 0 && skuId.isNotEmpty) {
        skus.add(
          ServiceSku(
            id: skuId,
            name: asString(sku['skuName']),
            description: asString(sku['unitLabel']),
            durationMinutes: 0,
            price: quote,
          ),
        );
      }
    }
  }
  return ClubService(
    id: id,
    name: asString(row['displayName'], '未命名服务'),
    shortDescription: asString(row['subtitle'], asString(row['gameplay'])),
    description: asString(row['serviceContent']),
    coverUrl: asString(row['mainImageUrl']),
    game: asString(game?['gameName'], '不限游戏'),
    gameCode: asString(game?['gameCode']),
    category: asString(
      row['storeCategoryName'],
      asString(row['sourceSpuName'], '服务'),
    ),
    startingPrice: price ?? 0,
    priceAvailable: price != null,
    featured: id == featured,
    soldCount: int.tryParse(asString(row['sales'])),
    productDefinitionVersion: int.tryParse(
      asString(row['publicationRevision']),
    ),
    tags: asStringList(row['featureTags']),
    skus: skus,
    schedule: const [],
    requirementLabels: const [],
    detailsLoaded: false,
  );
}

Companion mapCandidate(Map<String, dynamic> dto) {
  final onlineStatus = asString(dto['onlineStatus']);
  final online =
      asBool(dto['online']) ||
      asBool(dto['availableNow']) ||
      onlineStatus.startsWith('ONLINE_');
  final busy =
      asBool(dto['busy']) ||
      onlineStatus == 'ONLINE_BUSY' ||
      (online && dto['availableNow'] == false);
  final skuId = asId(dto['skuId']);
  final price = readFundAmount(dto['skuPrice']);
  return Companion(
    id: asId(dto['id']),
    playmateProfileId: asId(dto['id']),
    userId: asId(dto['userId']),
    name: asString(dto['displayName'], '陪玩师'),
    avatarUrl: asString(dto['avatarUrl']),
    games: const [],
    specialties: asStringList(dto['tags']),
    intro: asString(dto['intro']),
    rating: asDouble(dto['rating']),
    orders: asInt(dto['completedOrderCount']),
    hourlyPrice: 0,
    skuPrices: skuId.isNotEmpty && price != null && price.isFinite && price >= 0
        ? {skuId: price.toInt()}
        : const {},
    scheduledSlotAvailable: dto['scheduledSlotAvailable'] is bool
        ? dto['scheduledSlotAvailable'] as bool
        : null,
    availability: busy
        ? CompanionAvailability.busy
        : online
        ? CompanionAvailability.online
        : CompanionAvailability.offline,
  );
}
