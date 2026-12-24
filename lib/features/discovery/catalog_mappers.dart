import '../../core/api/api_error.dart';
import 'published_service.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/fund_amount.dart';
import '../../core/models.dart';

HomeBanner mapHomeBanner(Map<String, dynamic> dto, int index) {
  return HomeBanner(
    id: asId(dto['id'], 'banner-${index + 1}'),
    imageUrl: asString(dto['imageUrl']),
    tag: asString(dto['tag']),
    title: asString(dto['title']),
    content: asString(dto['content']),
    jumpType: asString(dto['jumpType']),
    targetTag: asString(dto['targetTag']),
    targetTags: asStringList(dto['targetTags']).toSet().toList(),
    targetId: asId(dto['targetId']),
    externalUrl: asString(dto['externalUrl']),
  );
}

ClubService mapFeaturedService(Map<String, dynamic> dto) {
  final id = asId(dto['productId'], asId(dto['sourceServiceCode'], 'featured'));
  final games = _games(dto['applicableGames']);
  final game = games.isNotEmpty
      ? games.first.$2
      : asString(dto['sourceSpuName'], '不限游戏');
  final title = asString(dto['displayName'], '未命名服务');
  final subtitle = asString(dto['subtitle'], asString(dto['serviceContent']));
  final price = asInt(dto['minSalePrice']);
  final cover = asString(dto['mainImageUrl']);
  return ClubService(
    id: id,
    name: title,
    shortDescription: subtitle.isEmpty ? title : subtitle,
    description: asString(dto['serviceContent'], subtitle),
    coverAsset: '',
    coverUrl: cover,
    game: game,
    gameCode: games.isNotEmpty ? games.first.$1 : '',
    category: asString(
      dto['storeCategoryName'],
      asString(dto['sourceSpuName'], '服务项目'),
    ),
    startingPrice: price,
    tags: asStringList(dto['featureTags']),
    skus: [
      ServiceSku(
        id: '$id-min',
        name: asInt(dto['skuCount']) > 1 ? '多规格可选' : '基础规格',
        description: '按所选规格',
        durationMinutes: 60,
        price: price,
      ),
    ],
    schedule: const [],
    requirementLabels: const [],
    detailsLoaded: false,
  );
}

ClubService mapCatalogService(Map<String, dynamic> dto) {
  final id = asId(dto['id']);
  final definition = asJsonMap(dto['productDefinition']);
  final contract = asInt(dto['orderContractVersion']);
  final published = definition.isEmpty
      ? null
      : PublishedService(definition, id, {
          for (final row in (dto['skus'] as List? ?? []).whereType<Map>())
            if (row['adjustable'] == true) asId(row['id']),
        });
  if ((published != null && contract < 2) ||
      (published == null &&
          (contract >= 2 || dto['publicationRevision'] != null))) {
    throw const ApiError('商品发布资料不完整，请重新加载', kind: ApiErrorKind.protocol);
  }
  final display = asJsonMap(definition['display']);
  final games = _games(dto['applicableGames']);
  final title = asString(
    definition['name'],
    asString(dto['displayName'], '未命名服务'),
  );
  final description = published?.intro ?? asString(dto['description']);
  final fields = _mapRequirementFields(
    dto['orderFields'] ?? dto['requirementFields'],
  );
  final skus =
      published?.skus ??
      (dto['skus'] as List? ?? [])
          .whereType<Map>()
          .map((v) => mapCatalogSku(asJsonMap(v)))
          .where((sku) => sku.available)
          .toList();
  final minPrice =
      readFundAmount(dto['minimumPrice']) ??
      skus
          .map((s) => s.price)
          .fold<int?>(null, (a, b) => a == null || b < a ? b : a);
  return ClubService(
    id: id,
    name: title,
    shortDescription: published != null
        ? asString(display['subtitle'])
        : asString(dto['subtitle'], description),
    description: description,
    coverUrl: published != null
        ? asString(display['cover'])
        : asString(
            dto['coverUrl'],
            asString(asJsonMap(dto['coverImage'])['url']),
          ),
    game: asString(
      definition['gameName'],
      asString(dto['gameName'], games.isNotEmpty ? games.first.$2 : ''),
    ),
    gameCode: asId(
      definition['gameId'],
      asId(dto['gameCode'], games.isNotEmpty ? games.first.$1 : ''),
    ),
    category: asString(dto['categoryName'], asString(dto['categoryCode'])),
    categoryCode: asId(dto['categoryCode']),
    storeCategoryId: asId(dto['storeCategoryId']),
    primaryCategory: asString(
      dto['primaryCategoryName'],
      asString(definition['spu']),
    ),
    gameplay: asString(definition['gameplay'], asString(dto['gameplay'])),
    featured: asBool(dto['featured']),
    favorited: dto['favorited'] is bool ? dto['favorited'] as bool : null,
    soldCount: int.tryParse('${dto['soldCount']}'),
    startingPrice: minPrice ?? 0,
    priceAvailable: minPrice != null,
    tags: asStringList(published != null ? display['tags'] : dto['tags']),
    skus: published == null && dto['skus'] == null
        ? [
            ServiceSku(
              id: asId(dto['minimumPriceSkuId']),
              name: '起价规格',
              description: '',
              durationMinutes: 0,
              price: minPrice ?? 0,
              available: false,
            ),
          ]
        : skus,
    schedule: const [],
    requirementLabels: fields.map((item) => item.label).toList(),
    requirementFields: fields,
    requirementSchemaVersion: int.tryParse(
      '${dto['requirementSchemaVersion']}',
    ),
    instantAvailable: asBool(dto['instantAvailable'], true),
    detailsLoaded: published != null || dto['skus'] is List,
    specificationOrder: published?.order ?? const [],
    productDefinitionVersion: published?.revision,
    quantityPolicy: published?.quantity,
    orderContractVersion: contract,
  );
}

