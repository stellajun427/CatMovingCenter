import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/game/furniture.dart';
import 'package:cat_moving_center/main.dart';
import 'package:cat_moving_center/screens/home_screen.dart';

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

  testWidgets('dragging the cat lifts it and letting go drops it',
      (tester) async {
    await openHome(tester);
    final state = tester.state(find.byType(HomeScreen)) as dynamic;
    // Let the cat settle into place for a frame.
    await tester.pump(const Duration(milliseconds: 16));
    final Offset anchor = state.cat.anchor as Offset;
    final g = await tester.startGesture(anchor - const Offset(0, 25));
    await tester.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(30, -40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.cat.isHeld as bool, isTrue);
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.cat.isHeld as bool, isFalse);
  });

  testWidgets('holding a long press on the cat lifts it', (tester) async {
    await openHome(tester);
    final state = tester.state(find.byType(HomeScreen)) as dynamic;
    await tester.pump(const Duration(milliseconds: 16));
    final Offset anchor = state.cat.anchor as Offset;
    final g = await tester.startGesture(anchor - const Offset(0, 25));
    await tester.pump(const Duration(milliseconds: 700));
    expect(state.cat.isHeld as bool, isTrue);
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.cat.isHeld as bool, isFalse);
  });

  testWidgets('back button closes the furniture panel first', (tester) async {
    await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    expect(find.text('닫기'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('닫기'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  // Phones from small to very tall: nothing overflows, with the panel open.
  for (final (w, h, dpr) in const [
    (720.0, 1280.0, 2.0), // 360 x 640 dp
    (640.0, 1136.0, 2.0), // 320 x 568 dp, narrow
    (1440.0, 3200.0, 3.5), // tall flagship
    (1600.0, 2560.0, 2.0), // 800 x 1280 dp, tablet-ish
  ]) {
    testWidgets('lays out on ${w ~/ dpr}x${h ~/ dpr} dp', (tester) async {
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const CatMovingApp(animate: false));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('title-tap')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nav-furniture')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('card-sofa')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('×1'), findsNWidgets(3));
    });
  }
}
