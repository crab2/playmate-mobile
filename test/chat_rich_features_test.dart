import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/chat/chat_attachment_models.dart';
import 'package:origin_club/features/chat/chat_gift_policy.dart';
import 'package:origin_club/features/chat/chat_image_picker.dart';
import 'package:origin_club/features/chat/chat_presets.dart';
import 'package:origin_club/features/chat/meme_sticker_repository.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/screens/audition_screen.dart';
import 'package:origin_club/screens/room_text_chat_screen.dart';
import 'package:origin_club/screens/support_chat_screen.dart';
import 'package:origin_club/screens/voice_room_screen.dart';
import 'package:origin_club/widgets/chat/chat_message_content.dart';
import 'package:origin_club/widgets/origin_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/checkout_fixture.dart';

// 1×1 transparent PNG bytes.
final Uint8List _validPngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

const String _validSha256 =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

class _FakeChatImagePicker implements ChatImagePicker {
  _FakeChatImagePicker(this.images);
  final List<ChatPickedImage> images;

  @override
  bool get supportsCamera => false;

  @override
  Future<List<ChatPickedImage>> pickFromGallery({
    int maxCount = chatMaxBatchImages,
  }) async => images.take(maxCount).toList();

  @override
  Future<ChatPickedImage?> pickFromCamera() async => images.firstOrNull;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('领域策略与协议校验（与 PC 端一致）', () {
    test('图片校验限制空文件、非图片及 20MB 上限', () {
      expect(
        validateChatImage(bytes: Uint8List(0), fileName: 'empty.png'),
        '不能发送空文件',
      );
      expect(
        validateChatImage(
          bytes: Uint8List.fromList(utf8.encode('hello world')),
          fileName: 'note.txt',
          mimeType: 'text/plain',
        ),
        '仅支持发送图片文件',
      );
      expect(
        validateChatImage(
          bytes: _validPngBytes,
          fileName: 'pic.png',
          maxBytes: 10,
        ),
        '图片不能超过 1MB',
      );
      expect(
        validateChatImage(bytes: _validPngBytes, fileName: 'pic.png'),
        isNull,
      );
    });

    test('公共表情包 URL 校验严格要求 HTTPS、无查询串且路径匹配 sha256', () {
      const valid = MemeSticker(
        id: '901',
        title: '开心',
        url: 'https://cdn.example.com/club/chat-attachment/stickers/$_validSha256.webp',
        sha256: _validSha256,
        mimeType: 'image/webp',
        sizeBytes: 1200,
        favorited: false,
      );
      expect(trustedMemeStickerMediaUrl(valid), valid.url);

      expect(
        trustedMemeStickerMediaUrl(
          const MemeSticker(
            id: '902',
            title: 'http',
            url: 'http://cdn.example.com/chat-attachment/stickers/$_validSha256.png',
            sha256: _validSha256,
            mimeType: 'image/png',
            sizeBytes: 100,
            favorited: false,
          ),
        ),
        isNull,
      );
      expect(
        trustedMemeStickerMediaUrl(
          const MemeSticker(
            id: '903',
            title: 'query',
            url: 'https://cdn.example.com/chat-attachment/stickers/$_validSha256.png?token=1',
            sha256: _validSha256,
            mimeType: 'image/png',
            sizeBytes: 100,
            favorited: false,
          ),
        ),
        isNull,
      );
      expect(
        trustedMemeStickerMediaUrl(
          const MemeSticker(
            id: '904',
            title: 'wrong-path',
            url: 'https://cdn.example.com/other/$_validSha256.png',
            sha256: _validSha256,
            mimeType: 'image/png',
            sizeBytes: 100,
            favorited: false,
          ),
        ),
        isNull,
      );
    });

    test('普通图片生成 OSS 缩略图，表情和 GIF 保持原图地址', () {
      expect(
        chatImagePreviewUrl('https://oss.example.com/chat-attachment/a.jpg'),
        'https://oss.example.com/chat-attachment/a.jpg?x-oss-process=image%2Fresize%2Cm_lfit%2Cw_480%2Ch_360%2Climit_1',
      );
      expect(
        chatImagePreviewUrl(
          'https://oss.example.com/chat-attachment/a.gif',
          preserveOriginal: true,
        ),
        'https://oss.example.com/chat-attachment/a.gif',
      );
    });

    test('送礼物入口仅在一对一陪玩私聊展示，客服会话与多人群聊一律隐藏', () {
      const oneOnOneCompanion = OrderRoomSnapshot(
        id: 'r1',
        name: '牧马人',
        chatRoomId: 'c1',
        roomPurpose: 'PLAYMATE_PRIVATE',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'pm-1', name: '牧马人', role: '陪玩'),
        ],
      );
      const supportRoom = OrderRoomSnapshot(
        id: 'r2',
        name: '客服小林',
        chatRoomId: 'c2',
        roomPurpose: 'CUSTOMER_SERVICE',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'cs-1', name: '小林', role: '客服', userType: 1),
        ],
      );
      const orderGroupRoom = OrderRoomSnapshot(
        id: 'r3',
        name: '订单履约房',
        chatRoomId: 'c3',
        roomPurpose: 'ORDER_FULFILLMENT',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'pm-1', name: '牧马人', role: '陪玩'),
          OrderRoomMember(userId: 'pm-2', name: '星辰', role: '陪玩'),
        ],
      );
      const auditionGroupRoom = OrderRoomSnapshot(
        id: 'r4',
        name: '试音房',
        chatRoomId: 'c4',
        roomPurpose: 'AUDITION',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'pm-1', name: '牧马人', role: '陪玩'),
        ],
      );
      const threePersonPrivate = OrderRoomSnapshot(
        id: 'r5',
        name: '三人房',
        chatRoomId: 'c5',
        roomPurpose: 'PLAYMATE_PRIVATE',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'pm-1', name: '牧马人', role: '陪玩'),
          OrderRoomMember(userId: 'pm-2', name: '星辰', role: '陪玩'),
        ],
      );

      expect(
        shouldShowChatGiftEntry(room: oneOnOneCompanion, isSupportChat: false),
        isTrue,
      );
      expect(
        shouldShowChatGiftEntry(room: supportRoom, isSupportChat: true),
        isFalse,
      );
      expect(
        shouldShowChatGiftEntry(room: supportRoom, isSupportChat: false),
        isFalse,
      );
      expect(
        shouldShowChatGiftEntry(room: orderGroupRoom, isSupportChat: false),
        isFalse,
      );
      expect(
        shouldShowChatGiftEntry(room: auditionGroupRoom, isSupportChat: false),
        isFalse,
      );
      expect(
        shouldShowChatGiftEntry(room: threePersonPrivate, isSupportChat: false),
        isFalse,
      );
    });

    test('公屏礼物消息解析与 PC 协议一致', () {
      final validJson = jsonEncode({
        'type': 'GIFT',
        'skuId': 'sku-rose',
        'giftName': '玫瑰花',
        'giftIcon': '🌹',
        'quantity': 5,
        'totalFace': 250,
        'recipients': [
          {'userId': 'pm-1', 'name': '牧马人', 'transactionId': 'tx-1'},
        ],
      });
      final receipt = parseRoomGiftReceipt(validJson);
      expect(receipt, isNotNull);
      expect(receipt!.giftName, '玫瑰花');
      expect(receipt.quantity, 5);
      expect(receipt.recipients.single.name, '牧马人');

      expect(parseRoomGiftReceipt('{"type":"OTHER"}'), isNull);
      expect(parseRoomGiftReceipt('not-json'), isNull);
    });
  });

  group('一对一私聊：表情、表情包、图片发送与送礼物', () {
    testWidgets('支持插入 Emoji/常用语、搜索并发送/收藏公共表情包（不清文字草稿）及快捷联想', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var favorited = false;
      final transport = CheckoutTransport((call) {
        switch (call.path) {
          case '/client/room/get':
            return _privateRoomDto();
          case '/client/customer-service/messages/messages/page':
            return {'list': []};
          case '/client/chat/sticker/page':
            final favoriteOnly = call.query['favoriteOnly'] == 'true' ||
                call.query['favoriteOnly'] == true;
            if (favoriteOnly && !favorited) {
              return {'list': [], 'total': 0};
            }
            return {
              'list': [
                {
                  'id': '901',
                  'title': '开心拍手',
                  'url':
                      'https://cdn.example.com/chat-attachment/stickers/$_validSha256.png',
                  'sha256': _validSha256,
                  'mimeType': 'image/png',
                  'sizeBytes': 1234,
                  'favorited': favorited,
                },
              ],
              'total': 1,
            };
          case '/client/chat/sticker/favorite':
            favorited = call.body['favorited'] == true;
            return true;
          case '/client/customer-service/messages/messages/send':
            return {
              'id': 'msg-sticker-1',
              'roomId': 'chat-1v1',
              'clientMessageId': call.body['clientMessageId'],
              'senderName': '测试玩家',
              'mine': true,
              'messageType': call.body['messageType'],
              'content': jsonEncode({
                'stickerId': '901',
                'sha256': _validSha256,
                'fileId': 'f-901',
                'fileName': '开心拍手.png',
                'mimeType': 'image/png',
                'sizeBytes': 1234,
                'url':
                    'https://cdn.example.com/chat-attachment/stickers/$_validSha256.png',
              }),
            };
          default:
            throw StateError('意外请求 ${call.path}');
        }
      });

      final state = checkoutState(transport);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: RoomTextChatScreen(
              owner: state.currentUser,
              roomId: 'room-1v1',
              isSupportChat: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 工具栏三个入口均存在
      expect(find.byKey(const Key('chat-emoji-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-image-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-gift-button')), findsOneWidget);

      // 打开表情面板，插入 Unicode Emoji 与常用语
      await tester.tap(find.byKey(const Key('chat-emoji-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-emoji-panel')), findsOneWidget);

      await tester.tap(find.text('😀'));
      await tester.tap(find.text('上号上号'));
      await tester.pump();
      final textField = tester.widget<TextField>(find.byType(TextField).first);
      expect(textField.controller!.text, '😀上号上号');

      // 切换至「搜索表情包」，收藏并点击发送（不清空文字草稿）
      await tester.tap(find.byKey(const Key('sticker-tab-search')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sticker-tile-901')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sticker-favorite-901')));
      await tester.pumpAndSettle();
      expect(
        transport.calls.where((c) => c.path == '/client/chat/sticker/favorite'),
        hasLength(1),
      );

      await tester.tap(find.byKey(const Key('sticker-tile-901')));
      await tester.pumpAndSettle();

      final sendCall = transport.calls.lastWhere(
        (c) => c.path == '/client/customer-service/messages/messages/send',
      );
      expect(sendCall.body['messageType'], 4);
      expect(sendCall.body['content'], '{"stickerId":"901"}');
      expect(sendCall.body['preserveReadPosition'], isTrue);
      // 表情包独立发送，不清空文字草稿
      expect(textField.controller!.text, '😀上号上号');

      // 输入短词（<=5字）触发快捷表情联想条
      await tester.enterText(find.byType(TextField).first, '开心');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-quick-sticker-strip')), findsOneWidget);
      expect(find.byKey(const Key('quick-sticker-901')), findsOneWidget);
    });

    testWidgets('图片发送走 /client/infra/file/upload，消息失败重试不重复上传文件', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var sendAttempt = 0;
      final transport = CheckoutTransport((call) {
        switch (call.path) {
          case '/client/room/get':
            return _privateRoomDto();
          case '/client/customer-service/messages/messages/page':
            return {'list': []};
          case '/client/infra/file/upload':
            return {
              'fileId': 'file-777',
              'fileName': 'shot.png',
              'sizeBytes': _validPngBytes.length,
              'mimeType': 'image/png',
              'previewUrl': 'https://oss.example.com/chat-attachment/shot.png',
            };
          case '/client/customer-service/messages/messages/send':
            sendAttempt++;
            if (sendAttempt == 1) {
              throw const ApiError('发送暂时失败', kind: ApiErrorKind.network);
            }
            return {
              'id': 'msg-img-1',
              'roomId': 'chat-1v1',
              'clientMessageId': call.body['clientMessageId'],
              'senderName': '测试玩家',
              'mine': true,
              'messageType': 4,
              'content': call.body['content'],
            };
          default:
            throw StateError('意外请求 ${call.path}');
        }
      });

      final state = checkoutState(
        transport,
        chatImagePicker: _FakeChatImagePicker([
          ChatPickedImage(
            fileName: 'shot.png',
            mimeType: 'image/png',
            bytes: _validPngBytes,
          ),
        ]),
      );
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: RoomTextChatScreen(
              owner: state.currentUser,
              roomId: 'room-1v1',
              isSupportChat: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chat-image-button')));
      await tester.pumpAndSettle();

      final uploadCalls = transport.calls
          .where((c) => c.path == '/client/infra/file/upload')
          .toList();
      expect(uploadCalls, hasLength(1));
      final multipart = uploadCalls.single.rawBody as MultipartFileUpload;
      expect(multipart.fieldName, 'file');
      expect(multipart.fileName, 'shot.png');
      expect(multipart.mimeType, 'image/png');
      expect(multipart.fields['subBucket'], 'chat-attachment');

      // 首次消息发送失败后展示重试入口
      expect(find.text('重试'), findsOneWidget);
      final firstSend = transport.calls.lastWhere(
        (c) => c.path == '/client/customer-service/messages/messages/send',
      );
      final firstClientId = firstSend.body['clientMessageId'] as String;

      // 点击重试：复用原 clientMessageId 与已上传 fileId，不重复上传
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();

      expect(
        transport.calls.where((c) => c.path == '/client/infra/file/upload'),
        hasLength(1),
      );
      final retrySend = transport.calls.lastWhere(
        (c) => c.path == '/client/customer-service/messages/messages/send',
      );
      expect(retrySend.body['clientMessageId'], firstClientId);
      expect(retrySend.body['messageType'], 4);
      final parsed = parseChatAttachmentContent(
        retrySend.body['content'] as String,
      );
      expect(parsed?.fileId, 'file-777');
      expect(find.text('重试'), findsNothing);
    });

    testWidgets('一对一私聊送礼物先查收礼人，空名单不弹窗；有对象完成送礼、写入公屏卡并展示动效，未知失败保留原幂等键重试', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var recipients = <Map<String, Object>>[];
      var failRoomSendOnce = true;
      var committed = false;

      final transport = CheckoutTransport((call) {
        switch (call.path) {
          case '/client/room/get':
            return _privateRoomDto();
          case '/client/customer-service/messages/messages/page':
            return {'list': []};
          case '/client/account/wallet/summary':
            return {'availableBalance': 500, 'fundName': '钻石'};
          case '/client/gift/room-recipients':
            return recipients;
          case '/client/gift/skus':
            return [
              {
                'id': 'sku-rose',
                'name': '玫瑰花',
                'icon': '🌹',
                'faceDiamond': 50,
                'sort': 1,
              },
            ];
          case '/client/gift/room-result':
            return committed;
          case '/client/gift/room-send':
            if (failRoomSendOnce) {
              failRoomSendOnce = false;
              throw const ApiError('连接中断', kind: ApiErrorKind.network);
            }
            committed = true;
            return {
              'id': 'msg-gift-1',
              'roomId': 'chat-1v1',
              'clientMessageId': 'gift-msg-1',
              'senderName': '测试玩家',
              'mine': true,
              'messageType': 9,
              'content': jsonEncode({
                'type': 'GIFT',
                'skuId': call.body['skuId'],
                'giftName': '玫瑰花',
                'giftIcon': '🌹',
                'quantity': call.body['quantity'],
                'totalFace': call.body['expectedTotalFace'],
                'recipients': [
                  {'userId': 'u-pm-1', 'name': '牧马人', 'transactionId': 'tx-99'},
                ],
              }),
            };
          default:
            throw StateError('意外请求 ${call.path}');
        }
      });

      final state = checkoutState(transport);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: RoomTextChatScreen(
              owner: state.currentUser,
              roomId: 'room-1v1',
              isSupportChat: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 0 位可收礼人：不打开弹层并在顶部给出明确提示（不遮挡底部输入与赠礼按钮）
      await tester.tap(find.byKey(const Key('chat-gift-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('room-gift-sheet')), findsNothing);
      expect(find.text(noRoomGiftRecipientsMessage), findsOneWidget);
      final toastRect = tester.getRect(find.byKey(originTopMessageKey));
      final giftButtonRect = tester.getRect(
        find.byKey(const Key('chat-gift-button')),
      );
      expect(toastRect.bottom, lessThan(giftButtonRect.top));

      // 顶部提示不遮挡底部按钮，无需手动清除即可直接再次点击赠礼入口
      recipients = [
        {'userId': 'u-pm-1', 'name': '牧马人', 'avatarUrl': ''},
      ];
      await tester.tap(find.byKey(const Key('chat-gift-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('room-gift-sheet')), findsOneWidget);
      expect(find.text('送给 牧马人'), findsOneWidget);
      expect(find.text('数量'), findsOneWidget);

      await tester.tap(find.byKey(const Key('gift-option-sku-rose')));
      await tester.pumpAndSettle();
      expect(find.text('100 钻石'), findsOneWidget);

      // 首次提交网络异常 -> 锁定原命令并提示重试确认结果
      await tester.tap(find.byKey(const Key('room-gift-submit-button')));
      await tester.pumpAndSettle();
      expect(find.text('重试确认结果'), findsOneWidget);
      final firstGiftCall = transport.calls.lastWhere(
        (c) => c.path == '/client/gift/room-send',
      );
      final firstIdemKey = firstGiftCall.body['idempotencyKey'] as String;
      expect(firstGiftCall.body['receiverUserIds'], ['u-pm-1']);
      expect(firstGiftCall.body['quantity'], 2);
      expect(firstGiftCall.body['expectedTotalFace'], 100);
      expect(firstGiftCall.body['ackConfirmed'], isTrue);

      // 重试：先查 /client/gift/room-result，再以完全相同幂等键提交成功
      await tester.tap(find.byKey(const Key('room-gift-submit-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final resultCalls = transport.calls
          .where((c) => c.path == '/client/gift/room-result')
          .toList();
      expect(resultCalls, hasLength(1));
      expect(resultCalls.single.query['idempotencyKey'], firstIdemKey);

      final secondGiftCall = transport.calls.lastWhere(
        (c) => c.path == '/client/gift/room-send',
      );
      expect(secondGiftCall.body['idempotencyKey'], firstIdemKey);

      // 成功动效出现，点击任意区域收起，公屏可见礼物消息卡
      expect(find.text('心意已送达'), findsOneWidget);
      await tester.tap(find.byKey(const Key('gift-success-dismiss-area')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('room-gift-message-card')), findsOneWidget);
      expect(find.text('玫瑰花'), findsOneWidget);
      expect(find.text('× 2'), findsOneWidget);
      expect(find.text('送给 牧马人'), findsOneWidget);
    });
  });

  group('客服会话与多人群聊不展示送礼物入口，保留表情、图片与礼物消息渲染', () {
    testWidgets('客服会话隐藏送礼物按钮，保留表情与图片按钮', (tester) async {
      final transport = CheckoutTransport(
        (call) => switch (call.path) {
          '/client/room/get' => {
            'id': 'cs-room-1',
            'chatRoomId': 'cs-chat-1',
            'roomPurpose': 'CUSTOMER_SERVICE',
            'status': 'OPEN',
            'availableActions': ['SEND_MESSAGE'],
          },
          '/client/customer-service/messages/messages/page' => {'list': []},
          '/client/customer/reception-state' => {'receptionRequestVersion': 1},
          _ => throw StateError('意外请求 ${call.path}'),
        },
      );
      final state = checkoutState(transport);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: SupportChatScreen(
              roomId: 'cs-room-1',
              owner: state.currentUser,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chat-emoji-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-image-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-gift-button')), findsNothing);
    });

    testWidgets('订单多人群聊（VoiceRoomScreen）无送礼物入口，可渲染收到的多人礼物卡并展开名单', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final transport = CheckoutTransport((_) => {});
      final state = checkoutState(transport);
      addTearDown(state.dispose);
      state.activeOrderRoom = const OrderRoomSnapshot(
        id: 'ord-room-1',
        name: '订单履约房',
        chatRoomId: 'ord-chat-1',
        roomPurpose: 'ORDER_FULFILLMENT',
        members: [
          OrderRoomMember(userId: 'player-1', name: '我', role: '玩家'),
          OrderRoomMember(userId: 'pm-1', name: '一号', role: '陪玩'),
          OrderRoomMember(userId: 'pm-2', name: '二号', role: '陪玩'),
        ],
      );
      state.activeVoiceRoom = VoiceRoomSession(
        id: 'ord-room-1',
        kind: VoiceRoomKind.order,
        playerName: '我',
        companionId: 'pm-1',
        companionName: '一号',
        companionAvatarAsset: '',
        startedAt: DateTime.now(),
        companionJoined: true,
        roomId: 'ord-room-1',
        chatRoomId: 'ord-chat-1',
        live: true,
      );
      state.roomMessages = [
        RoomChatMessage(
          id: 'g-multi-1',
          roomId: 'ord-chat-1',
          senderName: '老板',
          mine: false,
          messageType: 9,
          content: jsonEncode({
            'type': 'GIFT',
            'skuId': 'sku-car',
            'giftName': '跑车',
            'giftIcon': '🏎️',
            'quantity': 1,
            'totalFace': 2000,
            'recipients': [
              {'userId': 'pm-1', 'name': '一号', 'transactionId': 't1'},
              {'userId': 'pm-2', 'name': '二号', 'transactionId': 't2'},
              {'userId': 'pm-3', 'name': '三号', 'transactionId': 't3'},
              {'userId': 'pm-4', 'name': '四号', 'transactionId': 't4'},
            ],
          }),
        ),
      ];

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: const VoiceRoomScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('chat-emoji-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-image-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-gift-button')), findsNothing);
      expect(find.byType(RoomGiftMessageCard), findsOneWidget);
      expect(find.text('每人 × 1'), findsOneWidget);
      expect(find.text('送给 一号、二号 等 4 人'), findsOneWidget);

      await tester.tap(find.text('送给 一号、二号 等 4 人'));
      await tester.pump();
      expect(find.text('一号、二号、三号、四号'), findsOneWidget);
    });

    testWidgets('试音房多人群聊（AuditionScreen 房间沟通）无送礼物入口，保留表情与图片入口', (
      tester,
    ) async {
      const permission = MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        permission,
        (call) async => call.method == 'requestPermissions'
            ? {for (final id in call.arguments as List) id: 0}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          permission,
          null,
        ),
      );

      final order = checkoutOrderDto(status: 50, audition: true);
      final transport = CheckoutTransport(
        (request) => switch (request.path) {
          '/client/order/get' => order,
          '/client/order/audition/get' => {
            'auditionRoomVersion': 1,
            'candidates': [],
          },
          '/client/order/active-list' => {'items': [order]},
          '/client/order/page' ||
          '/client/customer-service/messages/messages/page' ||
          '/client/voice-call/pending-page' => {'list': []},
          '/client/room/join' || '/client/room/get' => {
            'id': 'audition-room',
            'chatRoomId': 'audition-chat',
            'orderId': 'order-1',
            'roomPurpose': 'AUDITION',
            'status': 'OPEN',
            'version': 1,
            'permissions': ['READ_MESSAGE', 'SEND_MESSAGE'],
            'members': [],
          },
          '/client/account/wallet/summary' => {'availableBalance': 500},
          _ => throw StateError(request.path),
        },
      );
      final state = checkoutState(transport);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: AuditionScreen(order: mapClientOrderDetail(order)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('房间沟通'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chat-emoji-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-image-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-gift-button')), findsNothing);
    });
  });
}

Map<String, Object> _privateRoomDto() => {
  'id': 'room-1v1',
  'name': '牧马人',
  'chatRoomId': 'chat-1v1',
  'roomPurpose': 'PLAYMATE_PRIVATE',
  'status': 'OPEN',
  'availableActions': ['SEND_MESSAGE'],
  'permissions': ['READ_MESSAGE', 'SEND_MESSAGE'],
  'members': [
    {
      'userId': 'player-1',
      'userType': 2,
      'displayName': '测试玩家',
      'memberRole': 'PLAYER',
      'membershipStatus': 'JOINED',
    },
    {
      'userId': 'u-pm-1',
      'userType': 2,
      'displayName': '牧马人',
      'memberRole': 'PLAYMATE',
      'membershipStatus': 'JOINED',
    },
  ],
};
