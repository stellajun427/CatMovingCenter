import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cat_moving_center/game/cat.dart';
import 'package:cat_moving_center/game/furniture.dart';
import 'package:cat_moving_center/game/house_geometry.dart';
import 'package:cat_moving_center/game/room.dart';

void main() {
  final geo = HouseGeometry.fit(const Rect.fromLTWH(0, 60, 412, 560));

  group('Room', () {
    test('starts with a rug and a cushion placed', () {
      final room = Room.sample();
      expect(room.placed.map((p) => p.spec.kind),
          containsAll([FurnitureKind.rug, FurnitureKind.cushion]));
      expect(room.available(FurnitureKind.rug), 0);
      expect(room.available(FurnitureKind.sofa), 1);
    });

    test('solid furniture cannot overlap, rugs can go under it', () {
      final room = Room.sample();
      final sofa = room.place(FurnitureKind.sofa, const Point(0, 0));
      expect(sofa, isNotNull);
      expect(room.place(FurnitureKind.plant, const Point(1, 0)), isNull);
      // The rug at (1,2) lies under a cat tower placed on top of it.
      expect(room.place(FurnitureKind.catTower, const Point(1, 2)), isNotNull);
    });

    test('items stay inside the room', () {
      final room = Room.sample();
      expect(room.canPlace(FurnitureSpec.of(FurnitureKind.sofa), const Point(6, 0)),
          isFalse);
      expect(room.canPlace(FurnitureSpec.of(FurnitureKind.sofa), const Point(-1, 0)),
          isFalse);
    });
  });

  group('Cat', () {
    test('wanders and stays on the floor', () {
      final room = Room.sample();
      final cat = Cat(random: math.Random(1));
      for (var i = 0; i < 3000; i++) {
        cat.update(1 / 60, geo, room);
        if (cat.mode != CatMode.perched &&
            cat.mode != CatMode.jumpUp &&
            cat.mode != CatMode.jumpDown &&
            cat.mode != CatMode.landing) {
          expect(cat.pos.dx, inInclusiveRange(0, room.cols));
          expect(cat.pos.dy, inInclusiveRange(0, room.rows));
        }
      }
    });

    test('walks around solid furniture instead of through it', () {
      final room = Room.sample();
      // A wall of furniture across the middle, leaving the right side open.
      room.place(FurnitureKind.sofa, const Point(0, 2));
      room.place(FurnitureKind.bookshelf, const Point(3, 2));
      room.place(FurnitureKind.catTower, const Point(5, 2));
      final cat = Cat(random: math.Random(4));
      var blockedFrames = 0;
      for (var i = 0; i < 6000; i++) {
        cat.update(1 / 60, geo, room);
        if ((cat.mode == CatMode.walk || cat.mode == CatMode.approach) &&
            room.cellBlocked(cat.pos.dx.floor(), cat.pos.dy.floor())) {
          blockedFrames++;
        }
      }
      // Corners may be clipped a little, but the cat should not cut through.
      expect(blockedFrames, lessThan(120));
    });

    test('can be picked up, carried and dropped on the floor', () {
      final room = Room.sample();
      final cat = Cat(random: math.Random(2));
      cat.update(1 / 60, geo, room);
      expect(cat.hitTest(cat.anchor - Offset(0, geo.catSize * 0.5), geo), isTrue);
      cat.pickUp(cat.anchor);
      expect(cat.isHeld, isTrue);
      final dropAt = geo.floorToScreen(const Offset(1, 1)) - Offset(0, geo.catSize * 2);
      cat.dragTo(dropAt);
      for (var i = 0; i < 10; i++) {
        cat.update(1 / 60, geo, room);
      }
      cat.drop(geo, room);
      expect(cat.mode, CatMode.falling);
      for (var i = 0; i < 120; i++) {
        cat.update(1 / 60, geo, room);
      }
      expect(cat.isHeld, isFalse);
      expect(cat.mode, isNot(CatMode.falling));
      expect(cat.pos.dx, closeTo(1, 0.6));
    });

    test('no wobble: full size when picked up, and the tilt never overshoots', () {
      final room = Room.sample();
      final cat = Cat(random: math.Random(4));
      cat.update(1 / 60, geo, room);
      cat.pickUp(cat.anchor);
      var at = cat.anchor;
      for (var i = 0; i < 20; i++) {
        at = at + const Offset(12, 0); // drag right
        cat.dragTo(at);
        cat.update(1 / 60, geo, room);
        expect(cat.grabScale, 1);
      }
      final tilted = cat.swing;
      expect(tilted, lessThan(0));
      // Finger stops: the tilt eases back to 0 without swinging past it.
      for (var i = 0; i < 90; i++) {
        cat.dragTo(at);
        cat.update(1 / 60, geo, room);
        expect(cat.swing, lessThanOrEqualTo(0.0001));
        expect(cat.swing, greaterThanOrEqualTo(tilted - 0.0001));
      }
      expect(cat.swing.abs(), lessThan(0.01));
    });

    test('lands on furniture when dropped onto it', () {
      final room = Room.sample();
      final tower = room.place(FurnitureKind.catTower, const Point(5, 1))!;
      final cat = Cat(random: math.Random(3));
      cat.update(1 / 60, geo, room);
      cat.pickUp(cat.anchor);
      cat.dragTo(geo.catSpotOf(tower) - Offset(0, geo.catSize * 0.95));
      cat.drop(geo, room);
      for (var i = 0; i < 60; i++) {
        cat.update(1 / 60, geo, room);
      }
      expect(cat.perch, tower);
    });
  });
}
