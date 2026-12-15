import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/game/furniture.dart';
import 'package:cat_moving_center/main.dart';

void main() {
  Future<void> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // Note 20-like portrait
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CatMovingApp(animate: false));
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
  }

  testWidgets('title screen shows the game title', (tester) async {
    await tester.pumpWidget(const CatMovingApp(animate: false));
    expect(find.text('고양이'), findsWidgets);
    expect(find.text('이삿짐센터'), findsWidgets);
    expect(find.text('화면을 터치해서 시작'), findsOneWidget);
  });

  testWidgets('tapping the title opens the house with the nav bar',
      (tester) async {
    await openHome(tester);
    expect(find.text('이사 시작!'), findsOneWidget);
    expect(find.text('가구'), findsWidgets);
    expect(find.text('상점'), findsOneWidget);

    final furniture = tester.getSize(find.byKey(const ValueKey('nav-furniture')));
    final move = tester.getSize(find.byKey(const ValueKey('nav-move')));
    final shop = tester.getSize(find.byKey(const ValueKey('nav-shop')));
    // 25% / 50% / 25%.
    expect(move.width / furniture.width, closeTo(2, 0.05));
    expect(shop.width, closeTo(furniture.width, 0.5));
  });

  testWidgets('furniture tab lists six sample items and can place one',
      (tester) async {
    await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    for (final spec in FurnitureSpec.all) {
      expect(find.text(spec.name), findsOneWidget);
    }
    // Sofa starts in the inventory; tapping its card places it.
    expect(find.text('×1'), findsNWidgets(4));
    await tester.tap(find.byKey(const ValueKey('card-sofa')));
    await tester.pumpAndSettle();
    expect(find.text('×1'), findsNWidgets(3));
    // Put it back with the 보관 button.
    await tester.tap(find.byKey(const ValueKey('store-selected')));
    await tester.pumpAndSettle();
    expect(find.text('×1'), findsNWidgets(4));
  });

  testWidgets('shop and moving buttons open placeholder screens',
      (tester) async {
    await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-shop')));
    await tester.pumpAndSettle();
    expect(find.textContaining('상점 고양이'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    expect(find.textContaining('이사 트럭'), findsOneWidget);
  });
}
