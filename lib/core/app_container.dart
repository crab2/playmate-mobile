import 'package:flutter/foundation.dart';

import 'api/api_client.dart';
import 'api/http_transport.dart';
import 'api/realtime_socket.dart';
import 'api/realtime_socket_factory.dart';
import 'api/session_store.dart';
import 'config/app_config.dart';
import 'config/tenant_bootstrap.dart';
import 'config/tenant_config.dart';
import '../features/account/account_repository.dart';
import '../features/auth/auth_repository.dart';
import '../features/auth/club_brand_repository.dart';
import '../features/discovery/player_library.dart';
import '../features/chat/chat_attachment_repository.dart';
import '../features/chat/chat_image_picker.dart';
import '../features/chat/meme_sticker_repository.dart';
import '../features/discovery/home_repository.dart';
import '../features/discovery/home_swipe_hud_policy.dart';
import '../features/discovery/playmate_catalog_repository.dart';
import '../features/discovery/service_catalog_repository.dart';
import '../features/notices/notice_repository.dart';
import '../features/orders/order_repository.dart';
import '../features/orders/room_repository.dart';
import '../features/reception/reception_repository.dart';
import '../features/voice/voice_engine_factory.dart';
import '../features/voice/voice_engine.dart';
import '../features/wallet/recharge_repository.dart';
import '../features/wallet/wallet_repository.dart';
import '../features/wallet/companion_gifts.dart';

class AppContainer {
  AppContainer({
    required this.config,
    required this.tenant,
    required this.session,
    required this.api,
    required this.auth,
    required this.brand,
    required this.account,
    required this.wallet,
    required this.home,
    required this.services,
    required this.playmates,
    required this.orders,
    required this.rooms,
    required this.realtime,
    VoiceEngine? voice,
    HomeSwipeHudPolicy? homeSwipeHud,
    ChatImagePicker? chatImagePicker,
  }) : voice = voice ?? NoopVoiceEngine(),
       homeSwipeHud = homeSwipeHud ?? HomeSwipeHudPolicy(),
       chatImagePicker = chatImagePicker ?? DeviceChatImagePicker();

  final AppConfig config;
  TenantConfig tenant;
  final SessionStore session;
  final ApiClient api;
  final AuthRepository auth;
  final ClubBrandRepository brand;
  final AccountRepository account;
  final WalletRepository wallet;
  late final recharges = RechargeRepository(api, config);
  late final gifts = CompanionGifts(api);
  late final chatAttachments = ChatAttachmentRepository(api);
  late final memeStickers = MemeStickerRepository(api);
  late final notices = NoticeRepository(api);
  late final playerLibrary = PlayerLibrary(api, config.tenantCode);
  final HomeRepository home;
  final ServiceCatalogRepository services;
  final PlaymateCatalogRepository playmates;
  final OrderRepository orders;
  final RoomRepository rooms;
  late final reception = ReceptionRepository(api, config.tenantCode);
  final RealtimeSocket realtime;
  final VoiceEngine voice;
  final HomeSwipeHudPolicy homeSwipeHud;
  final ChatImagePicker chatImagePicker;

  static Future<AppContainer> bootstrap() async {
    final config = AppConfig.current;
    final session = SessionStore();
    final homeSwipeHud = HomeSwipeHudPolicy(
      storage: const SharedPrefsHomeSwipeHudStorage(),
    );
    debugPrint('[bootstrap] session.load');
    await Future.wait([session.load(), homeSwipeHud.load()]);
    final api = ApiClient(DioHttpTransport(config: config, session: session));
    debugPrint('[bootstrap] container ready ${config.tenantCode}');
    return AppContainer(
      config: config,
      tenant: TenantConfig.packaged.withTenantCode(config.tenantCode),
      session: session,
      api: api,
      auth: AuthRepository(api, session),
      brand: ClubBrandRepository(api),
      account: AccountRepository(api),
      wallet: WalletRepository(api),
      home: HomeRepository(api, config.tenantCode),
      services: ServiceCatalogRepository(api, config.tenantCode),
      playmates: PlaymateCatalogRepository(api, config.tenantCode),
      orders: OrderRepository(api),
      rooms: RoomRepository(api),
      realtime: createClientRealtimeSocket(config: config, session: session),
      voice: createVoiceEngine(),
      homeSwipeHud: homeSwipeHud,
    );
  }

  Future<void> refreshTenant() async {
    try {
      debugPrint('[bootstrap] tenant.refresh ${config.tenantCode}');
      tenant = await TenantBootstrap(
        api,
      ).load(tenant).timeout(config.requestTimeout);
      debugPrint('[bootstrap] tenant.ready ${tenant.playerCurrency.name}');
    } catch (error) {
      debugPrint('[bootstrap] tenant.refresh skipped: $error');
    }
  }
}
