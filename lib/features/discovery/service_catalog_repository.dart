import '../../core/api/api_client.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import '../../core/models.dart';
import 'catalog_mappers.dart';
import '../../core/api/api_error.dart';

typedef ServiceFilters = ({
  Map<String, String> games,
  Map<String, String> categories,
});

class ServiceCatalogRepository {
  ServiceCatalogRepository(this._api, this._tenantCode);

  final ApiClient _api;
  final String _tenantCode;

  Future<ServiceFilters> filters() async {
    final data = asJsonMap(
      await _api.get<dynamic>(
        '/client/catalog/service/filter-options',
        query: {'tenantCode': _tenantCode},
        options: const HttpRequestOptions(auth: false),
      ),
    );
    if (data['gameOptions'] is! List || data['categoryOptions'] is! List) {
      throw const ApiError('服务筛选项未完整返回', kind: ApiErrorKind.protocol);
    }
    final games = <String, String>{}, categories = <String, String>{};
    for (final row in (data['gameOptions'] as List).whereType<Map>()) {
      final code = asId(row['gameCode']);
      if (code.isNotEmpty && code != 'ALL') {
        games[code] = asString(row['gameName'], code);
      }
    }
    for (final row in (data['categoryOptions'] as List).whereType<Map>()) {
      final store = asId(row['storeCategoryId']),
          code = asId(row['categoryCode']);
      final label = asString(row['categoryName'], code);
      if (label.isNotEmpty && (store.isNotEmpty || code.isNotEmpty)) {
        categories[store.isNotEmpty ? 'store:$store' : 'code:$code'] = label;
      }
    }
    return (games: games, categories: categories);
  }

  Future<({List<ClubService> list, int total})> page({
    String? keyword,
    String? gameCode,
    String category = '',
    List<String> featureTags = const [],
    int pageNo = 1,
    int pageSize = 50,
    String sort = 'RECOMMENDED',
  }) async {
    final dto = await _api.get<dynamic>(
      '/client/catalog/service/page',
      query: {
        'tenantCode': _tenantCode,
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
        if (gameCode != null && gameCode.isNotEmpty) 'gameCode': gameCode,
        if (category.startsWith('store:'))
          'storeCategoryId': category.substring(6),
        if (category.startsWith('code:')) 'categoryCode': category.substring(5),
        if (featureTags.length == 1) 'featureTag': featureTags.single,
        if (featureTags.isNotEmpty) 'featureTags': featureTags,
        'sort': sort,
        'pageNo': pageNo,
        'pageSize': pageSize,
      },
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    final list = json['list'];
    final total = int.tryParse('${json['total']}');
    if (list is! List || total == null || total < 0) {
      throw const ApiError('服务列表未完整返回，请重试', kind: ApiErrorKind.protocol);
    }
    return (
      list: list
          .whereType<Map>()
          .map((row) => mapCatalogService(asJsonMap(row)))
          .toList(),
      total: total,
    );
  }

  Future<ClubService> get(String id) async {
    final dto = await _api.get<dynamic>(
      '/client/catalog/service/get',
      query: {'tenantCode': _tenantCode, 'id': id},
      options: const HttpRequestOptions(auth: false),
    );
    final detail = mapCatalogService(asJsonMap(dto));
    if (detail.id != id || !detail.detailsLoaded) {
      throw const ApiError('服务详情未完整返回，请刷新重试', kind: ApiErrorKind.protocol);
    }
    return detail;
  }
}
