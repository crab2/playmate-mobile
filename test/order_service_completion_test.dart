import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'package:origin_club/screens/voice_room_screen.dart';
import 'package:origin_club/widgets/voice_room_exit_dialog.dart';

import 'support/checkout_fixture.dart';
import 'support/start_service_fixture.dart';

const _dialogKey = Key('order-service-completion-dialog');
const _submitKey = Key('confirm-service-completion');
const _firstMember = '1938475629384756293';
const _secondMember = '1938475629384756294';

void main() {
  testWidgets('开工才计时，退出房后到期提醒，确认重试保留逐人评价及请求号', (tester) async {
    final flow = _ServiceFlow();
    addTearDown(flow.state.dispose);
    final nav = await _launch(tester, flow);
    flow.enterRoom();
    nav.push<void>(MaterialPageRoute(builder: (_) => const VoiceRoomScreen()));
    await _animate(tester);
    expect(_roomElapsed(tester), '00:00');
    await tester.pump(const Duration(seconds: 2));
    expect(_roomElapsed(tester), '00:00');

    flow.changeTiming('RUNNING', 52);
    await flow.state.refreshOrder('order-1');
    await tester.pump();
    expect(_roomElapsed(tester), '00:52');
    final room = tester.widget(find.byType(Scaffold).last);
    await tester.pump(const Duration(seconds: 2));
    expect(_roomElapsed(tester), '00:54');
    expect(tester.widget(find.byType(Scaffold).last), same(room));
    await tester.tap(find.text('退出房间'));
    await _animate(tester);
    await tester.tap(find.byKey(voiceExitDialogLeaveKey));
    await _animate(tester);
    expect(flow.state.activeVoiceRoom, isNull);
    expect(find.byKey(_dialogKey), findsNothing);

    await tester.pump(const Duration(seconds: 6));
    await _animate(tester);
    expect(find.byKey(_dialogKey), findsOneWidget);
    expect(find.textContaining('约定服务时长已到'), findsOneWidget);
    expect(flow.writes, isEmpty);
    await tester.tap(find.text('稍后确认'));
    await _animate(tester);
    await flow.state.refreshOrder('order-1');
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(_dialogKey), findsNothing);
    expect(flow.writes, isEmpty);

    nav.push<void>(
      MaterialPageRoute(
        builder: (_) =>
            OrderDetailScreen(order: flow.state.orderById('order-1')!),
      ),
    );
    await _animate(tester);
    expect(find.byKey(const Key('order-service-elapsed')), findsOneWidget);
    await tester.tap(find.byKey(const Key('end-order-service-button')));
    await _animate(tester);
    final submit = find.byKey(_submitKey);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('completion-rating-$_firstMember-4')),
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('completion-rating-$_secondMember-5')),
    );
    await tester.pump();
    await tester.tap(submit);
    await _animate(tester);
    expect(find.text('重试确认'), findsOneWidget);
    expect(flow.state.orderById('order-1')!.status, '服务中');
    await tester.tap(submit);
    await _animate(tester);
    expect(find.byKey(_dialogKey), findsNothing);
    expect(flow.writes, hasLength(2));
    final body = flow.writes.first;
    expect(flow.writes.last, body);
    expect(body['requestNo'], isNotEmpty);
    expect(body['roundId'], 'round-1');
    expect(body['expectedVersion'], 2);
    expect(body['reviewConfigVersion'], 2);
    expect(body['memberReviews'], [
      {
        'fulfillmentId': _firstMember,
        'expectedFulfillmentVersion': 6,
        'anonymous': true,
        'score': 4,
        'content': '',
      },
      {
        'fulfillmentId': _secondMember,
        'expectedFulfillmentVersion': 7,
        'anonymous': true,
        'score': 5,
        'content': '',
      },
    ]);
    expect(flow.state.orderById('order-1')!.status, '待完单资料');
    final stopped = flow.state.orderById('order-1')!.serviceTiming!.elapsed;
    await tester.pump(const Duration(seconds: 2));
    expect(flow.state.orderById('order-1')!.serviceTiming!.elapsed, stopped);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('到期前核对暂停状态，恢复后从后台回到应用可收到到期提醒', (tester) async {
    final flow = _ServiceFlow()..changeTiming('RUNNING', 58);
    addTearDown(flow.state.dispose);
    await _launch(tester, flow);
    // 另一端暂停，客户端还持有旧的运行快照。
    flow.changeTiming('PAUSED', 59);
    await tester.pump(const Duration(seconds: 3));
    await _animate(tester);
    expect(find.byKey(_dialogKey), findsNothing);
    final paused = flow.state.orderById('order-1')!.serviceTiming!;
    expect(paused.elapsed, const Duration(seconds: 59));
    await tester.pump(const Duration(seconds: 3));
    expect(paused.elapsed, const Duration(seconds: 59));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    flow.changeTiming('RUNNING', 59);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(_dialogKey), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _animate(tester);
    expect(find.byKey(_dialogKey), findsOneWidget);
    expect(flow.writes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<NavigatorState> _launch(WidgetTester tester, _ServiceFlow flow) async {
  await flow.state.refreshOrder('order-1');
  await tester.pumpWidget(OriginClubApp(state: flow.state));
  await tester.pump();
  return Navigator.of(tester.element(find.byKey(const Key('tab-home'))));
}

Future<void> _animate(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

String? _roomElapsed(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('voice-room-timer'))).data;

class _ServiceFlow {
  _ServiceFlow() {
    state = checkoutState(
      CheckoutTransport((request) {
        switch (request.path) {
          case '/client/order/get':
            return _order;
          case '/client/order/active-list':
            return {
              'items': [_order],
            };
          case '/client/order/page':
            return {'list': []};
          case '/client/order/review/options':
            return {
              'configVersion': 2,
              'orderVersion': _version,
              'roundId': 'round-1',
              'reviewable': _status == 70,
              'endServiceOnSubmit': _status == 70,
              'members': [
                {
                  'fulfillmentId': _firstMember,
                  'fulfillmentVersion': 6,
                  'playmateName': '陪玩甲',
                },
                {
                  'fulfillmentId': _secondMember,
                  'fulfillmentVersion': 7,
                  'playmateName': '陪玩乙',
                },
              ],
            };
          case '/client/order/service/end-and-review':
            writes.add(request.body);
            if (writes.length == 1) {
              changeTiming('FINISHED', _elapsed);
              throw const ApiError('响应超时', kind: ApiErrorKind.timeout);
            }
            return _order;
          default:
            return <String, dynamic>{};
        }
      }),
    );
  }

  late final ClubState state;
  final writes = <Map<String, dynamic>>[];
  var _status = 60;
  var _version = 1;
  var _timing = 'NOT_STARTED';
  var _sampleSeconds = 0;
  var _startedAt = clock.now();

  int get _elapsed =>
      _sampleSeconds +
      (_timing == 'RUNNING' ? clock.now().difference(_startedAt).inSeconds : 0);

  Map<String, dynamic> get _order => {
    ...startServiceOrderDto(
      status: _status,
      version: _version,
      memberCount: 2,
      confirmation: _status == 60 ? 'NOT_REQUESTED' : 'CONFIRMED',
      actions: ['ENTER_ORDER_ROOM', if (_status == 70) 'PLAYER_END_SERVICE'],
    ),
    'orderContractVersion': 2,
    'durationMinutes': 1,
    'serviceTiming': {
      'status': _timing,
      'elapsedSeconds': _elapsed,
      'sampledAt': clock.now().toIso8601String(),
    },
    if (_status == 80)
      'reviewSummary': {'status': 'SUBMITTED', 'overallScore': 4},
  };

  void changeTiming(String timing, int elapsed) {
    _timing = timing;
    _sampleSeconds = elapsed;
    _startedAt = clock.now();
    _status = timing == 'FINISHED' ? 80 : 70;
    _version++;
  }

  void enterRoom() {
    state.activeOrderRoom = mapOrderRoomSnapshot({
      'id': 'fulfillment-room',
      'orderId': 'order-1',
      'version': 1,
      'status': 'PREPARING',
      'roomPurpose': 'FULFILLMENT',
    });
    state.activeVoiceRoom = VoiceRoomSession(
      id: 'fulfillment-room',
      kind: VoiceRoomKind.order,
      playerName: '测试玩家',
      companionId: 'coach-1',
      companionName: '测试陪玩',
      companionAvatarAsset: '',
      startedAt: DateTime.now().subtract(const Duration(minutes: 15)),
      companionJoined: true,
      orderId: 'order-1',
      roomId: 'fulfillment-room',
      live: true,
    );
  }
}
