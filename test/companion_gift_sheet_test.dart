import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/features/wallet/companion_gifts.dart';
import 'package:origin_club/screens/companion_detail_screen.dart';
import 'package:origin_club/screens/companion_gift_sheet.dart';
import 'package:origin_club/widgets/gift_sku_grid.dart';

import 'companion_checkout_test.dart' show pumpFlow, reveal;
import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

void main() {
  test('礼物目录解析图标、缺失图标回退♡、过滤无效项并按 sort 升序排列', () async {
    final transport = CheckoutTransport((call) {
      expect(call.path, '/client/gift/skus');
      return [
        {
          'id': 'g-car',
          'skuCode': 'CAR',
          'name': '跑车',
          'icon': 'https://cdn.example.com/gifts/car.png',
          'faceDiamond': 688,
          'sort': 20,
        },
        {
          'id': 'g-invalid-price',
          'name': '免费测试',
          'icon': '🎁',
          'faceDiamond': 0,
          'sort': 1,
        },
        {
          'id': 'g-heart',
          'skuCode': 'HEART',
          'name': '心意',
          'icon': '   ',
          'faceDiamond': 10,
          'sort': 5,
        },
        {
          'id': 'g-rose',
          'skuCode': 'ROSE',
          'name': '玫瑰',
          'icon': '🌹',
          'faceDiamond': 20,
          'sort': 5,
        },
      ];
    });

    final skus = await CompanionGifts(ApiClient(transport)).catalogue();
    expect(skus.map((item) => item.id).toList(), [
      'g-heart',
      'g-rose',
      'g-car',
    ]);
    expect(skus[0].icon, '♡');
    expect(skus[1].icon, '🌹');
    expect(skus[2].icon, 'https://cdn.example.com/gifts/car.png');
    expect(skus[2].skuCode, 'CAR');
    expect(skus[2].sort, 20);
  });

  test('礼物图标 URL 判定、相对路径解析和卡片数量格式化与 PC 一致', () {
    expect(isGiftIconUrl('https://cdn.example.com/gift.png'), isTrue);
    expect(isGiftIconUrl('HTTP://cdn.example.com/gift.png'), isTrue);
    expect(isGiftIconUrl('/gift.png'), isTrue);
    expect(isGiftIconUrl('🌹'), isFalse);
    expect(isGiftIconUrl('♡'), isFalse);
    expect(isGiftIconUrl('   '), isFalse);

    expect(
      resolveGiftIconUrl(
        '/gift.png',
        apiBaseUrl: 'https://pdev.storeteam.cn/api/',
      ),
      'https://pdev.storeteam.cn/gift.png',
    );
    expect(
      resolveGiftIconUrl(
        '//cdn.example.com/gift.png',
        apiBaseUrl: 'https://pdev.storeteam.cn/api/',
      ),
      'https://cdn.example.com/gift.png',
    );

    expect(formatGiftCardQuantity(1), '1');
    expect(formatGiftCardQuantity(52), '52');
    expect(formatGiftCardQuantity(1000), '1,000');
    expect(formatGiftCardQuantity(10000), '1万');
    expect(formatGiftCardQuantity(10006), '≈1万');
    expect(formatGiftCardQuantity(15000), '1.5万');
    expect(formatGiftCardQuantity(100000000), '1亿');
  });

  testWidgets('赠送礼物弹层展示礼物图标（URL、相对路径与文字回退）并同步选中数量', (tester) async {
    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/playmate/get':
          return companionDto();
        case '/client/playmate/services/page':
          return companionOffersDto(total: 0);
        case '/client/gift/skus':
          return [
            {
              'id': 'sku-second',
              'name': '星愿礼盒',
              'icon': '/gift.png',
              'faceDiamond': 20,
              'sort': 2,
            },
            {
              'id': 'sku-first',
              'name': '心意',
              'icon': '',
              'faceDiamond': 10,
              'sort': 1,
            },
            {
              'id': 'sku-rose',
              'name': '玫瑰花',
              'icon': '🌹',
              'faceDiamond': 50,
              'sort': 3,
            },
            {
              'id': 'sku-car',
              'name': '超跑',
              'icon': 'https://cdn.example.com/car.png',
              'faceDiamond': 688,
              'sort': 4,
            },
          ];
        case '/client/gift/send':
          return {
            'giftNo': 'GFT-100',
            'skuId': call.body['skuId'],
            'receiverPlaymateUserId': call.body['receiverPlaymateUserId'],
            'balanceAfter': 400,
          };
        default:
          throw StateError('意外请求 ${call.path}');
      }
    });

    final state = checkoutState(transport);
    await pumpFlow(
      tester,
      state,
      CompanionDetailScreen(companion: mapPlaymate(companionDto())),
    );

    final giftButton = find.text('赠送礼物');
    await reveal(tester, giftButton);
    expect(
      find.descendant(
        of: find.ancestor(of: giftButton, matching: find.byType(Row)).first,
        matching: find.byIcon(Icons.card_giftcard_rounded),
      ),
      findsOneWidget,
    );
    await tester.tap(giftButton);
    await tester.pumpAndSettle();

    // 默认选中按 sort 排第一的礼物（心意，缺省图标回退为 ♡），顶部带 × 1 角标
    expect(find.byKey(const Key('gift-option-sku-first')), findsOneWidget);
    expect(find.byKey(const Key('gift-icon-sku-first')), findsOneWidget);
    expect(find.text('♡'), findsOneWidget);
    expect(find.text('🌹'), findsOneWidget);

    // 相对路径与 HTTPS 路径使用 Image.network 并解析完整地址，图片失败时回退而不抛异常
    final relativeImage = tester.widget<Image>(
      find.descendant(
        of: find.byKey(const Key('gift-icon-sku-second')),
        matching: find.byType(Image),
      ),
    );
    expect(
      (relativeImage.image as NetworkImage).url,
      'https://pdev.storeteam.cn/gift.png',
    );
    final httpsImage = tester.widget<Image>(
      find.descendant(
        of: find.byKey(const Key('gift-icon-sku-car')),
        matching: find.byType(Image),
      ),
    );
    expect(
      (httpsImage.image as NetworkImage).url,
      'https://cdn.example.com/car.png',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('gift-icon-sku-second')),
        matching: find.byIcon(Icons.card_giftcard_rounded),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // 切换选中礼物与数量，卡片数量角标保持同步
    await tester.tap(find.byKey(const Key('gift-option-sku-rose')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      ),
      '10006',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('gift-option-sku-rose')),
        matching: find.text('≈1万'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('× 5'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('gift-option-sku-rose')),
        matching: find.text('5'),
      ),
      findsOneWidget,
    );
    expect(find.text('确认消费 250 钻石 赠送礼物'), findsOneWidget);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认赠送'));
    await tester.pumpAndSettle();

    final sendCall = transport.calls.lastWhere(
      (c) => c.path == '/client/gift/send',
    );
    expect(sendCall.body['skuId'], 'sku-rose');
    expect(sendCall.body['quantity'], 5);
    expect(state.balance, 400);
    expect(tester.takeException(), isNull);
  });

  testWidgets('礼物图标网格在窄屏和宽屏下均可正常排版', (tester) async {
    for (final viewport in const [Size(375, 812), Size(560, 844)]) {
      final transport = CheckoutTransport(
        (call) => call.path == '/client/gift/skus'
            ? [
                for (var i = 1; i <= 6; i++)
                  {
                    'id': 'sku-$i',
                    'name': '超长礼物名称示例$i',
                    'icon': i.isEven ? '🎁' : '',
                    'faceDiamond': i * 10,
                    'sort': i,
                  },
              ]
            : {},
      );
      final state = checkoutState(transport);
      final companion = mapPlaymate(companionDto());
      await pumpFlow(
        tester,
        state,
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showCompanionGifts(context, companion),
              child: const Text('打开赠礼'),
            ),
          ),
        ),
        size: viewport,
      );
      await tester.tap(find.text('打开赠礼'));
      await tester.pumpAndSettle();
      expect(find.byType(GiftSkuGrid), findsOneWidget);
      expect(find.byKey(const Key('gift-icon-sku-6')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
    }
  });
}
