import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:cat_moving_center/puzzle/controllers/puzzle_controller.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';
import 'package:cat_moving_center/puzzle/models/puzzle_fx.dart';
import 'package:cat_moving_center/puzzle/services/puzzle_service.dart';

/// A simple player: prefers matches that dig under furniture.
(Cell, Cell)? pickMove(PuzzleService svc, Board b, math.Random rng) {
  final moves = <(Cell, Cell)>[];
  for (var r = 0; r < b.rows; r++) {
    for (var c = 0; c < b.cols; c++) {
      for (final n in [(r, c + 1), (r + 1, c)]) {
        if (svc.swapMakesMatch(b, (r, c), n)) moves.add(((r, c), n));
      }
    }
  }
  if (moves.isEmpty) return null;
  int score((Cell, Cell) m) {
    var s = 0;
    for (final (r, c) in [m.$1, m.$2]) {
      for (final p in b.pieces) {
        if (c >= p.col - 1 && c <= p.col + p.w && r > p.bottom) s += 3;
      }
      s += r; // lower is better
    }
    return s;
  }

  moves.shuffle(rng);
  moves.sort((a, z) => score(z).compareTo(score(a)));
  return moves.first;
}

Future<(PuzzleController, GameController)> play(int stageIndex, int seed) async {
  final game = GameController(runTimers: false, storage: StorageService.memory());
  await game.initialize();
  final c = PuzzleController(game: game, stage: StageDef.all[stageIndex], random: math.Random(seed));
  final svc = PuzzleService();
  final rng = math.Random(seed);
  var think = 0.0;
  for (var frame = 0; frame < 30 * 200 && c.phase != PuzzlePhase.ended; frame++) {
    c.tick(1 / 30);
    if (c.acceptsInput) {
      think += 1 / 30;
      if (think > 0.6) {
        think = 0;
        final m = pickMove(svc, c.board, rng);
        if (m != null) c.trySwap(m.$1, m.$2);
      }
    }
  }
  return (c, game);
}

void main() {
  test('a player can clear stage 1 and gets the furniture and gold', () async {
    var clears = 0;
    for (var seed = 0; seed < 5; seed++) {
      final (c, game) = await play(0, seed);
      expect(c.phase, PuzzlePhase.ended);
      if (c.result == PuzzleResult.cleared) {
        clears++;
        expect(c.collected.length, StageDef.goal);
        expect(c.reward, greaterThan(0));
        expect(game.clearedStage, 1);
        expect(game.owned(FurnitureKind.plant), greaterThanOrEqualTo(2));
      } else {
        expect(game.clearedStage, 0);
      }
    }
    expect(clears, greaterThanOrEqualTo(3));
  });

  test('later stages finish without errors', () async {
    for (final i in [5, 9, 11]) {
      final (c, _) = await play(i, 1);
      expect(c.phase, PuzzlePhase.ended, reason: 'stage ${i + 1}');
    }
  });

  test('running out of time fails and keeps nothing', () async {
    final game = GameController(runTimers: false, storage: StorageService.memory());
    await game.initialize();
    final before = game.owned(FurnitureKind.plant);
    final c = PuzzleController(game: game, stage: StageDef.all.first, random: math.Random(3));
    for (var i = 0; i < 30 * 130; i++) {
      c.tick(1 / 30);
    }
    expect(c.result, PuzzleResult.failed);
    expect(game.owned(FurnitureKind.plant), before);
    expect(game.clearedStage, 0);
  });
}
