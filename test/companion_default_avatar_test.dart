import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/widgets/origin_ui.dart';

const _blankCompanion = Companion(
  id: 'blank',
  name: '冰冰',
  games: ['不限游戏'],
  specialties: [],
  intro: '',
  rating: 5,
  orders: 2,
  hourlyPrice: 0,
  availability: CompanionAvailability.online,
);

void main() {
  testWidgets('无头像陪玩铺满默认队友画像', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: Scaffold(
          body: OriginMedia.forCompanion(
            _blankCompanion,
            width: 148,
            height: 156,
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<AssetImage>());
    expect(
      (image.image as AssetImage).assetName,
      defaultCompanionAvatarAsset,
    );
    expect(image.fit, BoxFit.cover);
    expect(tester.getSize(find.byType(Image)), const Size(148, 156));
  });

  testWidgets('已有头像资源时不替换为默认图', (tester) async {
    const companion = Companion(
      id: 'photo',
      name: '牧马人',
      avatarAsset: 'assets/companions/xiaolu.jpg',
      games: ['王者荣耀'],
      specialties: [],
      intro: '',
      rating: 4.96,
      orders: 31,
      hourlyPrice: 37,
      availability: CompanionAvailability.online,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: Scaffold(body: OriginMedia.forCompanion(companion)),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, companion.avatarAsset);
  });
}
