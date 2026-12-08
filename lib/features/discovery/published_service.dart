import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import '../../core/api/json_codec.dart';
import '../../core/models.dart';
import '../../core/purchase_quantity.dart';

Never _invalid(String message) =>
    throw ApiError(message, kind: ApiErrorKind.protocol);

List<Map<String, dynamic>> _rows(Object? value) =>
    (value as List? ?? const []).map(asJsonMap).toList();

class PublishedService {
  PublishedService(
    Map<String, dynamic> data,
    String productId,
    Set<String> adjustable,
  ) : revision = int.tryParse('${data['publicationRevision']}') ?? 0,
      quantity = PurchaseQuantity.fromJson(asJsonMap(data['quantity'])),
      order = asStringList(data['specificationOrder']),
      intro = _introduction(data) {
    if (asId(data['id']) != productId ||
        revision < 1 ||
        (data['status'] != null && data['status'] != '已上架')) {
      _invalid('服务发布信息已变化，请重新加载');
    }
    final unit = asString(asJsonMap(data['unitSnapshot'])['name']);
    final levels = {
      for (final row in _rows(asJsonMap(data['ratingSnapshot'])['levels']))
        asId(row['id']): row,
    };
    final dimensions = _rows(data['dimensions']);
    final seen = <String>{};
    for (final row in _rows(data['skus'])) {
      if (row['enabled'] != true) continue;
      final price = readFundAmount(row['price']);
      if (price == null || price <= 0) continue;
      final id = asId(row['id']);
      final members = int.tryParse('${row['people']}') ?? 0;
      final players = int.tryParse('${row['players']}') ?? 0;
      if (id.isEmpty ||
          !seen.add(id) ||
          members < 1 ||
          members > 100 ||
          players < 1 ||
          unit.isEmpty) {
        _invalid('服务规格信息不完整，请重新加载');
      }
      final options = <SkuOption>[
        (
          dimension: r'$players',
          label: '玩家人数',
          value: '$players',
          text: '$players 位',
        ),
        (
          dimension: r'$people',
          label: '陪玩人数',
          value: '$members',
          text: '$members 位',
        ),
      ];
      if (data['ratingRequired'] == true) {
        final levelId = asId(row['levelId']);
        final level = levels[levelId];
        final name = asString(level?['name']).replaceFirst(RegExp(r'及以上$'), '');
        if (name.isEmpty ||
            asInt(level?['rank']) < 1 ||
            asId(asJsonMap(data['ratingRef'])['id']).isEmpty) {
          _invalid('服务技术等级已变化，请刷新');
        }
        options.add((
          dimension: r'$level',
          label: '最低技术等级',
          value: levelId,
          text: '$name及以上',
        ));
      }
      for (final dim in dimensions) {
        final dimId = asId(dim['id']);
        final valueId = asId(asJsonMap(row['attributes'])[dimId]);
        final value = _rows(
          dim['values'],
        ).where((v) => asId(v['id']) == valueId).firstOrNull;
        if (value == null || valueId.isEmpty) _invalid('服务规格选项已变化，请刷新');
        options.add((
          dimension: 'spec:$dimId',
          label: asString(dim['name']),
          value: valueId,
          text: asString(value['name']),
        ));
      }
      final name = [
        '$members 位陪玩师 / $players 位玩家',
        ...options
            .skip(2)
            .map(
              (o) => o.dimension == r'$level' ? o.text : '${o.label}：${o.text}',
            ),
      ].join(' · ');
      skus.add(
        ServiceSku(
          id: id,
          name: name,
          description: name,
          unit: unit,
          introduction: asString(row['introductionMarkdown']),
          price: price,
          durationMinutes: 0,
          members: members,
          players: players,
          adjustable: members == 1 && adjustable.contains(id),
          options: options,
        ),
      );
    }
  }
  final int revision;
  final PurchaseQuantity quantity;
  final List<String> order;
  final List<ServiceSku> skus = [];
  final String intro;

  static String _introduction(Map<String, dynamic> data) {
    if (data.containsKey('introductionMarkdown')) {
      return asString(data['introductionMarkdown']);
    }
    final delivery = asJsonMap(data['delivery']);
    return [
      data['content'],
      data['conditions'],
      asJsonMap(data['display'])['details'],
      for (final key in ['start', 'process', 'completion', 'evaluation'])
        delivery[key],
      ...asJsonMap(delivery['aftersales']).values,
    ].map((v) => asString(v)).where((v) => v.isNotEmpty).join('\n\n');
  }
}
