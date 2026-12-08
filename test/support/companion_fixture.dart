Map<String, dynamic> companionDto({
  String id = 'coach-1',
  String userId = 'coach-user',
  String name = '测试陪玩',
  bool online = true,
  bool busy = false,
  List<String> serviceIds = const ['1938475629384756293'],
}) => {
  'playmateProfileId': id,
  'userId': userId,
  'nickname': name,
  'online': online,
  'busy': busy,
  'gameScopeNames': ['测试游戏'],
  'intro': '耐心沟通，全程本人参与',
  'tags': ['清晰报点', '耐心沟通'],
  'totalRating': 4.98,
  'totalOrders': 216,
  'minimumPrice': '96',
  'serviceIds': serviceIds,
  'featuredServiceId': serviceIds.firstOrNull,
  'skuPrices': {'sku-60': '96', 'sku-120': '173'},
  'schedule': {
    for (final day in ['周一', '周二', '周三', '周四', '周五', '周六', '周日'])
      day: ['上午', '下午', '夜晚'],
  },
  'nextWeekSchedule': {
    for (final day in ['周一', '周二', '周三', '周四', '周五', '周六', '周日'])
      day: ['上午', '下午', '夜晚'],
  },
};

const testCompanionProductId = '1938475629384756293';
Map<String, dynamic> companionOffersDto({
  bool detail = false,
  String id = testCompanionProductId,
  String title = '双人组队',
  int total = 1,
}) => {
  'pageNo': 1,
  'total': total,
  'featuredServiceId': id,
  'referencePrice': 96,
  'gameOptions': [
    {'id': 'GAME', 'name': '测试游戏'},
  ],
  'categoryOptions': [
    {'id': 'team', 'name': '组队'},
  ],
  'list': [
    if (total > 0)
      {
        'productId': id,
        'displayName': title,
        'minSalePrice': '96',
        'sales': 34,
        'applicableGames': [
          {'gameCode': 'GAME', 'gameName': '测试游戏'},
        ],
        if (detail)
          'skus': [
            {
              'skuId': 'sku-60',
              'playmatePrice': '96',
              'memberCount': 1,
              'enabled': 1,
            },
            {
              'skuId': 'sku-120',
              'playmatePrice': '173',
              'memberCount': 1,
              'enabled': 1,
            },
          ],
      },
  ],
};
