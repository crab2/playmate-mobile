import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/realtime_socket.dart';
import 'package:origin_club/core/api/realtime_socket_stub.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/wallet/companion_gifts.dart';
import 'package:origin_club/screens/companions_screen.dart';
import 'package:origin_club/screens/companion_detail_screen.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/screens/room_text_chat_screen.dart';
import 'companion_checkout_test.dart' show pumpFlow, reveal;
import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

class _TextSocket extends NoopRealtimeSocket {
  final incoming = StreamController<RealtimeEnvelope>.broadcast();
  final sent = <String>[];
  @override
  Stream<RealtimeEnvelope> get messages => incoming.stream;
  @override
  void send({required String event, Object? data, String? requestId}) {
    sent.add(event);
  }

  @override
  void dispose() {
    incoming.close();
    super.dispose();
  }
}

void main() {
  testWidgets('擅长游戏按编码和现有条件一起查询并可重置', (tester) async {
    final transport = CheckoutTransport((call) {
      if (call.path.endsWith('/filter-options')) {
        return {
          'gameOptions': [
            {'id': 'GAME-A', 'name': '独立游戏'},
          ],
        };
      }
      return {
        'list': [
          companionDto(
            name: call.query['gameCode'] == 'GAME-A' ? '擅长该游戏' : '默认陪玩',
          ),
        ],
        'total': 1,
      };
    });
    await pumpFlow(tester, checkoutState(transport), const CompanionsScreen());
    await tester.enterText(find.byKey(const Key('companions-search')), '昵称');
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('companion-games')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('独立游戏'));
    await tester.pumpAndSettle();
    expect(transport.calls.last.query, containsPair('pageNo', 1));
    expect(transport.calls.last.query, containsPair('keyword', '昵称'));
    expect(transport.calls.last.query, containsPair('gameCode', 'GAME-A'));
    expect(find.text('擅长该游戏'), findsOneWidget);
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(transport.calls.last.query, isNot(contains('gameCode')));
    expect(find.text('默认陪玩'), findsOneWidget);
  });

  testWidgets('列表和主页进入同一位离线陪玩的私聊，只使用配套聊天房并保留消息', (tester) async {
    final history = <Map<String, dynamic>>[];
    final target = companionDto(
      id: 'profile-b',
      userId: 'member-b',
      name: '第二位陪玩',
      online: false,
    );
    final socket = _TextSocket()..status = RealtimeSocketStatus.open;
    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/playmate/filter-options':
          return {'gameOptions': []};
        case '/client/playmate/page':
          return {
            'list': [companionDto(), target],
            'total': 2,
          };
        case '/client/playmate/get':
          return target;
        case '/client/playmate/services/page':
          return companionOffersDto(total: 0);
        case '/client/consultation/voice/start':
          expect(call.body['playmateProfileId'], 'profile-b');
          expect(call.body['requestNo'], isNotEmpty);
          return {'roomId': 'room-b', 'playmateProfileId': 'profile-b'};
        case '/client/room/get':
          expect(call.query['id'], 'room-b');
          return {
            'id': 'room-b',
            'chatRoomId': 'chat-b',
            'status': 'OPEN',
            'availableActions': ['SEND_MESSAGE'],
          };
        case '/client/customer-service/messages/messages/page':
          expect(call.query['roomId'], 'chat-b');
          return {'list': history.reversed.toList()};
        case '/client/customer-service/messages/messages/send':
          expect(call.body['roomId'], 'chat-b');
          final receipt = {
            'id': 'message-1',
            'roomId': 'chat-b',
            'messageSeq': '1',
            'mine': true,
            'content': call.body['content'],
            'clientMessageId': call.body['clientMessageId'],
          };
          history.add(receipt);
          return receipt;
        default:
          throw StateError('意外请求 ${call.path}');
      }
    });
    await pumpFlow(
      tester,
      checkoutState(transport, socket: socket),
      const CompanionsScreen(),
    );
    await tester.tap(find.byKey(const Key('companion-chat-profile-b')));
    await tester.pumpAndSettle();
    expect(find.byType(RoomTextChatScreen), findsOneWidget);
    expect(find.text('一对一私聊'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '周末可以约吗');
    await tester.tap(find.text('发送'));
    await tester.pumpAndSettle();
    expect(find.text('周末可以约吗'), findsOneWidget);
    socket.incoming.add(
      const RealtimeEnvelope(
        event: 'chat.message.created',
        data: {'roomId': 'chat-other', 'id': 'other', 'content': '其他房消息'},
      ),
    );
    socket.incoming.add(
      const RealtimeEnvelope(
        event: 'chat.message.created',
        data: {'roomId': 'chat-b', 'id': 'reply', 'content': '可以约下午'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('可以约下午'), findsOneWidget);
    expect(find.text('其他房消息'), findsNothing);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(socket.sent, contains('chat.room.leave'));
    await tester.tap(find.byKey(const Key('companion-profile-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-chat')));
    await tester.pumpAndSettle();
    expect(find.text('周末可以约吗'), findsOneWidget);
    expect(
      transport.calls.where(
        (c) => c.path == '/client/consultation/voice/start',
      ),
      hasLength(2),
    );
    expect(
      transport.calls.where(
        (c) =>
            c.path.contains('trtc') ||
            c.path.contains('presence') ||
            c.path.contains('reception'),
      ),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('按主页查询跨周档期和服务，服务筛选失败可在原查询重试', (tester) async {
    final profile = {
      ...companionDto(online: false),
      'schedule': {
        '周一': ['上午'],
      },
      'nextWeekSchedule': {
        '周三': ['夜晚'],
      },
    };
    var fail = true;
    final transport = CheckoutTransport((call) {
      if (call.path.endsWith('/get')) return profile;
      expect(call.query['playmateProfileId'], 'coach-1');
      expect(call.auth, isTrue);
      if (call.query['gameCode'] == 'GAME' && fail) {
        throw const ApiError('服务暂不可用', kind: ApiErrorKind.network);
      }
      return companionOffersDto(
        title: call.query['gameCode'] == 'GAME' ? '筛选后的项目' : '原项目',
      );
    });
    await pumpFlow(
      tester,
      checkoutState(transport),
      CompanionDetailScreen(companion: mapPlaymate(profile)),
    );
    await reveal(tester, find.text('下周'));
    await tester.tap(find.text('下周'));
    await tester.pumpAndSettle();
    expect(find.textContaining('周三  夜晚'), findsOneWidget);
    await reveal(tester, find.text('全部游戏'));
    await tester.tap(find.text('全部游戏'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('测试游戏').last);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('重试加载服务'));
    fail = false;
    await tester.tap(find.text('重试加载服务'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('筛选后的项目'));
    expect(transport.calls.last.query, containsPair('gameCode', 'GAME'));
    expect(
      transport.calls.where((c) => c.path == '/client/catalog/service/get'),
      isEmpty,
    );
  });

  test('规格只采纳该人该商品仍上架的单人报价，重用规格号不会串价', () async {
    final raw = companionDto();
    final legacy = mapPlaymate({
      ...raw,
      'skuPrices': {'other:sku-60': 99, '$testCompanionProductId:sku-60': 81},
    });
    expect(legacy.quoteFor(testCompanionProductId, 'sku-60'), 81);
    expect(legacy.quoteFor('third', 'sku-60'), isNull);
    final calls = CheckoutTransport((call) {
      if (call.path.endsWith('/get')) return raw;
      expect(call.query, containsPair('productId', testCompanionProductId));
      final dto = companionOffersDto(detail: true);
      (dto['list'] as List).first['skus'] = [
        {'skuId': 'sku-60', 'playmatePrice': 91, 'salePrice': 40},
        {'skuId': 'sku-120', 'playmatePrice': 160, 'enabled': 0},
        {'skuId': 'unexpected', 'playmatePrice': 162, 'memberCount': 2},
      ];
      return dto;
    });
    final profile = await PlaymateCatalogRepository(
      ApiClient(calls),
      'CJZQ',
    ).bookingProfile('coach-1', mapCatalogService(checkoutServiceDto()));
    expect(profile.skuPrices, {'$testCompanionProductId:sku-60': 91});
  });

  test('赠礼超时按原编号和金额重试，到达回执才更新结果', () async {
    var fail = true;
    final t = CheckoutTransport((call) {
      if (fail) throw const ApiError('请求超时', kind: ApiErrorKind.timeout);
      return {
        'giftNo': 'gift-1',
        'skuId': 'rose',
        'receiverPlaymateUserId': 'member-b',
        'balanceAfter': 70,
      };
    });
    final gifts = CompanionGifts(ApiClient(t));
    const gift = CompanionGift(id: 'rose', name: '玫瑰', icon: '🌹', price: 10);
    Future<int?> send() => gifts.send(
      sender: 'player',
      receiver: 'member-b',
      gift: gift,
      quantity: 3,
    );
    await expectLater(send(), throwsA(isA<ApiError>()));
    fail = false;
    expect(await send(), 70);
    expect(t.calls.first.body, t.calls.last.body);
    expect(t.calls.last.body['receiverPlaymateUserId'], 'member-b');
    expect(gifts.pending('player', 'member-b'), isNull);
  });
}
