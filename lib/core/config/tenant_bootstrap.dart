import '../api/api_client.dart';
import '../api/http_transport.dart';
import '../api/json_codec.dart';
import 'tenant_config.dart';

class TenantBootstrap {
  TenantBootstrap(this._api);

  final ApiClient _api;

  Future<TenantConfig> load(TenantConfig packaged) async {
    final dto = await _api.get<dynamic>(
      '/client/club/billing-unit/get',
      query: {'tenantCode': packaged.tenantCode},
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    final units = asInt(json['unitsPerCny']);
    return packaged.mergeBillingUnit(
      playerCurrencyName: asString(json['playerCurrencyName']),
      providerCurrencyName: asString(json['providerCurrencyName']),
      unitsPerCny: units > 0 ? units : null,
    );
  }
}
