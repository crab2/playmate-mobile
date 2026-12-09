import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/account/account_models.dart';
import 'package:origin_club/features/account/account_repository.dart';
import 'package:origin_club/features/account/avatar_image.dart';
import 'package:origin_club/features/account/profile_text.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/chat/chat_attachment_models.dart';
import 'package:origin_club/features/chat/chat_image_picker.dart';
import 'package:origin_club/features/chat/chat_presets.dart';
import 'package:origin_club/screens/profile_edit_screen.dart';

import 'support/checkout_fixture.dart';

Future<Uint8List> _createSolidPng(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = const Color(0xFF4CAF50),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData!.buffer.asUint8List();
}

class _FakeAvatarPicker implements ChatImagePicker {
  _FakeAvatarPicker(this.images);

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

Future<void> _pumpEditor(
  WidgetTester tester,
  ClubState state, {
  AccountProfile? profile,
  ProfileEditMode mode = ProfileEditMode.edit,
  ValueChanged<bool?>? onResult,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(
        theme: OriginTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ProfileEditScreen(profile: profile, mode: mode),
                    ),
                  );
                  onResult?.call(result);
                },
                child: const Text('打开编辑页'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开编辑页'));
  await tester.pumpAndSettle();
}

void main() {
  group('资料领域规则（与 PC account-profile-regression-test 对齐）', () {
    const options = [
      FavoriteGameOption(code: 'HONOR_OF_KINGS', name: '王者荣耀'),
      FavoriteGameOption(code: 'VALORANT', name: '无畏契约'),
      FavoriteGameOption(code: 'LOL', name: '英雄联盟'),
    ];

    test('常玩游戏可以从历史展示名称恢复编码并保留已有编码', () {
      const legacy = AccountProfile(
        id: '1',
        mobile: '',
        nickname: '玩家',
        avatarUrl: '',
        realname: false,
        playmate: false,
        favoriteGames: ['王者荣耀、无畏契约'],
      );
      expect(
        resolveFavoriteGameCodes(legacy, options).toList(),
        ['HONOR_OF_KINGS', 'VALORANT'],
      );

      const mixed = AccountProfile(
        id: '1',
        mobile: '',
        nickname: '玩家',
        avatarUrl: '',
        realname: false,
        playmate: false,
        favoriteGameCodes: ['LOL'],
        favoriteGames: ['王者荣耀'],
      );
      expect(
        resolveFavoriteGameCodes(mixed, options).toList(),
        ['LOL', 'HONOR_OF_KINGS'],
      );
    });

    test('昵称字素簇计数、校验与截断不拆分 Emoji 与组合字符', () {
      expect(countProfileCharacters('玩家🎮'), 3);
      expect(countProfileCharacters('家庭👨‍👩‍👧‍👦'), 3);

      expect(isProfileNicknameValid('玩'), isFalse);
      expect(isProfileNicknameValid('玩家'), isTrue);
      expect(isProfileNicknameValid('玩' * 10), isTrue);
      expect(isProfileNicknameValid('玩' * 11), isFalse);
      expect(isProfileNicknameValid('👨‍👩‍👧‍👦🎮'), isTrue);

      expect(limitProfileCharacters('玩家👨‍👩‍👧‍👦俱乐部', 3), '玩家👨‍👩‍👧‍👦');
    });

    test('资料补丁只提交变动字段，锁定性别与生日时不外发', () {
      const emptyPlayer = AccountProfile(
        id: '1',
        mobile: '',
        nickname: '',
        avatarUrl: '',
        realname: false,
        playmate: false,
      );
      expect(
        buildAccountProfilePatch(
          emptyPlayer,
          emptyPlayer.copyWith(birthday: '2000-02-29'),
          sexLocked: false,
        ),
        {'birthday': '2000-02-29'},
      );
      expect(
        buildAccountProfilePatch(
          emptyPlayer,
          emptyPlayer.copyWith(birthday: ''),
          sexLocked: false,
        ),
        isEmpty,
      );

      const existing = AccountProfile(
        id: '1',
        mobile: '',
        nickname: '玩家',
        avatarUrl: '',
        realname: false,
        playmate: false,
        sex: 2,
        birthday: '2000-02-29',
      );
      expect(
        buildAccountProfilePatch(
          existing,
          existing.copyWith(sex: 1, city: '上海'),
          sexLocked: true,
        ),
        {'city': '上海'},
      );
      expect(
        buildAccountProfilePatch(
          existing,
          existing.copyWith(birthday: ''),
          sexLocked: false,
          birthdayLocked: false,
        ),
        {'birthday': null},
      );
    });

    test('生日校验严格遵循公历与北京时间 1900-01-01 至当天', () {
      final nowUtc = DateTime.utc(2026, 12, 9, 15, 0); // 北京时间 2026-12-09 23:00
      expect(shanghaiCalendarDate(nowUtc), '2026-12-09');
      expect(isValidProfileBirthday('2000-02-29', now: nowUtc), isTrue);
      expect(isValidProfileBirthday('2000-02-30', now: nowUtc), isFalse);
      expect(isValidProfileBirthday('1900-01-01', now: nowUtc), isTrue);
      expect(isValidProfileBirthday('1899-12-31', now: nowUtc), isFalse);
      expect(isValidProfileBirthday('2026-12-09', now: nowUtc), isTrue);
      expect(isValidProfileBirthday('2026-12-10', now: nowUtc), isFalse);
    });
  });

  group('头像裁切几何与归一化（与 PC avatar-image-regression-test 对齐）', () {
    test('旋转归一化、覆盖布局、平移限幅与最大缩放系数与 PC 一致', () {
      expect(normalizeAvatarRotation(450), 90);
      expect(normalizeAvatarRotation(-90), 270);
      expect(
        resolveAvatarRotatedDimensions(1200, 800, 90),
        (width: 800, height: 1200),
      );

      final landscape = resolveAvatarCropLayout(
        sourceWidth: 1200,
        sourceHeight: 800,
        zoom: 1,
        rotation: 0,
      );
      expect(landscape.displayHeight, 360);
      expect(landscape.displayWidth, 540);
      expect(landscape.maxOffsetX, 90);
      expect(landscape.maxOffsetY, 0);

      final rotated = resolveAvatarCropLayout(
        sourceWidth: 1200,
        sourceHeight: 800,
        zoom: 1,
        rotation: 90,
      );
      expect(rotated.displayWidth, 360);
      expect(rotated.displayHeight, 540);

      expect(
        clampAvatarCropOffset(const Offset(200, -80), landscape),
        const Offset(90, 0),
      );

      expect(resolveAvatarMaxZoom(256, 900), 1);
      expect(resolveAvatarMaxZoom(512, 900), 2);
      expect(resolveAvatarMaxZoom(2048, 1200), 3);

      expect(resolveAvatarCropPointerDelta(26.8, 268), closeTo(36, 1e-6));
      expect(resolveAvatarCropPointerDelta(-13.4, 268), closeTo(-18, 1e-6));
    });

    test('头像校验拒绝非法格式和过小分辨率，合法图片输出 512x512 PNG', () async {
      await expectLater(
        inspectAvatarImage(
          bytes: Uint8List.fromList(utf8.encode('hello')),
          fileName: 'note.txt',
          declaredMimeType: 'text/plain',
        ),
        throwsA(
          isA<AvatarImageValidationException>().having(
            (e) => e.message,
            'message',
            contains('JPG、PNG 或 WebP'),
          ),
        ),
      );

      final smallPng = await _createSolidPng(120, 120);
      await expectLater(
        inspectAvatarImage(
          bytes: smallPng,
          fileName: 'small.png',
          declaredMimeType: 'image/png',
        ),
        throwsA(
          isA<AvatarImageValidationException>().having(
            (e) => e.message,
            'message',
            contains('256px'),
          ),
        ),
      );

      final validPng = await _createSolidPng(320, 280);
      final source = await inspectAvatarImage(
        bytes: validPng,
        fileName: 'valid.png',
        declaredMimeType: 'image/png',
      );
      expect(source.width, 320);
      expect(source.height, 280);

      final normalized = await createNormalizedAvatarUpload(
        source,
        const AvatarCropTransform(zoom: 1.0, rotation: 90),
        timestampMs: 1700000000000,
      );
      expect(normalized.fileName, 'avatar-1700000000000.png');
      expect(normalized.mimeType, 'image/png');
      final codec = await ui.instantiateImageCodec(normalized.bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, avatarOutputSize);
      expect(frame.image.height, avatarOutputSize);
      frame.image.dispose();
      codec.dispose();
    });
  });

  group('AccountRepository 契约（与 PC account-birthday-receipt-regression-test 对齐）', () {
    test('生日更新必须核对服务端回执，无关字段兼容旧版 Core', () async {
      Map<String, dynamic> response = {'id': '1', 'nickname': '测试玩家'};
      final transport = CheckoutTransport((r) => response);
      final repo = AccountRepository(ApiClient(transport));

      final initial = await repo.me();
      expect(initial.birthday, isEmpty);
      expect(initial.birthdayKnown, isFalse);

      await expectLater(
        repo.updateProfile({'birthday': '2000-02-29'}),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'BIRTHDAY_RECEIPT_MISSING'),
        ),
      );
      await expectLater(
        repo.updateProfile({'birthday': null}),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'BIRTHDAY_RECEIPT_MISSING'),
        ),
      );

      response = {...response, 'birthday': '2000-02-28'};
      await expectLater(
        repo.updateProfile({'birthday': '2000-02-29'}),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'BIRTHDAY_RECEIPT_MISMATCH'),
        ),
      );

      response = {...response, 'birthday': '2000-02-29'};
      final saved = await repo.updateProfile({'birthday': '2000-02-29'});
      expect(saved.birthday, '2000-02-29');
      expect(saved.birthdayKnown, isTrue);

      response = {...response, 'birthday': null};
      final cleared = await repo.updateProfile({'birthday': null});
      expect(cleared.birthday, isEmpty);
      expect(cleared.birthdayKnown, isTrue);

      final legacyRepo = AccountRepository(
        ApiClient(CheckoutTransport((_) => {'id': '1', 'city': '苏州'})),
      );
      final citySaved = await legacyRepo.updateProfile({'city': '苏州'});
      expect(citySaved.city, '苏州');
    });

    test('updateProfile 拦截未上传完成的本地头像，uploadAvatar 走 account-avatar 子桶', () async {
      final transport = CheckoutTransport((r) {
        expect(r.path, '/client/infra/file/upload');
        final upload = r.rawBody as MultipartFileUpload;
        expect(upload.fieldName, 'file');
        expect(upload.fields['subBucket'], 'account-avatar');
        expect(upload.fields['fileName'], 'avatar-1.png');
        return {'previewUrl': 'https://cdn.example.com/avatar-1.png'};
      });
      final repo = AccountRepository(ApiClient(transport));

      await expectLater(
        repo.updateProfile({'avatar': 'data:image/png;base64,abc'}),
        throwsA(isA<ApiError>()),
      );
      await expectLater(
        repo.updateProfile({'avatar': 'blob:https://example.com/1'}),
        throwsA(isA<ApiError>()),
      );

      final url = await repo.uploadAvatar(
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'avatar-1.png',
      );
      expect(url, 'https://cdn.example.com/avatar-1.png');
    });
  });

  group('编辑个人资料交互与 PC 端完全对齐', () {
    testWidgets('头像先裁切暂存，点击保存资料后才上传并提交 avatar 补丁', (tester) async {
      final validPng = (await tester.runAsync(() => _createSolidPng(300, 300)))!;
      final picker = _FakeAvatarPicker([
        ChatPickedImage(
          fileName: 'portrait.png',
          mimeType: 'image/png',
          bytes: validPng,
        ),
      ]);
      var uploadedCount = 0;
      Map<String, dynamic>? submittedPatch;

      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/favorite-game-options') {
          return [
            {'code': 'VALORANT', 'name': 'VALORANT'},
          ];
        }
        if (r.path == '/client/infra/file/upload') {
          uploadedCount++;
          final upload = r.rawBody as MultipartFileUpload;
          expect(upload.fields['subBucket'], 'account-avatar');
          return {'previewUrl': 'https://cdn.example.com/avatars/new.png'};
        }
        if (r.path == '/client/account/user/update') {
          submittedPatch = Map<String, dynamic>.from(r.body);
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '牧马人',
            'avatar': 'https://cdn.example.com/avatars/new.png',
            'sex': 1,
            'city': '南京',
            'bio': '来了，老弟',
            'birthday': null,
            'favoriteGames': [],
          };
        }
        throw StateError('Unexpected ${r.path}');
      });

      final state = checkoutState(transport, chatImagePicker: picker);
      const initial = AccountProfile(
        id: 'player-1',
        mobile: '13300003313',
        nickname: '牧马人',
        avatarUrl: '',
        realname: true,
        playmate: false,
        sex: 1,
        city: '南京',
        bio: '来了，老弟',
      );
      bool? savedResult;
      await _pumpEditor(
        tester,
        state,
        profile: initial,
        onResult: (value) => savedResult = value,
      );

      expect(find.text('编辑个人资料'), findsOneWidget);
      expect(find.text('绑定手机号：133****3313'), findsOneWidget);
      expect(find.text('头像将同步用于玩家、陪玩师及榜单等公开位置'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-avatar-change-btn')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();

      // 进入头像裁切器
      expect(find.text('调整头像'), findsOneWidget);
      expect(find.text('84px'), findsOneWidget);
      expect(find.text('52px'), findsOneWidget);
      expect(find.text('32px'), findsOneWidget);

      await tester.tap(find.text('应用头像'));
      await tester.pump();
      for (var i = 0; i < 40 && find.text('调整裁切').evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // 裁切完成但尚未上传，显示“调整裁切”和“保存资料后生效”
      expect(uploadedCount, 0);
      expect(find.text('调整裁切'), findsOneWidget);
      expect(find.text('保存资料后生效'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-save-btn')));
      await tester.pumpAndSettle();

      expect(uploadedCount, 1);
      expect(submittedPatch, {
        'avatar': 'https://cdn.example.com/avatars/new.png',
      });
      expect(savedResult, isTrue);
      expect(state.playerAvatarUrl, 'https://cdn.example.com/avatars/new.png');
    });

    testWidgets('陪玩师性别锁定为由俱乐部维护、已有生日锁定为修改请联系客服', (tester) async {
      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/favorite-game-options') {
          return [
            {'code': 'PEACE_ELITE', 'name': '和平精英'},
          ];
        }
        throw StateError('Unexpected ${r.path}');
      });
      final state = checkoutState(transport);
      state.currentUser = const CurrentAccount(
        id: 'player-1',
        mobile: '13300003313',
        identityCodes: ['PLAYER', 'PLAYMATE'],
        nickname: '牧马人',
        avatarUrl: '',
        enabled: true,
        realname: true,
        playmate: true,
        playmateProfileId: 'pm-100',
      );
      const lockedProfile = AccountProfile(
        id: 'player-1',
        mobile: '13300003313',
        nickname: '牧马人',
        avatarUrl: '',
        realname: true,
        playmate: true,
        sex: 1,
        city: '南京',
        birthday: '1999-05-20',
      );

      await _pumpEditor(tester, state, profile: lockedProfile);

      expect(find.text('由俱乐部维护'), findsOneWidget);
      expect(find.text('修改请联系客服'), findsOneWidget);
      expect(find.text('1999-05-20'), findsOneWidget);

      // 点击锁定的性别与生日均不会打开选择弹窗
      await tester.tap(find.byKey(const Key('profile-gender-field')));
      await tester.pumpAndSettle();
      expect(find.text('选择性别'), findsNothing);

      await tester.tap(find.byKey(const Key('profile-birthday-field')));
      await tester.pumpAndSettle();
      expect(find.text('选择生日'), findsNothing);
    });

    testWidgets('常玩游戏支持失败重试、搜索筛选、标签移除与上限 10 个校验，并可选择生日和性别', (
      tester,
    ) async {
      var gameReads = 0;
      Map<String, dynamic>? submitted;
      final options = [
        for (var i = 1; i <= 11; i++)
          {'code': 'GAME_$i', 'name': i == 2 ? 'VALORANT' : '测试游戏$i'},
      ];

      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/favorite-game-options') {
          if (++gameReads == 1) {
            throw const ApiError('游戏目录加载失败', kind: ApiErrorKind.network);
          }
          return options;
        }
        if (r.path == '/client/account/user/update') {
          submitted = Map<String, dynamic>.from(r.body);
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '牧马人',
            'avatar': '',
            'sex': submitted!['sex'] ?? 0,
            'city': '南京',
            'bio': '',
            'birthday': submitted!['birthday'],
            'favoriteGames': [
              for (final code in (submitted!['favoriteGameCodes'] as List))
                {
                  'code': code,
                  'name': code == 'GAME_2' ? 'VALORANT' : code,
                },
            ],
          };
        }
        throw StateError('Unexpected ${r.path}');
      });

      final state = checkoutState(transport);
      const initial = AccountProfile(
        id: 'player-1',
        mobile: '13300003313',
        nickname: '牧马人',
        avatarUrl: '',
        realname: true,
        playmate: false,
        sex: 0,
        city: '南京',
      );
      await _pumpEditor(tester, state, profile: initial);

      // 常玩游戏加载失败 -> 点击重试
      final retryBtn = find.byKey(const Key('favorite-games-retry'));
      await tester.ensureVisible(retryBtn);
      expect(find.text('常玩游戏加载失败，点击重试'), findsOneWidget);
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();
      expect(gameReads, 2);

      // 选择性别为“男”
      final genderField = find.byKey(const Key('profile-gender-field'));
      await tester.ensureVisible(genderField);
      await tester.tap(genderField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('男').last);
      await tester.pumpAndSettle();

      // 选择生日（默认 2000-01-01）
      final birthdayField = find.byKey(const Key('profile-birthday-field'));
      await tester.ensureVisible(birthdayField);
      await tester.tap(birthdayField);
      await tester.pumpAndSettle();
      expect(find.text('选择生日'), findsOneWidget);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(find.text('2000-01-01'), findsOneWidget);

      // 展开常玩游戏，搜索 VALORANT 并选中
      final gamesToggle = find.byKey(const Key('favorite-games-toggle'));
      await tester.ensureVisible(gamesToggle);
      await tester.tap(gamesToggle);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('favorite-games-search')),
        'val',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('VALORANT'));
      await tester.pumpAndSettle();
      expect(find.text('1/10'), findsOneWidget);

      // 清除搜索后测试上限 10 个校验与标签移除
      await tester.tap(find.byTooltip('清除搜索'));
      await tester.pumpAndSettle();
      for (final i in [1, 3, 4, 5, 6, 7, 8, 9, 10]) {
        final item = find.text('测试游戏$i');
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
      }
      expect(find.text('10/10'), findsOneWidget);
      final eleventh = find.text('测试游戏11');
      await tester.ensureVisible(eleventh);
      await tester.tap(eleventh);
      await tester.pumpAndSettle();
      expect(find.text('常玩游戏最多选择 10 个'), findsOneWidget);
      expect(find.text('10/10'), findsOneWidget);

      // 通过标签上的移除按钮移除部分游戏，仅保留 VALORANT
      for (final i in [1, 3, 4, 5, 6, 7, 8, 9, 10]) {
        final removeChip = find.bySemanticsLabel('移除测试游戏$i');
        await tester.ensureVisible(removeChip);
        await tester.tap(removeChip);
        await tester.pumpAndSettle();
      }
      expect(find.text('1/10'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-save-btn')));
      await tester.pumpAndSettle();

      expect(submitted, {
        'sex': 1,
        'birthday': '2000-01-01',
        'favoriteGameCodes': ['GAME_2'],
      });
    });

    testWidgets('未知写结果核对发现未保存后，恢复草稿并允许再次提交成功', (tester) async {
      var putCalls = 0;
      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/favorite-game-options') {
          return const <Map<String, dynamic>>[];
        }
        if (r.path == '/client/account/user/me') {
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '旧昵称',
            'avatar': '',
            'sex': 0,
            'city': '南京',
            'bio': '旧简介',
            'birthday': null,
            'favoriteGames': [],
          };
        }
        if (r.path == '/client/account/user/update') {
          if (++putCalls == 1) {
            throw const ApiError('网络异常', kind: ApiErrorKind.network);
          }
          expect(r.body, {'nickname': '白露', 'bio': ''});
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '白露',
            'avatar': '',
            'sex': 0,
            'city': '苏州',
            'bio': '',
            'birthday': null,
            'favoriteGames': [],
          };
        }
        throw StateError('Unexpected ${r.path}');
      });

      final state = checkoutState(transport);
      const initial = AccountProfile(
        id: 'player-1',
        mobile: '13300003313',
        nickname: '旧昵称',
        avatarUrl: '',
        realname: true,
        playmate: false,
        city: '南京',
        bio: '旧简介',
      );
      bool? result;
      await _pumpEditor(
        tester,
        state,
        profile: initial,
        onResult: (value) => result = value,
      );

      await tester.enterText(
        find.byKey(const Key('profile-nickname-field')),
        '白露',
      );
      await tester.enterText(find.byKey(const Key('profile-bio-field')), '');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profile-save-btn')));
      await tester.pumpAndSettle();
      expect(find.text('暂时无法确认资料是否已保存，请先核对结果。'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-confirm-save-btn')));
      await tester.pumpAndSettle();
      expect(find.text('部分资料还未保存，可以再次提交。'), findsOneWidget);
      expect(find.text('白露'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-save-btn')));
      await tester.pumpAndSettle();
      expect(putCalls, 2);
      expect(result, isTrue);
      expect(state.playerDisplayName, '白露');
      expect(state.playerProfile?.city, '苏州');
    });

    testWidgets('网络未知写结果进入核对状态，核对确认已落库则直接完成而不重复写入', (
      tester,
    ) async {
      var putCalls = 0;
      var meCalls = 0;
      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/favorite-game-options') {
          return const <Map<String, dynamic>>[];
        }
        if (r.path == '/client/account/user/update') {
          putCalls++;
          throw const ApiError('网络请求超时', kind: ApiErrorKind.timeout);
        }
        if (r.path == '/client/account/user/me') {
          meCalls++;
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '新昵称',
            'avatar': '',
            'sex': 0,
            'city': '南京',
            'bio': '',
            'birthday': null,
            'favoriteGames': [],
          };
        }
        throw StateError('Unexpected ${r.path}');
      });

      final state = checkoutState(transport);
      const initial = AccountProfile(
        id: 'player-1',
        mobile: '13300003313',
        nickname: '旧昵称',
        avatarUrl: '',
        realname: true,
        playmate: false,
        city: '南京',
      );
      bool? result;
      await _pumpEditor(
        tester,
        state,
        profile: initial,
        onResult: (value) => result = value,
      );

      await tester.enterText(
        find.byKey(const Key('profile-nickname-field')),
        '新昵称',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-save-btn')));
      await tester.pumpAndSettle();

      expect(find.text('暂时无法确认资料是否已保存，请先核对结果。'), findsOneWidget);
      final confirmBtn = find.byKey(const Key('profile-confirm-save-btn'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      expect(putCalls, 1);
      expect(meCalls, 1);
      expect(result, isTrue);
      expect(state.playerDisplayName, '新昵称');
    });

    testWidgets('注册后完善个人资料模式支持加载重试与暂不填写跳过', (tester) async {
      var meAttempts = 0;
      final transport = CheckoutTransport((r) {
        if (r.path == '/client/account/user/me') {
          if (++meAttempts == 1) {
            throw const ApiError('网络异常', kind: ApiErrorKind.network);
          }
          return {
            'id': 'player-1',
            'mobile': '13300003313',
            'nickname': '',
            'avatar': '',
            'sex': 0,
            'city': '',
            'bio': '',
            'birthday': null,
            'favoriteGames': [],
          };
        }
        if (r.path == '/client/account/user/favorite-game-options') {
          return const <Map<String, dynamic>>[];
        }
        throw StateError('Unexpected ${r.path}');
      });
      final state = checkoutState(transport);
      bool? result;
      await _pumpEditor(
        tester,
        state,
        mode: ProfileEditMode.onboarding,
        onResult: (value) => result = value,
      );

      expect(find.text('完善个人资料'), findsOneWidget);
      expect(find.text('暂时无法加载个人资料'), findsOneWidget);
      expect(find.text('暂不填写'), findsOneWidget);

      await tester.tap(find.text('重新加载'));
      await tester.pumpAndSettle();
      expect(meAttempts, 2);
      expect(find.byKey(const Key('profile-nickname-field')), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-cancel-btn')));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });
  });
}
