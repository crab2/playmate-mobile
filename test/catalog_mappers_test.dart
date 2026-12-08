import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';

void main() {
  test('orderFields 缺省必填，并按 sort 排序', () {
    final service = mapCatalogService({
      'id': 'svc-1',
      'displayName': '测试护航',
      'orderFields': [
        {
          'key': 'gameName',
          'label': '游戏昵称',
          'type': 'TEXT',
          'sort': 20,
        },
        {
          'key': 'server',
          'label': '游戏区服',
          'type': 'SELECT',
          'sort': 10,
          'options': [
            {'value': 'WECHAT', 'label': '微信区'},
            {'value': 'QQ', 'label': 'QQ区'},
          ],
        },
      ],
    });

    expect(service.requirementFields.map((item) => item.key), [
      'server',
      'gameName',
    ]);
    expect(service.requirementFields.first.type, 'SELECT');
    expect(service.requirementFields.first.options, ['微信区', 'QQ区']);
    expect(service.requirementFields.every((item) => item.required), isTrue);
  });

  test('MULTI_SELECT 与对象标签都能映射', () {
    final service = mapCatalogService({
      'id': 'svc-2',
      'displayName': '测试护航',
      'tags': [
        {'label': '全程语音'},
        '报点清晰',
      ],
      'orderFields': [
        {
          'fieldKey': 'focus',
          'label': '希望重点关注',
          'type': 'MULTI_SELECT',
          'required': false,
          'options': ['意识报点', {'label': '沟通配合', 'value': 'COMMS'}],
        },
      ],
    });

    expect(service.tags, ['全程语音', '报点清晰']);
    expect(service.requirementFields.single.type, 'MULTI_SELECT');
    expect(service.requirementFields.single.required, isFalse);
    expect(service.requirementFields.single.options, ['意识报点', '沟通配合']);
  });
}
