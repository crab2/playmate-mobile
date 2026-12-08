import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/screens/voice_room_screen.dart';

import 'support/start_service_fixture.dart';

const _openKey = Key('confirm-start-service-button');
const _submitKey = Key('submit-start-service-button');

Future<void> pumpRoom(WidgetTester tester, StartServiceFixture fixture) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(fixture.state.dispose);
  await fixture.load();
  await tester.pumpWidget(
    ClubScope(
      notifier: fixture.state,
      child: MaterialApp(
        theme: OriginTheme.dark(),
        home: const VoiceRoomScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openConfirmation(WidgetTester tester) async {
  await tester.tap(find.byKey(_openKey));
  await tester.pumpAndSettle();
  expect(find.text('确认开始服务？'), findsOneWidget);
}

void main() {
  test('maps authoritative customer, start status and version', () {
    final dto = startServiceOrderDto();
    final order = mapClientOrderDetail(dto);
    expect(order.customerUserId, 'player-1');
    expect(order.startConfirmationStatus, 'AWAITING_PLAYER');
    expect(order.awaitingStartConfirmation, isTrue);
    dto.remove('startConfirmation');
    dto.remove('version');
    final missing = mapClientOrderDetail(dto);
    expect(missing.awaitingStartConfirmation, isFalse);
    expect(missing.version, 0);
  });

  test('merges room orderActions and orderSummary actions without loss', () {
    final room = mapOrderRoomSnapshot({
      'id': 'room-1',
      'orderActions': ['VIEW_ORDER'],
      'orderSummary': {
        'availableActions': ['confirm_start_service', 'VIEW_ORDER'],
      },
    });
    expect(room.orderActions, ['VIEW_ORDER', 'CONFIRM_START_SERVICE']);
    expect(room.copyWith(members: []).orderActions, room.orderActions);
  });

  test(
    'matches Windows confirm endpoint, version and unique request number',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      final repo = OrderRepository(ApiClient(fixture.transport));
      final order = mapClientOrderDetail(fixture.orderDto);
      final updated = await repo.confirmStart(order);
      final call = fixture.confirmations.single;
      expect(call.method, 'POST');
      expect(
        call.body.keys,
        unorderedEquals(['orderId', 'expectedVersion', 'requestNo']),
      );
      expect(call.body['orderId'], 'order-1');
      expect(call.body['expectedVersion'], 3);
      expect(call.body['requestNo'], matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(updated.status, '服务中');
      expect(updated.startConfirmationStatus, 'CONFIRMED');
      await repo.confirmStart(order);
      expect(
        fixture.confirmations.last.body['requestNo'],
        isNot(call.body['requestNo']),
      );
    },
  );

  test(
    'rejects missing version and nonpending requests before sending',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      final repo = OrderRepository(ApiClient(fixture.transport));
      final missing = startServiceOrderDto()..remove('version');
      for (final dto in [
        missing,
        startServiceOrderDto(confirmation: 'NOT_REQUESTED'),
        startServiceOrderDto(status: 70, confirmation: 'CONFIRMED'),
      ]) {
        await expectLater(
          repo.confirmStart(mapClientOrderDetail(dto)),
          throwsA(isA<ApiError>()),
        );
      }
      expect(fixture.confirmations, isEmpty);
    },
  );

  test('only the order owner in its fulfillment room can confirm', () async {
    final fixture = StartServiceFixture();
    addTearDown(fixture.state.dispose);
    for (final customerId in ['other-player', '']) {
      fixture.orderDto = startServiceOrderDto(customerUserId: customerId);
      await fixture.load();
      expect(fixture.state.pendingVoiceRoomStartOrder, isNull);
      await expectLater(
        fixture.state.confirmOrderStart(fixture.state.orders.single),
        throwsA(isA<ApiError>()),
      );
    }
    fixture.orderDto = startServiceOrderDto();
    await fixture.load(kind: VoiceRoomKind.preSale);
    expect(fixture.state.pendingVoiceRoomStartOrder, isNull);
    await fixture.load();
    fixture.state.activeOrderRoom = mapOrderRoomSnapshot({
      ...fixture.roomDto,
      'id': 'other-room',
    });
    expect(fixture.state.canConfirmVoiceRoomStart, isFalse);
    fixture.state.activeOrderRoom = mapOrderRoomSnapshot({
      ...fixture.roomDto,
      'status': 'CLOSED',
    });
    expect(fixture.state.canConfirmVoiceRoomStart, isFalse);
    expect(fixture.confirmations, isEmpty);
  });

  test(
    'accepts authority from either order detail or room order summary',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      fixture.roomDto['orderActions'] = <String>[];
      await fixture.load();
      expect(fixture.state.canConfirmVoiceRoomStart, isTrue);
      fixture.orderDto = startServiceOrderDto(
        actions: const ['ENTER_ORDER_ROOM'],
      );
      fixture.roomDto['orderSummary'] = {
        'availableActions': ['CONFIRM_START_SERVICE'],
      };
      await fixture.load();
      expect(fixture.state.canConfirmVoiceRoomStart, isTrue);
      fixture.roomDto.remove('orderSummary');
      await fixture.load();
      expect(fixture.state.canConfirmVoiceRoomStart, isFalse);
    },
  );

  testWidgets(
    'button is available without voice; cancelling sends no request',
    (tester) async {
      final fixture = StartServiceFixture();
      await pumpRoom(tester, fixture);
      expect(fixture.state.isVoiceOnline, isFalse);
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNotNull,
      );
      await openConfirmation(tester);
      expect(fixture.confirmations, isEmpty);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(fixture.confirmations, isEmpty);
      expect(find.byKey(_openKey), findsOneWidget);
    },
  );

  testWidgets(
    'disables unauthorized action and responds to refreshed start state',
    (tester) async {
      final fixture = StartServiceFixture();
      fixture.orderDto = startServiceOrderDto(confirmation: 'NOT_REQUESTED');
      await pumpRoom(tester, fixture);
      expect(find.byKey(_openKey), findsNothing);
      fixture.orderDto = startServiceOrderDto(version: 4, actions: const []);
      fixture.state.activeOrderRoom = mapOrderRoomSnapshot({
        ...fixture.roomDto,
        'orderActions': [],
      });
      await fixture.state.refreshOrder('order-1');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNull,
      );
      fixture.orderDto = startServiceOrderDto(version: 5);
      await fixture.state.refreshOrder('order-1');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'double submission is blocked; success refreshes order, room and messages',
    (tester) async {
      final fixture = StartServiceFixture();
      final response = Completer<Object?>();
      fixture.onConfirm = (_) => response.future;
      await pumpRoom(tester, fixture);
      await openConfirmation(tester);
      final submit = tester
          .widget<FilledButton>(find.byKey(_submitKey))
          .onPressed!;
      submit();
      submit();
      await tester.pump();
      expect(fixture.confirmations, hasLength(1));
      expect(find.text('正在确认…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(_submitKey)).onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '取消'))
            .onPressed,
        isNull,
      );
      expect(fixture.state.orders.single.status, '待开始');
      fixture.orderDto = startServiceOrderDto(
        status: 70,
        version: 4,
        confirmation: 'CONFIRMED',
      );
      fixture.roomDto['status'] = 'IN_SERVICE';
      response.complete(fixture.orderDto);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(_openKey), findsNothing);
      expect(fixture.state.orderBusy, isFalse);
      expect(fixture.state.orders.single.status, '服务中');
      expect(fixture.state.activeOrderRoom?.status, 'IN_SERVICE');
      expect(fixture.state.roomMessages.single.content, '好的，开始服务吧。');
      expect(fixture.state.isVoiceOnline, isFalse);
      expect(
        fixture.transport.calls.where(
          (call) =>
              call.path.contains('trtc') ||
              call.path.endsWith('/messages/send') ||
              call.path.endsWith('/presence/report'),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failure keeps dialog open and retry uses refreshed order version',
    (tester) async {
      final fixture = StartServiceFixture();
      fixture.onConfirm = (_) {
        fixture.orderDto = startServiceOrderDto(version: 4);
        throw const ApiError('订单版本已变化，请重试', kind: ApiErrorKind.business);
      };
      await pumpRoom(tester, fixture);
      await openConfirmation(tester);
      await tester.tap(find.byKey(_submitKey));
      await tester.pumpAndSettle();
      expect(find.text('订单版本已变化，请重试'), findsOneWidget);
      expect(fixture.state.orders.single.status, '待开始');
      expect(fixture.state.orderBusy, isFalse);
      fixture.onConfirm = null;
      await tester.tap(find.byKey(_submitKey));
      await tester.pumpAndSettle();
      expect(fixture.confirmations, hasLength(2));
      expect(fixture.confirmations.last.body['expectedVersion'], 4);
      expect(find.byType(AlertDialog), findsNothing);
      expect(fixture.state.orders.single.status, '服务中');
    },
  );

  testWidgets(
    'another device completing the order disables an already open dialog',
    (tester) async {
      final fixture = StartServiceFixture();
      await pumpRoom(tester, fixture);
      await openConfirmation(tester);
      fixture.orderDto = startServiceOrderDto(
        status: 70,
        version: 4,
        confirmation: 'CONFIRMED',
      );
      await fixture.state.refreshOrder('order-1');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byKey(_submitKey)).onPressed,
        isNull,
      );
      expect(fixture.confirmations, isEmpty);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.byKey(_openKey), findsNothing);
    },
  );

  testWidgets('button and dialog fit narrow mobile and desktop viewports', (
    tester,
  ) async {
    final fixture = StartServiceFixture();
    await pumpRoom(tester, fixture);
    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_openKey).hitTestable(), findsOneWidget);
      await openConfirmation(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(_submitKey).hitTestable(), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    }
  });
}
