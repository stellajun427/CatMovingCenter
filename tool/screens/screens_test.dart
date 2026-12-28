// The page tour presses the system back button the same way widget tests do.
// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member

// Draws each page to a PNG so the art can be checked without a phone.
// Run with: flutter test --update-goldens tool/screens
// (Text shows as boxes here; only the drawing and layout matter.)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/cat_coat.dart';
import 'package:cat_moving_center/core/models/cat_skill.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/missions.dart';
import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/painters/cat_look.dart';
import 'package:cat_moving_center/widgets/game_ui.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:cat_moving_center/home/pages/home_page.dart';
import 'package:cat_moving_center/main.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';
import 'package:cat_moving_center/puzzle/pages/puzzle_page.dart';

void main() {
  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
  }

  testWidgets('screens', (tester) async {
    // Note 20 size in dp, drawn at 1x to keep the files small.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await tester.runAsync(game.initialize);
    for (final k in FurnitureKind.values) {
      game.save.counts[k] = (game.save.counts[k] ?? 0) + 1;
    }
    game.save.gold = 1234;
    game.save.diamonds = 120;

    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await shot(tester, '01_title');
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    await shot(tester, '02a_attendance');
    await tester.tap(find.byKey(const ValueKey('attendance-ok')));
    await tester.pumpAndSettle();
    await shot(tester, '02_arrival');
    await tester.tap(find.byKey(const ValueKey('arrival-ok')));
    await tester.pumpAndSettle();
    final home = tester.state(find.byType(HomePage)) as dynamic;
    for (var i = 0; i < 240; i++) {
      home.c.tick(1 / 30);
    }
    await shot(tester, '03_home');
    await tester.tap(find.byKey(const ValueKey('call-now')));
    await tester.pumpAndSettle();
    await shot(tester, '03b_call_now');
    await tester.tap(find.byKey(const ValueKey('call-no')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('diamond-label')));
    await tester.pumpAndSettle();
    await shot(tester, '03c_shop');
    await tester.tap(find.byKey(const ValueKey('shop-close')));
    await tester.pumpAndSettle();
    for (final k in [FurnitureKind.catHouse, FurnitureKind.lamp, FurnitureKind.sofa, FurnitureKind.plant]) {
      game.placeAnywhere(k);
    }
    for (var i = 0; i < 300; i++) {
      home.c.tick(1 / 30);
    }
    await shot(tester, '04_home_furnished');
    final Offset anchor = home.c.cats.first.anchor as Offset;
    await tester.tapAt(anchor - const Offset(0, 20));
    await tester.pumpAndSettle();
    await shot(tester, '05_cat_stats');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    game.upgrade(FurnitureKind.rug);
    await tester.tap(find.byKey(const ValueKey('nav-furniture')));
    await tester.pumpAndSettle();
    await shot(tester, '06_panel');
    await tester.tap(find.byKey(const ValueKey('rarity-tab-legend')));
    await tester.pumpAndSettle();
    await shot(tester, '06b_panel_legend');
    await tester.tap(find.byKey(const ValueKey('rarity-tab-rare')));
    await tester.pumpAndSettle();
    await shot(tester, '06c_panel_rare');
    await tester.tap(find.byKey(const ValueKey('card-sofaRare')));
    await tester.pumpAndSettle();
    await shot(tester, '07b_detail_rare');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rarity-tab-common')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('card-catHouse')));
    await tester.pumpAndSettle();
    await shot(tester, '07_detail');
    await tester.binding.handlePopRoute();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-cats')));
    await tester.pumpAndSettle();
    await shot(tester, '08_cats');
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    await shot(tester, '09_stages');
    await tester.tap(find.byKey(const ValueKey('stage-1')));
    await tester.pumpAndSettle();
    await shot(tester, '10_stage_detail');
    await tester.tap(find.byKey(const ValueKey('stage-start')));
    await tester.pumpAndSettle();
    final puzzle = tester.state(find.byType(PuzzlePage)) as dynamic;
    for (var i = 0; i < 160; i++) {
      puzzle.c.tick(1 / 30);
    }
    await shot(tester, '11_puzzle');
    for (var i = 0; i < 900; i++) {
      puzzle.c.tick(1 / 30);
      if (puzzle.c.board.pieces.length >= 2) break;
    }
    // Drop a piece by clearing blocks under it a few times.
    await shot(tester, '12_puzzle_more');

    // Boxes and every kind of special block, to check how they look.
    final Board board = puzzle.c.board as Board;
    board.setCage(4, 1, 2);
    board.setCage(4, 2, 1);
    board.setCage(5, 5, 2);
    final specials = [Special.colorBomb, Special.bomb, Special.lineH, Special.lineV];
    var i = 0;
    for (final (t, r, c) in board.allTiles.toList()) {
      if (i >= specials.length) break;
      if (r == 6 && !board.caged(r, c)) t.special = specials[i++];
    }
    puzzle.c.tick(1 / 30); // repaint
    await shot(tester, '13_puzzle_boxes');

    // 냥냥펀치: armed, then the shop when none are left.
    for (var i = 0; i < 300 && !(puzzle.c.acceptsInput as bool); i++) {
      puzzle.c.tick(1 / 30);
    }
    await tester.tap(find.byKey(const ValueKey('punch')));
    await tester.pump();
    await shot(tester, '14_punch');
    await tester.tap(find.byKey(const ValueKey('punch')));
    await tester.pump();
    game.save.punches = 0;
    await tester.tap(find.byKey(const ValueKey('punch')));
    await tester.pump();
    await shot(tester, '15_punch_shop');
  });

  testWidgets('stage 13 with obstacles and rare pieces', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await tester.runAsync(game.initialize);
    for (final k in FurnitureKind.values) {
      game.save.counts[k] = (game.save.counts[k] ?? 0) + 1;
    }
    game.save.clearedStage = 12;
    game.save.offers[13] = [FurnitureKind.lampLegend, FurnitureKind.cushionRare, FurnitureKind.plantFine];

    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    for (final key in ['offline-ok', 'attendance-ok', 'arrival-ok']) {
      if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('stage-24')), 200);
    await tester.pumpAndSettle();
    await shot(tester, '16_stages_24');
    await tester.ensureVisible(find.byKey(const ValueKey('stage-13')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stage-13')));
    await tester.pumpAndSettle();
    await shot(tester, '17_stage13_detail');
    await tester.tap(find.byKey(const ValueKey('stage-start')));
    await tester.pumpAndSettle();
    final puzzle = tester.state(find.byType(PuzzlePage)) as dynamic;
    for (var i = 0; i < 30 * 40; i++) {
      puzzle.c.tick(1 / 30);
      final Board b = puzzle.c.board as Board;
      if (b.pieces.any((p) => p.isJunk) && b.pieces.any((p) => !p.isJunk) && i > 30 * 12) break;
    }
    for (var i = 0; i < 60; i++) {
      puzzle.c.tick(1 / 30);
    }
    await shot(tester, '18_puzzle_obstacles');
  });

  testWidgets('stage 24: holes, 2-hit boxes and the quit question', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await tester.runAsync(game.initialize);
    for (final k in FurnitureKind.values) {
      game.save.counts[k] = (game.save.counts[k] ?? 0) + 1;
    }
    game.save.clearedStage = 24;

    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    for (final key in ['offline-ok', 'attendance-ok', 'arrival-ok']) {
      if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('stage-24')), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stage-24')));
    await tester.pumpAndSettle();
    await shot(tester, '19_stage24_detail');
    await tester.tap(find.byKey(const ValueKey('stage-start')));
    await tester.pumpAndSettle();
    final puzzle = tester.state(find.byType(PuzzlePage)) as dynamic;
    for (var i = 0; i < 30 * 3; i++) {
      puzzle.c.tick(1 / 30);
    }
    await shot(tester, '20_puzzle_stage24');
    // One 2-hit box after its first hit looks like a 1-hit box.
    final Board board = puzzle.c.board as Board;
    final (r, c, _) = board.cages.firstWhere((x) => x.$3 == 2);
    board.setCage(r, c, 1);
    await tester.tap(find.byKey(const ValueKey('pause')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('give-up')));
    await tester.pumpAndSettle();
    await shot(tester, '21_quit_confirm');
  });

  testWidgets('coat gallery', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final pals = CoatPalette.values;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFFFFF3D6),
        body: Wrap(
          children: [
            for (var i = 0; i < CoatPattern.values.length * 2; i++)
              SizedBox(
                width: 68,
                height: 74,
                child: CatPortrait(
                  look: CatLook.forCoat(CatCoat(
                      CoatPattern.values[i % CoatPattern.values.length], pals[(i * 5) % pals.length])),
                  size: 64,
                ),
              ),
          ],
        ),
      ),
    ));
    await tester.pump();
    await shot(tester, '22_coat_gallery');
  });

  testWidgets('night 6: skills, second house, missions', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await tester.runAsync(game.initialize);
    final s = game.save;
    s.gold = 1 << 30;
    s.diamonds = 50;
    s.clearedStage = 6;
    for (final k in FurnitureKind.values) {
      s.counts[k] = (s.counts[k] ?? 0) + 1;
    }
    for (var i = 0; i < 3; i++) {
      game.expandHouse();
    }
    final looks = [
      (CoatPattern.tuxedo, CoatPalette.black, 3, CatSkill.goodFurniture, 0),
      (CoatPattern.hearts, CoatPalette.strawberry, 5, CatSkill.startRainbow, 0),
      (CoatPattern.cow, CoatPalette.choco, 2, CatSkill.time, 1),
      (CoatPattern.paws, CoatPalette.mint, 4, CatSkill.highCat, 1),
      (CoatPattern.rainbow, CoatPalette.lavender, 5, CatSkill.time, 1),
      (CoatPattern.points, CoatPalette.cream, 1, CatSkill.gold, -1),
      (CoatPattern.stars, CoatPalette.sky, 3, CatSkill.gold, -1),
    ];
    for (final c in s.cats) {
      c.inHouse = false;
    }
    var n = 0;
    for (final (pattern, palette, stars, skill, house) in looks) {
      s.cats.add(OwnedCat(
        id: s.nextCatId++,
        name: '새냥${n++}',
        breed: CatBreed.values.first,
        stars: stars,
        goldGain: 3 + stars,
        inHouse: house >= 0,
        house: house < 0 ? 0 : house,
        arrivedOn: s.lastVisitDay ?? '2026-12-22',
        skill: skill,
        coat: CatCoat(pattern, palette),
      ));
    }
    s.missionDay = dayKey(DateTime.now());
    s.missions = [
      Mission(MissionKind.clearStages, progress: 3),
      Mission(MissionKind.cages, progress: 4),
      Mission(MissionKind.punch, progress: 1, claimed: true),
    ];
    game.showHouse(0);
    // Pretend the game was closed for 11 hours: the card shows 8 hours' pay.
    s.lastSeenMillis = DateTime.now().millisecondsSinceEpoch - 11 * 3600 * 1000;
    game.resumed();

    await tester.pumpWidget(CatMovingApp(animate: false, game: game));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('title-tap')));
    await tester.pumpAndSettle();
    await shot(tester, '32_offline');
    for (final key in ['offline-ok', 'attendance-ok', 'arrival-ok']) {
      if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
    }
    final home = tester.state(find.byType(HomePage)) as dynamic;
    for (var i = 0; i < 200; i++) {
      home.c.tick(1 / 30);
    }
    await shot(tester, '23_home_house1');
    final Offset anchor = home.c.cats.first.anchor as Offset;
    await tester.tapAt(anchor - const Offset(0, 20));
    await tester.pumpAndSettle();
    await shot(tester, '24_cat_skill');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('house-next')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 200; i++) {
      home.c.tick(1 / 30);
    }
    await shot(tester, '25_home_house2');
    await tester.tap(find.byKey(const ValueKey('mission-button')));
    await tester.pumpAndSettle();
    await shot(tester, '26_missions');
    await tester.tap(find.byKey(const ValueKey('mission-claim-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mission-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-button')));
    await tester.pumpAndSettle();
    await shot(tester, '31_settings');
    await tester.tap(find.byKey(const ValueKey('settings-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-cats')));
    await tester.pumpAndSettle();
    await shot(tester, '27_cats_houses');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await shot(tester, '28_cats_more');
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-move')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stage-3')));
    await tester.pumpAndSettle();
    await shot(tester, '29_stage_skills');
    await tester.tap(find.byKey(const ValueKey('stage-start')));
    await tester.pumpAndSettle();
    final puzzle = tester.state(find.byType(PuzzlePage)) as dynamic;
    for (var i = 0; i < 30 * 3; i++) {
      puzzle.c.tick(1 / 30);
    }
    await shot(tester, '30_puzzle_start_bombs');
  });
}
