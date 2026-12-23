import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/game/furniture.dart';
import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/game/cat.dart';
import 'package:cat_moving_center/game/house_geometry.dart';
import 'package:cat_moving_center/game/room.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';
import 'package:cat_moving_center/puzzle/services/puzzle_service.dart';

Board fromRows(List<String> rows) {
  final b = Board(rows[0].length, rows.length);
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      b.setTile(r, c, b.newTile(int.parse(rows[r][c])));
    }
  }
  return b;
}

void main() {
  final geo = HouseGeometry.fit(const Rect.fromLTWH(0, 60, 412, 560));

  test('only one cat can use a piece of furniture', () {
    final room = Room.sample();
    final tower = room.place(FurnitureKind.catTower, const Point(5, 1))!;
    final a = Cat(random: math.Random(3));
    final b = Cat(random: math.Random(7));
    a.isSpotTaken = (item) => b.claimed == item;
    b.isSpotTaken = (item) => a.claimed == item;
    for (final cat in [a, b]) {
      cat.update(1 / 60, geo, room);
      cat.pickUp(cat.anchor);
      cat.dragTo(geo.catSpotOf(tower) - Offset(0, geo.catSize * 0.95));
      cat.drop(geo, room);
      for (var i = 0; i < 60; i++) {
        a.update(1 / 60, geo, room);
        b.update(1 / 60, geo, room);
      }
    }
    expect(a.perch, tower);
    expect(b.perch, isNot(tower));
  });

  test('furniture breaks only the top row when it comes in', () {
    final svc = PuzzleService(random: math.Random(2));
    // Find a kind that is at least 2 cells tall.
    final tall = FurnitureKind.values.firstWhere((k) => FurnitureInfo.of(k).ph >= 2);
    final info = FurnitureInfo.of(tall);
    final b = fromRows(['1234', '2341', '3412', '4123', '1234', '2341']);
    final before = b.allTiles.length;
    final (p, removed) = svc.spawnPiece(b, tall)!;
    expect(removed.length, info.pw);
    expect(removed.every((r) => r.row == 0), isTrue);
    expect(b.allTiles.length, before - info.pw);
    expect(p.bottom, 0);
    // Rows under the top row keep their blocks.
    for (var c = p.col; c < p.col + p.w; c++) {
      expect(b.tile(1, c), isNotNull);
    }
  });

  test('settings are saved with the game', () {
    final s = SaveData.fresh('2026-12-24');
    expect(s.soundOn, isTrue);
    expect(s.vibrationOn, isTrue);
    s.soundOn = false;
    s.soundVolume = 0.35;
    s.vibrationOn = false;
    final back = SaveData.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
    expect(back.soundOn, isFalse);
    expect(back.soundVolume, closeTo(0.35, 1e-9));
    expect(back.vibrationOn, isFalse);
    // Older saves have no settings: sound and vibration start on.
    final old = SaveData.fromJson({'gold': 5});
    expect(old.soundOn, isTrue);
    expect(old.soundVolume, closeTo(0.8, 1e-9));
  });
}
