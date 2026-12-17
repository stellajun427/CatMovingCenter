import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:cat_moving_center/home/pages/home_page.dart';
import 'package:cat_moving_center/main.dart';
import 'package:cat_moving_center/puzzle/pages/puzzle_page.dart';

StageDef stageOne() => StageDef.all.first;

void main() {
  Future<GameController> newGame(WidgetTester tester) async {
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await tester.runAsync(game.initialize);
    return game;
  }

  void phone(WidgetTester tester, [Size size = const Size(1080, 2400), double dpr = 2.625]) {
    tester.view.physicalSize = size; // Note 20-like portrait by default
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
  }

  /// Title -> house, with the "a new cat came" card closed.
  Future<GameController> openHome(WidgetTester tester, {GameController? game}) async {
    phone(tester);
    game ??= await newGame(tester);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    while (find.byKey(const ValueKey('arrival-ok')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('arrival-ok')));
      await tester.pumpAndSettle();
    }
    return game;
  }

  testWidgets('title screen shows the game title', (tester) async {
    phone(tester);
    final game = await newGame(tester);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    expect(find.text('고양이'), findsWidgets);
    expect(find.text('이삿짐센터'), findsWidgets);
    expect(find.text('화면을 터치해서 시작'), findsOneWidget);
  });

  testWidgets('first visit: a cat arrives, then the house with the nav bar', (tester) async {
    phone(tester);
    final game = await newGame(tester);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('arrival-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arrival-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('arrival-card')), findsNothing);
    // Starter cat plus today's visitor.
    expect(game.houseCats.length, 2);

    expect(find.text('이사 시작!'), findsOneWidget);
    expect(find.byKey(const ValueKey('gold-label')), findsOneWidget);
    final furniture = tester.getSize(find.byKey(const ValueKey('nav-furniture')));
    final move = tester.getSize(find.byKey(const ValueKey('nav-move')));
    final cats = tester.getSize(find.byKey(const ValueKey('nav-cats')));
    // 25% / 50% / 25%.
    expect(move.width / furniture.width, closeTo(2, 0.05));
    expect(cats.width, closeTo(furniture.width, 0.5));
  });

  testWidgets('furniture tab lists all eight kinds, places and stores one', (tester) async {
    final game = await newGame(tester);
    game.save.counts[FurnitureKind.sofa] = 1;
    await openHome(tester, game: game);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    for (final kind in FurnitureKind.values) {
      expect(find.byKey(ValueKey('card-${kind.name}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('card-sofa')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('furniture-detail')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('detail-place')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('furniture-detail')), findsNothing);
    expect(game.room.placedCount(FurnitureKind.sofa), 1);
    expect(game.save.placed.where((p) => p.kind == FurnitureKind.sofa).length, 1);
    await tester.tap(find.byKey(const ValueKey('store-selected')));
    await tester.pumpAndSettle();
    expect(game.room.placedCount(FurnitureKind.sofa), 0);
  });

  testWidgets('upgrading furniture needs copies and gold', (tester) async {
    final game = await newGame(tester);
    game.save.counts[FurnitureKind.rug] = 2;
    game.save.gold = 5000;
    await openHome(tester, game: game);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('card-rug')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-copies')), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('detail-upgrade')));
    await tester.pumpAndSettle();
    expect(game.level(FurnitureKind.rug), 2);
    expect(find.text('2/4'), findsOneWidget);
    expect(game.gold, lessThan(5000));
    // Lv.3 needs 4 rugs; nothing happens with 2.
    await tester.tap(find.byKey(const ValueKey('detail-upgrade')));
    await tester.pumpAndSettle();
    expect(game.level(FurnitureKind.rug), 2);
  });

  testWidgets('a short tap on a cat opens its stat card', (tester) async {
    final game = await openHome(tester);
    final state = tester.state(find.byType(HomePage)) as dynamic;
    final controller = state.c;
    controller.tick(1 / 60);
    await tester.pump();
    final Offset anchor = controller.cats.first.anchor as Offset;
    await tester.tapAt(anchor - const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cat-stats')), findsOneWidget);
    expect(find.textContaining('골드 획득량'), findsOneWidget);
    expect(game.houseCats, isNotEmpty);
  });

  testWidgets('dragging a cat lifts it and letting go drops it', (tester) async {
    await openHome(tester);
    final state = tester.state(find.byType(HomePage)) as dynamic;
    final controller = state.c;
    controller.tick(1 / 60);
    await tester.pump();
    final cat = controller.cats.first;
    final Offset anchor = cat.anchor as Offset;
    final g = await tester.startGesture(anchor - const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(30, -40));
    await tester.pump(const Duration(milliseconds: 16));
    // Cats can overlap, so whichever cat is in front gets lifted.
    bool anyHeld() => (controller.cats as List).any((c) => c.isHeld as bool);
    expect(anyHeld(), isTrue);
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(anyHeld(), isFalse);
  });

  testWidgets('cat page: house cats can go to storage and come back', (tester) async {
    final game = await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-cats')));
    await tester.pumpAndSettle();
    expect(find.textContaining('집에 사는 고양이'), findsOneWidget);
    final first = game.houseCats.first;
    await tester.tap(find.byKey(ValueKey('store-${first.id}')));
    await tester.pumpAndSettle();
    expect(game.storedCats.map((c) => c.id), contains(first.id));
    await tester.tap(find.byKey(ValueKey('home-${first.id}')));
    await tester.pumpAndSettle();
    expect(game.houseCats.map((c) => c.id), contains(first.id));
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('moving job: pick a stage, see its furniture, start and give up', (tester) async {
    final game = await openHome(tester);
    game.save.gold = 1000;
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    // Stage 2 is locked until stage 1 is cleared.
    await tester.tap(find.byKey(const ValueKey('stage-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stage-detail')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('stage-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stage-detail')), findsOneWidget);
    expect(find.text('오늘 옮길 가구'), findsOneWidget);
    // A new furniture list costs stage x 20 gold.
    await tester.tap(find.byKey(const ValueKey('stage-refresh')));
    await tester.pumpAndSettle();
    expect(game.gold, 980);
    expect(find.byKey(const ValueKey('stage-refresh-note')), findsOneWidget);
    expect(game.save.offers, isNotEmpty);
    final offer = game.offerFor(stageOne());
    await tester.tap(find.byKey(const ValueKey('stage-start')));
    await tester.pumpAndSettle();
    expect(find.byType(PuzzlePage), findsOneWidget);
    expect(find.byKey(const ValueKey('puzzle-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('time-left')), findsOneWidget);
    final page = tester.state(find.byType(PuzzlePage)) as dynamic;
    expect(page.c.stage.furniture, offer.furniture, reason: "today's list is the one played");

    await tester.tap(find.byKey(const ValueKey('pause')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pause-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('give-up')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fail-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fail-stages')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stage-1')), findsOneWidget);
  });

  testWidgets('back button closes the furniture panel first', (tester) async {
    await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    expect(find.text('닫기'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('닫기'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  // Phones from small to very tall: nothing overflows.
  for (final (w, h, dpr) in const [
    (720.0, 1280.0, 2.0), // 360 x 640 dp
    (640.0, 1136.0, 2.0), // 320 x 568 dp, narrow
    (1440.0, 3200.0, 3.5), // tall flagship
    (1600.0, 2560.0, 2.0), // 800 x 1280 dp, tablet-ish
  ]) {
    testWidgets('lays out on ${w ~/ dpr}x${h ~/ dpr} dp', (tester) async {
      final game = await newGame(tester);
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(CatMovingApp(animate: false, game: game));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('title-tap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('arrival-card')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('arrival-ok')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-furniture')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('card-catHouse')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('furniture-detail')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-cats')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-move')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stage-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stage-start')));
      await tester.pumpAndSettle();
    });
  }
}