List<ServiceRequirementField> _mapRequirementFields(dynamic raw) {
  if (raw is! List) return const [];
  final mapped = <({int sort, ServiceRequirementField field})>[];
  for (var index = 0; index < raw.length; index++) {
    final item = raw[index];
    if (item is! Map) continue;
    final json = asJsonMap(item);
    final choices = <String, String>{};
    for (final option in json['options'] as List? ?? []) {
      final value = asString(option is Map ? option['value'] : option);
      final label = asString(option is Map ? option['label'] : option, value);
      if (value.isNotEmpty) choices[value] = label;
    }
    final options = choices.values.toList();
    final key = asString(
      json['key'],
      asString(
        json['fieldKey'],
        asString(json['code'], asString(json['name'], asString(json['label']))),
      ),
    );
    final label = asString(json['label'], asString(json['name'], key));
    if (key.isEmpty || label.isEmpty) continue;
    mapped.add((
      sort: asInt(json['sort'], index),
      field: ServiceRequirementField(
        key: key,
        label: key == 'serviceRequirements'
            ? '需求说明'
            : key == 'dispatchRequirements'
            ? '派单要求'
            : label,
        type: _mapOrderFieldType(asString(json['type'], 'TEXT'), options),
        required:
            key != 'serviceRequirements' && asBool(json['required'], true),
        placeholder: asString(json['placeholder']),
        options: options,
        optionValues: choices.keys.toList(),
        validationPattern: asString(json['validationPattern']),
        maxLength: json['maxLength'] is num
            ? (json['maxLength'] as num).toInt()
            : null,
      ),
    ));
  }
  mapped.sort((left, right) => left.sort.compareTo(right.sort));
  return mapped.map((item) => item.field).toList();
}

String _mapOrderFieldType(String type, List<String> options) {
  final normalized = type.toUpperCase();
  if (normalized == 'SELECT') return 'SELECT';
  if (normalized == 'MULTI_SELECT' ||
      normalized == 'MULTI-SELECT' ||
      normalized == 'CHECKBOX') {
    return 'MULTI_SELECT';
  }
  if (normalized == 'BOOLEAN') return 'BOOLEAN';
  if (normalized == 'TEXTAREA') return 'TEXTAREA';
  if (normalized == 'NUMBER') return 'NUMBER';
  if (normalized == 'DATETIME' || normalized == 'DATE_TIME') return 'DATETIME';
  return 'TEXT';
}

ServiceSku mapCatalogSku(Map<String, dynamic> dto) {
  final minutes = asInt(dto['durationMinutes']);
  final unit = asString(dto['unitDisplayName'], '规格');
  final duration = minutes > 0
      ? (minutes % 60 == 0 ? '${minutes ~/ 60}小时' : '$minutes分钟')
      : unit;
  return ServiceSku(
    id: asId(dto['id']),
    name: asString(dto['skuName'], unit),
    description: duration,
    durationMinutes: minutes > 0 ? minutes : 60,
    unit: unit,
    price: readFundAmount(dto['price']) ?? 0,
    available:
        asId(dto['id']).isNotEmpty &&
        asBool(dto['enabled'], true) &&
        (readFundAmount(dto['price']) ?? -1) >= 0,
  );
}

