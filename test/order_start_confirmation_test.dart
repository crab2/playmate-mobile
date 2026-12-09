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

const _promptCardKey = Key('order-start-prompt-card');
const _awaitingCardKey = Key('awaiting-playmates-start-card');
const _openKey = Key('confirm-start-service-button');
const _submitKey = Key('submit-start-service-button');
const _cancelOpenKey = Key('cancel-start-service-button');
const _cancelSubmitKey = Key('submit-cancel-start-button');

Future<void> pumpRoom(
  WidgetTester tester,
  StartServiceFixture fixture, {
  EdgeInsets viewInsets = EdgeInsets.zero,
}) async {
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
        builder: (context, child) {
          final data = MediaQuery.of(context);
          return MediaQuery(
            data: data.copyWith(
              disableAnimations: true,
              viewInsets: viewInsets,
            ),
            child: child!,
          );
        },
        home: const VoiceRoomScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openRequestConfirmation(WidgetTester tester) async {
  await tester.tap(find.byKey(_openKey));
  await tester.pumpAndSettle();
  expect(find.text('确认通知开始服务？'), findsOneWidget);
}

void main() {
  test('maps authoritative customer, roundId, fulfillments and start stages', () {
    final dto = startServiceOrderDto(
      memberCount: 2,
      fulfillments: [
        {
          'id': 'f-1',
          'playmateName': '测试陪玩A',
          'status': 60,
          'startConfirmation': {'status': 'READY'},
        },
        {
          'id': 'f-2',
          'playmateName': '测试陪玩B',
          'status': 60,
          'startConfirmation': {'status': 'AWAITING_PLAYMATES'},
        },
      ],
    );
    final order = mapClientOrderDetail(dto);
    expect(order.customerUserId, 'player-1');
    expect(order.currentRoundId, 'round-1');
    expect(order.startConfirmationStatus, 'NOT_REQUESTED');
    expect(order.needsPlayerStartRequest, isTrue);
    expect(order.awaitingPlaymatesStartConfirmation, isFalse);
    expect(order.pendingStartFulfillmentTotal, 2);
    expect(order.pendingStartFulfillmentReady, 1);

    final waiting = mapClientOrderDetail(
      startServiceOrderDto(
        confirmation: 'AWAITING_PLAYMATES',
        actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
      ),
    );
    expect(waiting.needsPlayerStartRequest, isFalse);
    expect(waiting.awaitingPlaymatesStartConfirmation, isTrue);

    final missing = mapClientOrderDetail(
      startServiceOrderDto(status: 70, confirmation: 'CONFIRMED', actions: const [])
        ..remove('version'),
    );
    expect(missing.needsPlayerStartRequest, isFalse);
    expect(missing.awaitingPlaymatesStartConfirmation, isFalse);
    expect(missing.version, 0);
  });

  test('merges room orderActions and orderSummary actions without loss', () {
    final room = mapOrderRoomSnapshot({
      'id': 'room-1',
      'orderActions': ['VIEW_ORDER'],
      'orderSummary': {
        'availableActions': [
          'request_start_service',
          'cancel_start_service_request',
          'VIEW_ORDER',
        ],
      },
    });
    expect(room.orderActions, [
      'VIEW_ORDER',
      'REQUEST_START_SERVICE',
      'CANCEL_START_SERVICE_REQUEST',
    ]);
    expect(room.copyWith(members: []).orderActions, room.orderActions);
  });

  test(
    'requestStart and cancelStartRequest match Core endpoints, roundId and idempotent requestNo',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      final repo = OrderRepository(ApiClient(fixture.transport));
      final order = mapClientOrderDetail(fixture.orderDto);

      // Network failure retains the exact same requestNo on retry.
      var failOnce = true;
      fixture.onRequestStart = (_) {
        if (failOnce) {
          failOnce = false;
          throw const ApiError('网络波动，请重试', kind: ApiErrorKind.network);
        }
        return startServiceOrderDto(
          status: 60,
          version: 4,
          confirmation: 'AWAITING_PLAYMATES',
          actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
        );
      };
      await expectLater(repo.requestStart(order), throwsA(isA<ApiError>()));
      final requested = await repo.requestStart(order);
      expect(fixture.startRequests, hasLength(2));
      final firstCall = fixture.startRequests.first;
      final retryCall = fixture.startRequests.last;
      expect(firstCall.method, 'POST');
      expect(
        firstCall.body.keys,
        unorderedEquals(['orderId', 'roundId', 'expectedVersion', 'requestNo']),
      );
      expect(firstCall.body['orderId'], 'order-1');
      expect(firstCall.body['roundId'], 'round-1');
      expect(firstCall.body['expectedVersion'], 3);
      expect(
        firstCall.body['requestNo'],
        matches(RegExp(r'^[0-9a-f-]{36}$')),
      );
      expect(retryCall.body['requestNo'], firstCall.body['requestNo']);
      expect(requested.status, '待开始');
      expect(requested.startConfirmationStatus, 'AWAITING_PLAYMATES');

      // Cancel start request sends /client/order/start/cancel and restores NOT_REQUESTED.
      final cancelled = await repo.cancelStartRequest(requested);
      final cancelCall = fixture.startCancellations.single;
      expect(cancelCall.method, 'POST');
      expect(cancelCall.body['orderId'], 'order-1');
      expect(cancelCall.body['roundId'], 'round-1');
      expect(cancelCall.body['expectedVersion'], 4);
      expect(
        cancelCall.body['requestNo'],
        matches(RegExp(r'^[0-9a-f-]{36}$')),
      );
      expect(cancelled.startConfirmationStatus, 'NOT_REQUESTED');
      expect(cancelled.needsPlayerStartRequest, isTrue);

      // New request after success uses a fresh requestNo.
      fixture.onRequestStart = null;
      await repo.requestStart(cancelled);
      expect(
        fixture.startRequests.last.body['requestNo'],
        isNot(firstCall.body['requestNo']),
      );
    },
  );

  test(
    'rejects missing version and mismatched start states before sending',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      final repo = OrderRepository(ApiClient(fixture.transport));
      final missing = startServiceOrderDto()..remove('version');
      for (final dto in [
        missing,
        startServiceOrderDto(confirmation: 'AWAITING_PLAYMATES'),
        startServiceOrderDto(status: 70, confirmation: 'CONFIRMED', actions: const []),
      ]) {
        await expectLater(
          repo.requestStart(mapClientOrderDetail(dto)),
          throwsA(isA<ApiError>()),
        );
      }
      await expectLater(
        repo.cancelStartRequest(mapClientOrderDetail(startServiceOrderDto())),
        throwsA(isA<ApiError>()),
      );
      expect(fixture.startRequests, isEmpty);
      expect(fixture.startCancellations, isEmpty);
    },
  );

  test('only the order owner in its open fulfillment room can act', () async {
    final fixture = StartServiceFixture();
    addTearDown(fixture.state.dispose);
    for (final customerId in ['other-player', '']) {
      fixture.orderDto = startServiceOrderDto(customerUserId: customerId);
      await fixture.load();
      expect(fixture.state.voiceRoomStartOrder, isNull);
      expect(fixture.state.voiceRoomStartStage, VoiceRoomStartStage.none);
      await expectLater(
        fixture.state.requestOrderStart(fixture.state.orders.single),
        throwsA(isA<ApiError>()),
      );
    }
    fixture.orderDto = startServiceOrderDto();
    await fixture.load(kind: VoiceRoomKind.preSale);
    expect(fixture.state.voiceRoomStartOrder, isNull);

    await fixture.load();
    fixture.state.activeOrderRoom = mapOrderRoomSnapshot({
      ...fixture.roomDto,
      'id': 'other-room',
    });
    expect(fixture.state.canRequestVoiceRoomStart, isFalse);

    fixture.state.activeOrderRoom = mapOrderRoomSnapshot({
      ...fixture.roomDto,
      'status': 'CLOSED',
    });
    expect(fixture.state.canRequestVoiceRoomStart, isFalse);
    expect(fixture.startRequests, isEmpty);
  });

  test(
    'accepts authority from either order detail or room summary without stale-action bleed',
    () async {
      final fixture = StartServiceFixture();
      addTearDown(fixture.state.dispose);
      fixture.roomDto['orderActions'] = <String>[];
      await fixture.load();
      expect(fixture.state.canRequestVoiceRoomStart, isTrue);

      fixture.orderDto = startServiceOrderDto(
        actions: const ['ENTER_ORDER_ROOM'],
      );
      fixture.roomDto['orderSummary'] = {
        'availableActions': ['REQUEST_START_SERVICE'],
      };
      await fixture.load();
      expect(fixture.state.canRequestVoiceRoomStart, isTrue);

      // Once awaiting playmates, stale REQUEST_START_SERVICE on room does not re-enable request.
      fixture.orderDto = startServiceOrderDto(
        confirmation: 'AWAITING_PLAYMATES',
        actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
      );
      await fixture.load();
      expect(
        fixture.state.voiceRoomStartStage,
        VoiceRoomStartStage.awaitingPlaymates,
      );
      expect(fixture.state.canRequestVoiceRoomStart, isFalse);
      expect(fixture.state.canCancelVoiceRoomStartRequest, isTrue);

      fixture.roomDto.remove('orderSummary');
      fixture.orderDto = startServiceOrderDto(
        actions: const ['ENTER_ORDER_ROOM'],
      );
      await fixture.load();
      expect(fixture.state.canRequestVoiceRoomStart, isFalse);
    },
  );

  testWidgets(
    'shows prominent start card on room entry without voice; cancelling dialog sends no request',
    (tester) async {
      final fixture = StartServiceFixture();
      await pumpRoom(tester, fixture);
      expect(fixture.state.isVoiceOnline, isFalse);
      expect(find.byKey(_promptCardKey), findsOneWidget);
      expect(find.text('请确认开始本次服务'), findsOneWidget);
      expect(find.text('确认并通知陪玩开始'), findsOneWidget);
      expect(find.text('游戏 | 三角洲行动'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNotNull,
      );
      await openRequestConfirmation(tester);
      expect(fixture.startRequests, isEmpty);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(fixture.startRequests, isEmpty);
      expect(find.byKey(_openKey), findsOneWidget);
    },
  );

  testWidgets(
    'disables unauthorized action and enables when refreshed order grants permission',
    (tester) async {
      final fixture = StartServiceFixture();
      fixture.orderDto = startServiceOrderDto(actions: const ['ENTER_ORDER_ROOM']);
      fixture.roomDto['orderActions'] = <String>[];
      await pumpRoom(tester, fixture);
      expect(find.byKey(_promptCardKey), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNull,
      );
      fixture.orderDto = startServiceOrderDto(version: 4);
      await fixture.state.refreshOrder('order-1');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byKey(_openKey)).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'notifying start blocks double submit, transitions to waiting card, supports cancel and companion start',
    (tester) async {
      final fixture = StartServiceFixture();
      final response = Completer<Object?>();
      fixture.onRequestStart = (_) => response.future;
      await pumpRoom(tester, fixture);
      await openRequestConfirmation(tester);

      final submit = tester
          .widget<FilledButton>(find.byKey(_submitKey))
          .onPressed!;
      submit();
      submit();
      await tester.pump();
      expect(fixture.startRequests, hasLength(1));
      expect(find.text('正在通知…'), findsOneWidget);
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

      fixture.orderDto = startServiceOrderDto(
        status: 60,
        version: 4,
        confirmation: 'AWAITING_PLAYMATES',
        actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
      );
      fixture.roomDto = {
        ...fixture.roomDto,
        'version': 2,
        'orderActions': ['CANCEL_START_SERVICE_REQUEST'],
      };
      response.complete(fixture.orderDto);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(_promptCardKey), findsNothing);
      expect(find.byKey(_awaitingCardKey), findsOneWidget);
      expect(find.text('你已确认'), findsOneWidget);
      expect(find.text('已通知 测试陪玩，等待对方确认开始'), findsOneWidget);
      expect(find.byKey(_cancelOpenKey), findsOneWidget);
      expect(fixture.state.roomMessages.single.content, '我准备好了，请确认开始。');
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

      // Player can withdraw the start request while companion hasn't confirmed yet.
      await tester.tap(find.byKey(_cancelOpenKey));
      await tester.pumpAndSettle();
      expect(find.text('取消开始通知？'), findsOneWidget);
      await tester.tap(find.byKey(_cancelSubmitKey));
      await tester.pumpAndSettle();
      expect(fixture.startCancellations, hasLength(1));
      expect(find.byKey(_promptCardKey), findsOneWidget);

      // Re-notify start, then companion confirms on PC -> order enters 服务中.
      fixture.onRequestStart = null;
      await openRequestConfirmation(tester);
      await tester.tap(find.byKey(_submitKey));
      await tester.pumpAndSettle();
      expect(find.byKey(_awaitingCardKey), findsOneWidget);

      fixture.orderDto = startServiceOrderDto(
        status: 70,
        version: 7,
        confirmation: 'CONFIRMED',
        actions: const ['ENTER_ORDER_ROOM'],
      );
      fixture.roomDto = {
        ...fixture.roomDto,
        'version': 4,
        'status': 'IN_SERVICE',
        'orderActions': <String>[],
      };
      await fixture.state.refreshOrder('order-1');
      await tester.pumpAndSettle();

      expect(find.byKey(_promptCardKey), findsNothing);
      expect(find.byKey(_awaitingCardKey), findsNothing);
      expect(find.text('陪玩已确认开始，订单已正式进入服务中'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('multi-member waiting card displays per-playmate progress', (
    tester,
  ) async {
    final fixture = StartServiceFixture();
    fixture.orderDto = startServiceOrderDto(
      memberCount: 2,
      confirmation: 'AWAITING_PLAYMATES',
      actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
      fulfillments: [
        {
          'id': 'f-1',
          'playmateName': '陪玩甲',
          'status': 60,
          'startConfirmation': {'status': 'READY'},
        },
        {
          'id': 'f-2',
          'playmateName': '陪玩乙',
          'status': 60,
          'startConfirmation': {'status': 'AWAITING_PLAYMATES'},
        },
      ],
    );
    await pumpRoom(tester, fixture);
    expect(find.byKey(_awaitingCardKey), findsOneWidget);
    expect(find.text('等待陪玩师确认开始（已确认 1/2 位）'), findsOneWidget);
  });

  testWidgets(
    'failure keeps dialog open and retry uses refreshed order version',
    (tester) async {
      final fixture = StartServiceFixture();
      fixture.onRequestStart = (_) {
        fixture.orderDto = startServiceOrderDto(version: 4);
        throw const ApiError('订单版本已变化，请重试', kind: ApiErrorKind.business);
      };
      await pumpRoom(tester, fixture);
      await openRequestConfirmation(tester);
      await tester.tap(find.byKey(_submitKey));
      await tester.pumpAndSettle();
      expect(find.text('订单版本已变化，请重试'), findsOneWidget);
      expect(fixture.state.orders.single.status, '待开始');
      expect(fixture.state.orderBusy, isFalse);

      fixture.onRequestStart = null;
      await tester.tap(find.byKey(_submitKey));
      await tester.pumpAndSettle();
      expect(fixture.startRequests, hasLength(2));
      expect(fixture.startRequests.last.body['expectedVersion'], 4);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(_awaitingCardKey), findsOneWidget);
    },
  );

  testWidgets(
    'another device completing start disables an already open dialog',
    (tester) async {
      final fixture = StartServiceFixture();
      await pumpRoom(tester, fixture);
      await openRequestConfirmation(tester);
      fixture.orderDto = startServiceOrderDto(
        status: 60,
        version: 4,
        confirmation: 'AWAITING_PLAYMATES',
        actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
      );
      await fixture.state.refreshOrder('order-1');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byKey(_submitKey)).onPressed,
        isNull,
      );
      expect(fixture.startRequests, isEmpty);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.byKey(_awaitingCardKey), findsOneWidget);
    },
  );

  testWidgets(
    'start card and dialog fit narrow mobile, desktop and keyboard-open viewports',
    (tester) async {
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
        await openRequestConfirmation(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(_submitKey).hitTestable(), findsOneWidget);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('switches to compact bar cleanly when soft keyboard is visible', (
    tester,
  ) async {
    final fixture = StartServiceFixture();
    await pumpRoom(
      tester,
      fixture,
      viewInsets: const EdgeInsets.only(bottom: 300),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(_promptCardKey), findsOneWidget);
    expect(find.byKey(_openKey).hitTestable(), findsOneWidget);
    expect(find.text('确认开始'), findsOneWidget);
  });
}
