import 'dart:async';

import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/realtime_socket.dart';
import 'package:origin_club/core/api/realtime_socket_stub.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/core/app_container.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/config/app_config.dart';
import 'package:origin_club/core/config/tenant_config.dart';
import 'package:origin_club/features/account/account_repository.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';
import 'package:origin_club/features/auth/club_brand_repository.dart';
import 'package:origin_club/features/chat/chat_image_picker.dart';
import 'package:origin_club/features/discovery/home_repository.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/discovery/service_catalog_repository.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/wallet/wallet_repository.dart';

class RecordedRequest {
  const RecordedRequest(
    this.method,
    this.path,
    this.query,
    this.body, {
    this.rawBody,
    this.auth = true,
  });
  final String method, path;
  final Map<String, dynamic> query, body;
  final Object? rawBody;
  final bool auth;
}

class CheckoutTransport implements HttpTransport {
  CheckoutTransport(this.handle);
  final FutureOr<Object?> Function(RecordedRequest request) handle;
  final calls = <RecordedRequest>[];
  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    final call = RecordedRequest(
      method,
      path,
      query ?? {},
      body is Map<String, dynamic> ? body : {},
      rawBody: body,
      auth: options.auth,
    );
    calls.add(call);
    return HttpResponse(
      status: 200,
      body: {'code': 0, 'data': await handle(call)},
    );
  }
}

ClubState checkoutState(
  CheckoutTransport transport, {
  RealtimeSocket? socket,
  ChatImagePicker? chatImagePicker,
}) {
  final api = ApiClient(transport);
  final session = SessionStore();
  final state = ClubState(
    container: AppContainer(
      config: AppConfig.current,
      tenant: TenantConfig.packaged,
      session: session,
      api: api,
      auth: AuthRepository(api, session),
      brand: ClubBrandRepository(api),
      account: AccountRepository(api),
      wallet: WalletRepository(api),
      home: HomeRepository(api, 'CJZQ'),
      services: ServiceCatalogRepository(api, 'CJZQ'),
      playmates: PlaymateCatalogRepository(api, 'CJZQ'),
      orders: OrderRepository(api),
      rooms: RoomRepository(api),
      realtime: socket ?? NoopRealtimeSocket(),
      chatImagePicker: chatImagePicker,
    ),
  );
  state.currentUser = const CurrentAccount(
    id: 'player-1',
    mobile: '13800000000',
    identityCodes: ['PLAYER'],
    nickname: '测试玩家',
    avatarUrl: '',
    enabled: true,
    realname: true,
    playmate: false,
  );
  state.realNameVerified = true;
  state.balance = 500;
  return state;
}

Map<String, dynamic> checkoutServiceDto({
  List<Map<String, dynamic>> fields = const [],
}) => {
  'id': '1938475629384756293',
  'displayName': '双人组队',
  'description': '全程本人参与',
  'gameCode': 'GAME',
  'gameName': '测试游戏',
  'instantAvailable': true,
  'requirementSchemaVersion': 1788768000000,
  'orderFields': fields,
  'skus': [
    {
      'id': 'sku-60',
      'skuName': '标准一小时',
      'durationMinutes': 60,
      'price': 80,
      'enabled': true,
    },
    {
      'id': 'sku-120',
      'skuName': '双小时',
      'durationMinutes': 120,
      'price': 150,
      'enabled': true,
    },
  ],
};

Map<String, dynamic> checkoutOrderDto({
  int status = 30,
  int version = 1,
  bool designated = false,
  bool audition = false,
}) => {
  'id': 'order-1',
  'orderNo': 'ORDER202609070001',
  'version': version,
  'status': status,
  'productName': '双人组队',
  'skuName': '标准一小时',
  'startMode': 'IMMEDIATE',
  'purchaseMode': audition ? 'AUDITION' : 'DIRECT',
  'fulfillmentMode': designated ? 'DESIGNATED_PLAYMATE' : 'AUTO_MATCH',
  'guideFundAmount': 80,
  if (status >= 50) 'payFundAmount': 96,
  if (audition) 'auditionRoomId': 'audition-room',
  if (status >= 60 && status < 110) 'orderRoomId': 'fulfillment-room',
  if (status == 50)
    'candidateQuote': {'payFundAmount': 96, 'quoteToken': 'quote-1'},
  if (status >= 40) 'playmate': {'id': 'coach-1', 'displayName': '测试陪玩'},
  'availableActions': status == 50
      ? [
          designated ? 'CONFIRM_DESIGNATED_AND_PAY' : 'CONFIRM_MATCH_AND_PAY',
          'CANCEL_MATCH',
          'REMATCH',
        ]
      : status == 60
      ? ['ENTER_ORDER_ROOM']
      : status == 110
      ? []
      : ['CANCEL_MATCH'],
};