Companion mapPlaymate(Map<String, dynamic> dto, {bool detailsLoaded = false}) {
  final id = asId(dto['playmateProfileId']);
  if (id.isEmpty) {
    throw const ApiError('陪玩资料缺少档案编号，请刷新', kind: ApiErrorKind.protocol);
  }
  final games = asStringList(dto['gameScopeNames']);
  final gameCodes =
      (dto['gameScope'] as List?)
          ?.map((item) => asString(item))
          .where((item) => item.isNotEmpty)
          .toList() ??
      const <String>[];
  final resolvedGames = games.isNotEmpty ? games : gameCodes;
  final referencePrice = readFundAmount(dto['minimumPrice']);
  final busy = dto['busy'] is bool
      ? dto['busy'] as bool
      : asInt(dto['orderStatus']) == 2 ||
            asString(dto['clientStatusText']).contains('忙') ||
            asString(dto['clientStatusText']).contains('暂停');
  final online = dto['online'] is bool
      ? dto['online'] == true
      : asInt(dto['orderStatus']) == 1 || busy;
  final portrait = asString(dto['artPhotoMainUrl'], asString(dto['avatar']));
  final schedule = <String>[];
  final week = dto['schedule'];
  if (week is Map) {
    week.forEach((day, slots) {
      if (slots is List && slots.isNotEmpty) {
        schedule.add(
          '$day ${slots.map((item) => asString(item)).where((item) => item.isNotEmpty).join(' / ')}',
        );
      }
    });
  }
  return Companion(
    id: id,
    playmateProfileId: id,
    name: asString(dto['nickname'], '未命名陪玩师'),
    avatarAsset: '',
    avatarUrl: portrait,
    games: resolvedGames.isEmpty ? const ['不限游戏'] : resolvedGames,
    specialties: asStringList(dto['tags']),
    intro: asString(dto['intro'], asString(dto['signature'])),
    rating: asDouble(dto['totalRating']),
    orders: asInt(dto['totalOrders']),
    hourlyPrice: referencePrice != null && referencePrice > 0
        ? referencePrice
        : null,
    gallery: {
      asString(dto['artPhotoMainUrl']),
      ...asStringList(dto['artPhotoUrls']),
    }.where((url) => url.isNotEmpty).toList(),
    audioUrl: asString(dto['auditionAudioUrl']),
    videoUrl: asString(dto['introVideoUrl']),
    technicalRatings: [
      for (final item
          in (dto['technicalRatings'] as List? ?? const []).whereType<Map>())
        if (asString(item['levelName']).isNotEmpty)
          [
            asString(item['gameName']),
            asString(item['levelName']),
          ].where((s) => s.isNotEmpty).join(' · '),
    ],
    followed: dto['followed'] is bool ? dto['followed'] as bool : null,
    punctualityRate: double.tryParse(asString(dto['punctualityRate'])),
    repurchaseRate: double.tryParse(asString(dto['repurchaseRate'])),
    availability: !online
        ? CompanionAvailability.offline
        : busy
        ? CompanionAvailability.busy
        : CompanionAvailability.online,
    scheduleLabels: schedule,
    userId: asId(dto['userId']),
    serviceIds: asStringList(dto['serviceIds']),
    featuredServiceId: asId(dto['featuredServiceId']),
    skuPrices: {
      for (final entry in asJsonMap(dto['skuPrices']).entries)
        if (readFundAmount(entry.value) case final int price when price >= 0)
          entry.key: price,
    },
    schedule: _playmateSchedule(dto['schedule']),
    nextWeekSchedule: _playmateSchedule(dto['nextWeekSchedule']),
    detailsLoaded: detailsLoaded,
  );
}

Map<String, List<String>> _playmateSchedule(dynamic raw) => {
  for (final entry in asJsonMap(raw).entries)
    entry.key: asStringList(
      entry.value,
    ).where(['凌晨', '上午', '下午', '夜晚'].contains).toSet().toList(),
};

List<(String, String)> _games(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((item) {
        final json = asJsonMap(item);
        return (
          asString(json['gameCode']),
          asString(json['gameName'], asString(json['gameCode'])),
        );
      })
      .where((item) => item.$1.isNotEmpty || item.$2.isNotEmpty)
      .toList();
}
