import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import 'auth_models.dart';

class ClubBrandRepository {
  ClubBrandRepository(this._api);

  final ApiClient _api;

  Future<ClubBrand> get(String tenantCode) async {
    final code = tenantCode.trim();
    final dto = await _api.get<dynamic>(
      '/client/club/brand/get',
      query: {'tenantCode': code},
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    final returnedCode = asString(json['tenantCode']);
    if (returnedCode.isEmpty || returnedCode != code) {
      throw const ApiError('无法确认店铺信息属于当前俱乐部', kind: ApiErrorKind.protocol);
    }
    return ClubBrand(
      tenantCode: returnedCode,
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
