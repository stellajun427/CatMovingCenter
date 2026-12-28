import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/sound.dart';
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

  /// Closes the attendance and "a new cat came" cards.
  Future<void> closeWelcome(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      final key = find.byKey(const ValueKey('offline-ok')).evaluate().isNotEmpty
          ? 'offline-ok'
          : find.byKey(const ValueKey('attendance-ok')).evaluate().isNotEmpty
          ? 'attendance-ok'
          : (find.byKey(const ValueKey('arrival-ok')).evaluate().isNotEmpty ? 'arrival-ok' : null);
      if (key == null) return;
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
  }

  /// Title -> house, with the attendance and "a new cat came" cards closed.
  Future<GameController> openHome(WidgetTester tester, {GameController? game}) async {
    phone(tester);
    game ??= await newGame(tester);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    await closeWelcome(tester);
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

  testWidgets('first visit: attendance diamonds, a cat arrives, then the house', (tester) async {
    phone(tester);
    final game = await newGame(tester);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('attendance-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('arrival-card')), findsNothing);
    expect(game.diamonds, 10);
    await tester.tap(find.byKey(const ValueKey('attendance-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('arrival-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('arrival-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('arrival-card')), findsNothing);
    // Starter cat plus today's visitor.
    expect(game.houseCats.length, 2);

    expect(find.text('이사 시작!'), findsOneWidget);
    expect(find.byKey(const ValueKey('gold-label')), findsOneWidget);
    expect(find.byKey(const ValueKey('diamond-label')), findsOneWidget);
    expect(find.byKey(const ValueKey('next-cat')), findsOneWidget);
    expect(find.textContaining('다음 고양이까지'), findsOneWidget);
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
    for (final kind in FurnitureKindRarity.commons) {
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

  testWidgets('upgrading furniture takes time, and under 10 minutes it can finish free', (tester) async {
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
    expect(find.byKey(const ValueKey('detail-stars')), findsOneWidget);
    // What the next star adds: a 3x1 rug goes from +15% to +24% cat gold.
    expect(find.byKey(const ValueKey('detail-upgrade-preview')), findsOneWidget);
    expect(find.text('강화하면 고양이 골드 +15% → +24%'), findsOneWidget);
    expect(find.text('높은 등급 고양이 확률 +3 → +6'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('detail-upgrade')));
    await tester.pumpAndSettle();
    // Gold is paid now, the new star comes when the time is up.
    expect(game.gold, lessThan(5000));
    expect(game.level(FurnitureKind.rug), 1);
    expect(game.upgrading, FurnitureKind.rug);
    expect(find.byKey(const ValueKey('detail-upgrading')), findsOneWidget);
    expect(find.text('무료 완성'), findsOneWidget);
    expect(find.text('강화가 끝나면 고양이 골드 +15% → +24%'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('detail-speedup')));
    await tester.pumpAndSettle();
    expect(game.level(FurnitureKind.rug), 2);
    expect(game.upgrading, isNull);
    expect(find.text('2/4'), findsOneWidget);
    // 3 stars needs 4 rugs; nothing happens with 2.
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
    // Quitting asks once more; the clock waits while it asks.
    await tester.tap(find.byKey(const ValueKey('give-up')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quit-confirm')), findsOneWidget);
    expect(find.text('정말로 그만할까요?'), findsOneWidget);
    expect(page.c.held as bool, isTrue);
    await tester.tap(find.byKey(const ValueKey('quit-stay')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quit-confirm')), findsNothing);
    expect(page.c.paused as bool, isFalse);
    expect(page.c.held as bool, isFalse);
    await tester.tap(find.byKey(const ValueKey('pause')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('give-up')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quit-yes')));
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

  testWidgets('shop: diamond packs come in free for now, gold costs diamonds', (tester) async {
    final game = await openHome(tester);
    final d0 = game.diamonds;
    final g0 = game.gold;
    await tester.tap(find.byKey(const ValueKey('diamond-label')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shop')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('buy-diamonds-0')));
    await tester.pumpAndSettle();
    expect(game.diamonds, d0 + 60);
    await tester.tap(find.byKey(const ValueKey('buy-gold-0')));
    await tester.pumpAndSettle();
    expect(game.diamonds, d0 + 50);
    expect(game.gold, g0 + 500);
  });

  testWidgets('call now brings a cat for 30, then 60, then 100 diamonds', (tester) async {
    final game = await openHome(tester);
    game.save.diamonds = 200;
    final cats = game.cats.length;
    for (final cost in [30, 60, 100]) {
      await tester.tap(find.byKey(const ValueKey('call-now')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('call-card')), findsOneWidget);
      expect(find.text('부르기 $cost'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('call-yes')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('arrival-card')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('arrival-ok')));
      await tester.pumpAndSettle();
    }
    expect(game.cats.length, cats + 3);
    expect(game.diamonds, 10);
    expect(game.callCost, isNull);
    await tester.tap(find.byKey(const ValueKey('call-now')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('call-card')), findsNothing);
  });

  testWidgets('a cat can be sent for adoption from the cat list, but not the last one', (tester) async {
    final game = await openHome(tester);
    await tester.tap(find.byKey(const ValueKey('nav-cats')));
    await tester.pumpAndSettle();
    final cat = game.cats.first;
    final gold = game.gold;
    await tester.tap(find.byKey(ValueKey('adopt-${cat.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('adopt-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('adopt-yes')));
    await tester.pumpAndSettle();
    expect(game.catById(cat.id), isNull);
    expect(game.gold, greaterThan(gold));
    expect(game.cats.length, 1);
    expect(find.byKey(ValueKey('adopt-${game.cats.first.id}')), findsNothing);
  });

  testWidgets('locked stages show how many furniture stars are missing', (tester) async {
    final game = await openHome(tester);
    game.save.clearedStage = 4;
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    // Fresh game: rug and cushion at 1 star = 2 stars. Stage 5 needs 7.
    expect(game.starSum, 2);
    expect(find.byKey(const ValueKey('stage-missing-5')), findsOneWidget);
    expect(find.text('5개 모자라요'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stage-5')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stage-detail')), findsNothing);
    // Cleared stages stay open.
    await tester.tap(find.byKey(const ValueKey('stage-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stage-detail')), findsOneWidget);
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
      expect(find.byKey(const ValueKey('attendance-card')), findsOneWidget);
      await closeWelcome(tester);
      await tester.tap(find.byKey(const ValueKey('diamond-label')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop')), findsOneWidget);
      await tester.binding.handlePopRoute();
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

  testWidgets('furniture tab shows each rarity on its own tab', (tester) async {
    final game = await newGame(tester);
    game.save.counts[FurnitureKind.sofaLegend] = 1;
    await openHome(tester, game: game);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    for (final r in Rarity.values) {
      expect(find.byKey(ValueKey('rarity-tab-${r.name}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('card-sofaLegend')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rarity-tab-legend')));
    await tester.pumpAndSettle();
    for (final kind in FurnitureKindRarity.commons) {
      expect(find.byKey(ValueKey('card-${kind.withRarity(Rarity.legend).name}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('card-sofaLegend')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-rarity')), findsOneWidget);
    expect(find.text('황금 소파'), findsWidgets);
  });

  testWidgets('settings: gear at the top right turns sound and vibration off and on', (tester) async {
    final played = <String>[];
    const channel = MethodChannel('cat_moving_center/sound');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      played.add((call.arguments as Map)['name'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final game = await openHome(tester);
    final gear = tester.getCenter(find.byKey(const ValueKey('settings-button')));
    expect(gear.dx, greaterThan(tester.view.physicalSize.width / tester.view.devicePixelRatio * 0.8));
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-card')), findsOneWidget);
    expect(played, contains('click'));
    expect(game.soundOn, isTrue);
    await tester.tap(find.byKey(const ValueKey('settings-sound')));
    await tester.pumpAndSettle();
    expect(game.soundOn, isFalse);
    expect(Sound.on, isFalse);
    await tester.tap(find.byKey(const ValueKey('settings-vibration')));
    await tester.pumpAndSettle();
    expect(game.vibrationOn, isFalse);
    await tester.tap(find.byKey(const ValueKey('settings-sound')));
    await tester.pumpAndSettle();
    expect(game.soundOn, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-card')), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-close')));
    await tester.pumpAndSettle();
    // A tap on a cat says meow.
    played.clear();
    final home = tester.state(find.byType(HomePage)) as dynamic;
    final Offset anchor = home.c.cats.first.anchor as Offset;
    await tester.tapAt(anchor - const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(played.where((n) => n.startsWith('meow')), isNotEmpty);
    // Turned off, nothing plays.
    game.setSoundOn(false);
    played.clear();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    game.setSoundOn(true);
  });

  testWidgets('opening the game shows what the cats made while away, before anything else', (tester) async {
    phone(tester);
    var now = DateTime(2026, 12, 28, 9);
    final game = GameController(runTimers: false, storage: StorageService.memory(), clock: () => now);
    await tester.runAsync(game.initialize);
    now = now.add(const Duration(hours: 11));
    game.resumed();
    expect(game.offlineReport!.capped, isTrue);
    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('offline-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('attendance-ok')), findsNothing);
    expect(find.textContaining('8시간'), findsWidgets);
    expect(find.text('+${game.offlineReport!.gold}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('offline-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('offline-card')), findsNothing);
    expect(game.offlineReport, isNull);
  });
}
