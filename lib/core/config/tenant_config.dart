class TenantCurrency {
  const TenantCurrency({
    required this.name,
    required this.unit,
    required this.perCny,
  });

  final String name;
  final String unit;
  final int perCny;

  TenantCurrency copyWith({String? name, String? unit, int? perCny}) {
    return TenantCurrency(
      name: name ?? this.name,
      unit: unit ?? this.unit,
      perCny: perCny ?? this.perCny,
    );
  }
}

class TenantConfig {
  const TenantConfig({
    required this.tenantCode,
    required this.clubName,
    required this.brandName,
    required this.playerCurrency,
    required this.coachCurrency,
    required this.playerRegisterEnabled,
    required this.coachApplicationEnabled,
    required this.rechargeEnabled,
  });

  final String tenantCode;
  final String clubName;
  final String brandName;
  final TenantCurrency playerCurrency;
  final TenantCurrency coachCurrency;
  final bool playerRegisterEnabled;
  final bool coachApplicationEnabled;
  final bool rechargeEnabled;

  static const packaged = TenantConfig(
    tenantCode: 'CJZQ',
    clubName: '起源电竞俱乐部',
    brandName: '起源电竞馆',
    playerCurrency: TenantCurrency(name: '钻石', unit: '钻石', perCny: 1),
    coachCurrency: TenantCurrency(name: '猫粮', unit: '猫粮', perCny: 100),
    playerRegisterEnabled: true,
    coachApplicationEnabled: true,
    rechargeEnabled: true,
  );

  TenantConfig withTenantCode(String tenantCode) {
    return TenantConfig(
      tenantCode: tenantCode,
      clubName: clubName,
      brandName: brandName,
      playerCurrency: playerCurrency,
      coachCurrency: coachCurrency,
      playerRegisterEnabled: playerRegisterEnabled,
      coachApplicationEnabled: coachApplicationEnabled,
      rechargeEnabled: rechargeEnabled,
    );
  }

  TenantConfig mergeBillingUnit({
    String? playerCurrencyName,
    String? providerCurrencyName,
    int? unitsPerCny,
  }) {
    return TenantConfig(
      tenantCode: tenantCode,
      clubName: clubName,
      brandName: brandName,
      playerCurrency: playerCurrency.copyWith(
        name: _present(playerCurrencyName),
        unit: _present(playerCurrencyName),
        perCny: unitsPerCny,
      ),
      coachCurrency: coachCurrency.copyWith(
        name: _present(providerCurrencyName),
        unit: _present(providerCurrencyName),
        perCny: unitsPerCny,
      ),
      playerRegisterEnabled: playerRegisterEnabled,
      coachApplicationEnabled: coachApplicationEnabled,
      rechargeEnabled: rechargeEnabled,
    );
  }
}

String? _present(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? null : text;
}
