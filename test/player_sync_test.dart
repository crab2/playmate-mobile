import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';
import 'package:origin_club/features/discovery/player_library.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'support/checkout_fixture.dart';

class _ChallengeTransport implements HttpTransport {
  final calls = <({String path, String? proof})>[];
  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    calls.add((path: path, proof: options.authProof));
    if (calls.length == 1) {
      return const HttpResponse(
        status: 428,
        body: {
          'code': 428,
          'data': {'challengeId': 'qid'},
        },
      );
    }
    return const HttpResponse(
      status: 200,
      body: {
        'code': 0,
        'data': {'sendToken': 'session-reset', 'retryAfterSeconds': 60},
      },
    );
  }
}

void main() {
  test('挑战响应不会自动重发短信，人工验证回执仅用于原请求', () async {
    final transport = _ChallengeTransport();
    final repo = AuthRepository(ApiClient(transport), SessionStore());
    await expectLater(
      repo.sendResetCode('13800000000'),
      throwsA(isA<AuthPuzzleRequired>()),
    );
    expect(transport.calls.length, 1);
    await repo.sendResetCode('13800000000', proof: 'test-proof');
    expect(transport.calls.last, (
      path: '/client/auth/reset-password-code/send',
      proof: 'test-proof',
    ));
  });
  test('管理同行须持有当前房间动作；消息收件箱只回读有效邀请', () async {
    final t = CheckoutTransport(
      (r) => r.path.endsWith('/pending')
          ? []
          : {'id': '42', 'availableActions': []},
    );
    final lib = PlayerLibrary(ApiClient(t), 'club');
    await expectLater(lib.guestRoom('42'), throwsA(isA<ApiError>()));
    expect(t.calls.first.query, {'id': '42', 'historyAccessVersion': 1});
    expect((await lib.page(LibraryTab.invites, 1)).rows, isEmpty);
    expect(t.calls.last.path, '/client/room/invite/pending');
    expect(t.calls.every((r) => r.method == 'GET'), true);
  });
  test('找回密码使用重置专用发码凭据', () async {
    final t = CheckoutTransport(
      (r) => r.path.endsWith('/send')
          ? {'sendToken': 'reset-1', 'retryAfterSeconds': 90}
          : true,
    );
    final auth = AuthRepository(ApiClient(t), SessionStore());
    final code = await auth.sendResetCode('13800000000');
    expect(code.retryAfterSeconds, 90);
    await auth.resetPassword(
      ResetPasswordCommand(
        mobile: '13800000000',
        password: 'Example4321',
        confirmPassword: 'Example4321',
        verificationCode: '123456',
        sendToken: code.sendToken,
        requestNo: 'a',
      ),
    );
    expect(t.calls.first.path, '/client/auth/reset-password-code/send');
    expect(t.calls.last.body['sendToken'], 'reset-1');
  });
  test('历史单逐人补评不调用结束服务，并分别保留署名选择', () async {
    final dto = {'id': 'order-1', 'version': 4, 'status': 80};
    final t = CheckoutTransport((_) => dto);
    final repo = OrderRepository(ApiClient(t));
    await repo.endAndReview(
      mapClientOrderDetail(dto),
      const ReviewOptions(
        configVersion: 2,
        reviewable: true,
        orderVersion: 4,
        roundId: '123',
        dimensions: [],
        members: [ReviewMember('1', 2, '甲'), ReviewMember('2', 5, '乙')],
      ),
      const {
        '1': OrderReview(rating: 5, comment: ''),
        '2': OrderReview(rating: 3, comment: '一般', anonymous: false),
      },
      ending: false,
    );
    final req = t.calls.single;
    expect(req.path, '/client/order/review/submit');
    expect(req.body['roundId'], '123');
    expect(
      (req.body['memberReviews'] as List).map(
        (m) => [m['expectedFulfillmentVersion'], m['score'], m['anonymous']],
      ),
      [
        [2, 5, true],
        [5, 3, false],
      ],
    );
    expect(req.body.containsKey('publicVisible'), false);
  });
  test('关注和收藏走本人列表，使用正确的目标类型', () async {
    final t = CheckoutTransport(
      (r) => r.method == 'GET' ? {'list': [], 'total': 0} : true,
    );
    final lib = PlayerLibrary(ApiClient(t), 'club');
    await lib.page(LibraryTab.favorites, 2);
    await lib.change(false, 'prod', true);
    await lib.page(LibraryTab.following, 1);
    await lib.change(true, '551', false);
    expect(t.calls.every((r) => r.auth), true);
    expect(t.calls[0].query['favoriteOnly'], true);
    expect(t.calls[0].query['pageNo'], 2);
    expect(t.calls[1].body, {'productId': 'prod', 'enabled': true});
    expect(t.calls[2].query['followingOnly'], true);
    expect(t.calls[3].body, {'playmateProfileId': '551', 'enabled': false});
  });
  test('售后带证据和履约轮次；无暂停权限时不提交动作', () async {
    final dto = {
      'id': '123',
      'version': 7,
      'currentRoundId': '9',
      'status': 70,
    };
    final t = CheckoutTransport((_) => {'order': dto});
    final repo = OrderRepository(ApiClient(t));
    final order = mapClientOrderDetail(dto);
    await repo.submitAfterSale(
      order,
      const AfterSaleSubmitCommand(
        reasonCode: 'OTHER',
        remark: '说明',
        evidenceIds: ['18'],
      ),
    );
    expect(t.calls.single.body['evidenceFileIds'], ['18']);
    expect(t.calls.single.body['roundId'], '9');
    expect(() => repo.playerAction(order, 'PAUSE_SERVICE'), throwsA(anything));
    expect(t.calls.length, 1);
  });
}
