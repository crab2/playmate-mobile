import '../../core/api/api_client.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import 'auth_models.dart';

class ClubBrandRepository {
  ClubBrandRepository(this._api);

  final ApiClient _api;

  Future<ClubBrand> get(String tenantCode) async {
    final dto = await _api.get<dynamic>(
      '/client/club/brand/get',
      query: {'tenantCode': tenantCode},
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    return ClubBrand(
      tenantCode: asString(json['tenantCode'], tenantCode),
      tenantName: asString(json['tenantName']),
      tenantShortName: asString(json['tenantShortName']),
      brandSlogan: asString(json['brandSlogan']),
      brandThemeColor: asString(json['brandThemeColor'], '#D9FF55'),
      brandLogoUrl: asString(json['brandLogoUrl']),
      status: json['status'] is num ? (json['status'] as num).toInt() : null,
      playerCount: asInt(json['playerCount']),
      playmateCount: asInt(json['playmateCount']),
    );
  }
}
