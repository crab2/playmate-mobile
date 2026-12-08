import '../../core/api/api_client.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import '../../core/models.dart';
import 'catalog_mappers.dart';

class HomeRepository {
  HomeRepository(this._api, this._tenantCode);

  final ApiClient _api;
  final String _tenantCode;

  Future<List<HomeBanner>> banners() async {
    final dto = await _api.get<dynamic>(
      '/client/banner/list',
      query: {'tenantCode': _tenantCode},
      options: const HttpRequestOptions(auth: false),
    );
    if (dto is! List) return const [];
    return [
      for (var i = 0; i < dto.length; i++)
        if (dto[i] is Map) mapHomeBanner(asJsonMap(dto[i]), i),
    ];
  }

  Future<List<ClubService>> featuredServices() async {
    final dto = await _api.get<dynamic>(
      '/client/featured-service/list',
      query: {'tenantCode': _tenantCode},
      options: const HttpRequestOptions(auth: false),
    );
    final services = asJsonMap(dto)['services'];
    if (services is! List) return const [];
    return services
        .whereType<Map>()
        .map((item) => mapFeaturedService(asJsonMap(item)))
        .toList();
  }

  Future<List<Companion>> starPlaymates() async {
    final dto = await _api.get<dynamic>(
      '/client/star-playmate/list',
      query: {'tenantCode': _tenantCode},
      options: const HttpRequestOptions(auth: false),
    );
    if (dto is! List) return const [];
    return dto
        .whereType<Map>()
        .map((item) => mapPlaymate(asJsonMap(item)))
        .toList();
  }
}
