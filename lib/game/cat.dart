import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'furniture.dart';
import 'house_geometry.dart';
import 'room.dart';
import '../painters/cat_look.dart';

export '../core/models/catalog.dart' show CatBreed;

enum CatMode {
  idle,
  walk,
  approach,
  jumpUp,
  perched,
  jumpDown,
  rest,
  held,
  falling,
  landing,
}

enum CatPose { stand, walk, sit, sleep, held, fall, land, jump }

enum CatFace { normal, happy, surprised, sleepy, blink }

/// A small floating effect (heart, dust puff) drawn near the cat.
class CatParticle {
  CatParticle(this.kind, this.pos, this.vel, this.life, {this.label});
  final String kind; // 'heart' | 'dust' | 'z' | 'coin'
  final String? label;
  Offset pos;
  Offset vel;
  double life;
  double age = 0;
}

/// The cat living in the house: a small state machine that wanders,
/// climbs onto furniture, naps, and can be picked up and dropped.
class Cat {
  Cat({
    this.id = 0,
    this.look = CatLook.cheese,
    math.Random? random,
    Offset? start,
  }) : _rng = random ?? math.Random() {
    if (start != null) {
      pos = start;
      _target = start;
    }
  }

  final math.Random _rng;

  /// Which owned cat this is (0 for a sample cat).
  final int id;
  final CatLook look;

  /// Lets the house keep two cats off the same seat.
  bool Function(PlacedFurniture item)? isSpotTaken;

  CatMode mode = CatMode.idle;
  double _modeTime = 0;
  double _modeDuration = 1.2;

  /// Position on the floor in grid units (used whenever the cat is on the floor).
  Offset pos = const Offset(3.5, 3.4);
  Offset _target = const Offset(3.5, 3.4);
  final List<Offset> _path = [];
  double facing = 1; // 1 = right, -1 = left

  PlacedFurniture? perch;
  Point<int>? _perchCell;
  PlacedFurniture? _approachItem;

  /// The furniture this cat is on or heading for. Only one cat at a time
  /// may use a piece of furniture.
  PlacedFurniture? get claimed => perch ?? _approachItem;

  // Jump / fall animation endpoints (screen space).
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _travel = 0.3;
  bool _landOnFloor = true;

  // Held state.
  Offset heldAt = Offset.zero; // finger (scruff) position
  double swing = 0; // radians
  double _swingVel = 0;
  double _lastHeldX = 0;

  // Fun extras.
  double walkPhase = 0;
  double time = 0;
  double _blinkTimer = 2;
  double blink = 0; // 0..1 eyelid closing
  double hop = 0; // reaction hop height 0..1
  double _hopTime = 0;
  String? bubble;
  double _bubbleTime = 0;
  final List<CatParticle> particles = [];

  /// Where the cat is drawn: the point under its feet (or its scruff while held).
  Offset anchor = Offset.zero;

  bool get isHeld => mode == CatMode.held;

  double get depth {
    switch (mode) {
      case CatMode.held:
      case CatMode.falling:
        return 999;
      case CatMode.perched:
      case CatMode.jumpUp:
        return (perch ?? _approachItem)?.depth ?? pos.dy;
      default:
        return pos.dy;
    }
  }

  /// The furniture the cat should be drawn right after (it sits on it).
  PlacedFurniture? get drawnOn {
    if (mode == CatMode.perched) return perch;
    if (mode == CatMode.jumpUp) return _approachItem;
    if (mode == CatMode.landing && !_landOnFloor) return perch;
    return null;
  }

  CatPose get pose {
    switch (mode) {
      case CatMode.walk:
      case CatMode.approach:
        return CatPose.walk;
      case CatMode.perched:
        return perch?.spec.catSpotSleeps == true ? CatPose.sleep : CatPose.sit;
      case CatMode.rest:
        return CatPose.sleep;
      case CatMode.held:
        return CatPose.held;
      case CatMode.falling:
        return CatPose.fall;
      case CatMode.landing:
        return CatPose.land;
      case CatMode.jumpUp:
      case CatMode.jumpDown:
        return CatPose.jump;
      case CatMode.idle:
        return _modeDuration > 2.6 ? CatPose.sit : CatPose.stand;
    }
  }

  CatFace get face {
    switch (mode) {
      case CatMode.held:
      case CatMode.falling:
        return CatFace.surprised;
      case CatMode.rest:
        return CatFace.sleepy;
      case CatMode.perched:
        if (perch?.spec.catSpotSleeps == true) return CatFace.sleepy;
        break;
      default:
        break;
    }
    if (hop > 0) return CatFace.happy;
    if (blink > 0.6) return CatFace.blink;
    return CatFace.normal;
  }

  /// A quick springy grow when the cat is first picked up (1 = normal size).
  double get grabScale {
    if (mode != CatMode.held || _modeTime >= 0.35) return 1;
    final t = _modeTime / 0.35;
    return 1 - 0.14 * math.cos(t * math.pi * 2.5) * (1 - t);
  }

  /// Landing squash 0..1.
  double get squash {
    if (mode != CatMode.landing) return 0;
    final t = (_modeTime / _modeDuration).clamp(0.0, 1.0);
    return math.sin(t * math.pi) * (1 - t * 0.3);
  }

  void _setMode(CatMode m, [double duration = 0]) {
    mode = m;
    _modeTime = 0;
    _modeDuration = duration;
  }

  void say(String text, [double seconds = 1.4]) {
    bubble = text;
    _bubbleTime = seconds;
  }

  double _rand(double a, double b) => a + _rng.nextDouble() * (b - a);

  // ---------------------------------------------------------------- input

  /// Is the screen point on the cat?
  bool hitTest(Offset p, HouseGeometry g) {
    final s = g.catSize;
    final Rect r;
    if (mode == CatMode.held) {
      r = Rect.fromLTWH(anchor.dx - s * 0.5, anchor.dy - s * 0.2, s, s * 1.1);
    } else {
      r = Rect.fromLTWH(anchor.dx - s * 0.62, anchor.dy - s * 1.05 - hop * s * 0.3,
          s * 1.24, s * 1.15);
    }
    return r.inflate(s * 0.12).contains(p);
  }

  /// Tap on the cat: a happy little hop and a heart.
  void pet() {
    if (mode == CatMode.held || mode == CatMode.falling) return;
    _hopTime = 0.45;
    if (mode == CatMode.rest) {
      _setMode(CatMode.idle, _rand(0.8, 1.6));
    }
    const lines = ['냥!', '냐옹~', '골골골', '냥냥'];
    say(lines[_rng.nextInt(lines.length)]);
    particles.add(CatParticle('heart', anchor + const Offset(0, -10),
        Offset(_rand(-12, 12), -40), 1.1));
  }

  void pickUp(Offset finger) {
    _path.clear();
    perch = null;
    _perchCell = null;
    _approachItem = null;
    heldAt = finger;
    _lastHeldX = finger.dx;
    swing = 0;
    _swingVel = 0;
    hop = 0;
    _hopTime = 0;
    _setMode(CatMode.held);
    say(_rng.nextBool() ? '냐앗!' : '어디 가냥?', 1.2);
  }

  void dragTo(Offset finger) {
    if (mode != CatMode.held) return;
    heldAt = finger;
  }

  /// Where a held cat would land if let go now: the furniture it would sit
  /// on (if any) and the screen point under its feet.
  (PlacedFurniture?, Offset) landingFor(HouseGeometry g, Room room) {
    final feet = heldAt + Offset(0, g.catSize * 0.95);
    PlacedFurniture? best;
    var bestDist = g.catSize * 0.75;
    for (final item in room.catSpots) {
      if (isSpotTaken?.call(item) ?? false) continue;
      final d = (g.catSpotOf(item) - feet).distance;
      if (d < bestDist) {
        bestDist = d;
        best = item;
      }
    }
    if (best != null) return (best, g.catSpotOf(best));
    final gp = _clampFloor(g.screenToFloor(feet), room);
    return (null, g.floorToScreen(gp));
  }

  static Offset _clampFloor(Offset gp, Room room) => Offset(
      gp.dx.clamp(0.35, room.cols - 0.35), gp.dy.clamp(0.25, room.rows - 0.2));

  /// Puts the cat back on the floor if the room changed size under it.
  void keepInside(Room room) => pos = _clampFloor(pos, room);

  void drop(HouseGeometry g, Room room) {
    if (mode != CatMode.held) return;
    _from = heldAt + Offset(0, g.catSize * 0.95);
    final (best, point) = landingFor(g, room);
    _to = point;
    if (best != null) {
      perch = best;
      _perchCell = best.cell;
      _landOnFloor = false;
      pos = Offset(best.cell.x + best.spec.cols / 2, best.depth);
    } else {
      pos = g.screenToFloor(point);
      _landOnFloor = true;
    }
    final dy = _to.dy - _from.dy;
    final gravity = g.catSize * 16;
    _travel = dy > 0 ? math.sqrt(2 * dy / gravity).clamp(0.12, 0.9) : 0.18;
    _setMode(CatMode.falling, _travel);
  }

  // --------------------------------------------------------------- update

  void update(double dt, HouseGeometry g, Room room) {
    time += dt;
    _modeTime += dt;

    // Blinking.
    _blinkTimer -= dt;
    if (_blinkTimer <= 0) {
      blink = 1;
      _blinkTimer = _rand(2.0, 4.5);
    }
    blink = math.max(0, blink - dt * 7);

    // Reaction hop.
    if (_hopTime > 0) {
      _hopTime -= dt;
      final t = 1 - (_hopTime / 0.45).clamp(0.0, 1.0);
      hop = math.sin(t * math.pi);
    } else {
      hop = 0;
    }

    if (_bubbleTime > 0) {
      _bubbleTime -= dt;
      if (_bubbleTime <= 0) bubble = null;
    }

    // Particles.
    for (final p in particles) {
      p.age += dt;
      p.pos += p.vel * dt;
    }
    particles.removeWhere((p) => p.age >= p.life);

    // If the furniture under the cat was moved or put away, jump off.
    if (perch != null && mode == CatMode.perched) {
      final stillThere = room.placed.contains(perch) && perch!.cell == _perchCell;
      if (!stillThere) {
        _from = anchor;
        final gp = g.screenToFloor(anchor);
        pos = Offset(gp.dx.clamp(0.35, room.cols - 0.35),
            gp.dy.clamp(0.25, room.rows - 0.2));
        perch = null;
        _landOnFloor = true;
        _to = g.floorToScreen(pos);
        final dy = math.max(0.0, _to.dy - _from.dy);
        _travel = math.sqrt(2 * dy / (g.catSize * 16)).clamp(0.15, 0.8);
        say('!', 0.9);
        _setMode(CatMode.falling, _travel);
      }
    }
    if (_approachItem != null && !room.placed.contains(_approachItem)) {
      _approachItem = null;
      if (mode == CatMode.approach || mode == CatMode.jumpUp) {
        _setMode(CatMode.idle, 1);
      }
    }

    switch (mode) {
      case CatMode.idle:
        anchor = g.floorToScreen(pos);
        if (_modeTime >= _modeDuration) _decide(g, room);
        break;

      case CatMode.walk:
      case CatMode.approach:
        _walk(dt, g);
        anchor = g.floorToScreen(pos);
        break;

      case CatMode.jumpUp:
      case CatMode.jumpDown:
        final t = (_modeTime / _modeDuration).clamp(0.0, 1.0);
        final arc = g.catSize * 0.55 + (_from.dy - _to.dy).abs() * 0.15;
        anchor = Offset.lerp(_from, _to, t)! - Offset(0, math.sin(t * math.pi) * arc);
        if (t >= 1) {
          if (mode == CatMode.jumpUp && _approachItem != null) {
            perch = _approachItem;
            _perchCell = perch!.cell;
            _approachItem = null;
            final sleeps = perch!.spec.catSpotSleeps;
            if (sleeps) say('Zzz', 1.6);
            _setMode(CatMode.perched, sleeps ? _rand(8, 14) : _rand(4, 9));
          } else {
            _setMode(CatMode.idle, _rand(0.6, 1.4));
          }
        }
        break;

      case CatMode.perched:
        if (perch != null) anchor = g.catSpotOf(perch!);
        if (perch?.spec.catSpotSleeps == true) _emitZ(dt);
        if (_modeTime >= _modeDuration && perch != null) {
          final item = perch!;
          _from = anchor;
          pos = Offset(
            (item.cell.x + item.spec.cols / 2 + _rand(-0.6, 0.6))
                .clamp(0.35, room.cols - 0.35),
            (item.depth + 0.45).clamp(0.25, room.rows - 0.2),
          );
          _to = g.floorToScreen(pos);
          facing = _to.dx >= _from.dx ? 1 : -1;
          perch = null;
          _setMode(CatMode.jumpDown, 0.45);
        }
        break;

      case CatMode.rest:
        anchor = g.floorToScreen(pos);
        _emitZ(dt);
        if (_modeTime >= _modeDuration) _setMode(CatMode.idle, _rand(0.8, 1.5));
        break;

      case CatMode.held:
        // Dangle: swing follows how fast the finger moves sideways.
        final vx = dt > 0 ? (heldAt.dx - _lastHeldX) / dt : 0.0;
        _lastHeldX = heldAt.dx;
        final targetSwing = (-vx / 900).clamp(-0.7, 0.7);
        _swingVel += ((targetSwing - swing) * 60 - _swingVel * 7) * dt;
        swing += _swingVel * dt;
        anchor = heldAt;
        if (vx.abs() > 40) facing = vx > 0 ? 1 : -1;
        break;

      case CatMode.falling:
        final t = (_modeTime / _modeDuration).clamp(0.0, 1.0);
        anchor = Offset(
          _from.dx + (_to.dx - _from.dx) * t,
          _from.dy + (_to.dy - _from.dy) * t * t,
        );
        swing *= math.pow(0.02, dt).toDouble();
        if (t >= 1) {
          anchor = _to;
          for (var i = 0; i < 5; i++) {
            particles.add(CatParticle(
                'dust',
                _to + Offset(_rand(-12, 12), -2),
                Offset(_rand(-45, 45), _rand(-25, -8)),
                0.5));
          }
          _setMode(CatMode.landing, 0.32);
        }
        break;

      case CatMode.landing:
        anchor = (_landOnFloor || perch == null)
            ? g.floorToScreen(pos)
            : g.catSpotOf(perch!);
        if (_modeTime >= _modeDuration) {
          if (_landOnFloor || perch == null) {
            perch = null;
            if (_rng.nextDouble() < 0.6) say(_rng.nextBool() ? '휴~' : '냥!', 1.0);
            _setMode(CatMode.idle, _rand(0.8, 1.8));
          } else {
            final sleeps = perch!.spec.catSpotSleeps;
            say(sleeps ? '폭신~' : '좋다냥', 1.2);
            _setMode(CatMode.perched, sleeps ? _rand(7, 12) : _rand(4, 8));
          }
        }
        break;
    }

    if (mode == CatMode.walk || mode == CatMode.approach) {
      walkPhase += dt * 9;
    }
  }

  double _zTimer = 0;
  void _emitZ(double dt) {
    _zTimer -= dt;
    if (_zTimer <= 0) {
      _zTimer = 1.1;
      particles.add(CatParticle('z', anchor + Offset(facing * 14, -30),
          Offset(facing * 8, -22), 1.6));
    }
  }

  void _walk(double dt, HouseGeometry g) {
    final from = g.floorToScreen(pos);
    final waypoint = _path.isNotEmpty ? _path.first : _target;
    final to = g.floorToScreen(waypoint);
    final delta = to - from;
    final dist = delta.distance;
    final speed = g.catSize * 0.85;
    if (delta.dx.abs() > 1) facing = delta.dx > 0 ? 1 : -1;
    if (dist <= speed * dt && _path.isNotEmpty) {
      pos = waypoint;
      _path.removeAt(0);
      return;
    }
    if (dist <= speed * dt) {
      pos = _target;
      if (mode == CatMode.approach && _approachItem != null) {
        _from = g.floorToScreen(pos);
        _to = g.catSpotOf(_approachItem!);
        facing = _to.dx >= _from.dx ? 1 : -1;
        final h = (_from.dy - _to.dy).abs();
        _setMode(CatMode.jumpUp, h < g.cellW ? 0.3 : 0.5);
      } else {
        _setMode(CatMode.idle, _rand(1.0, 3.6));
      }
      return;
    }
    final step = delta / dist * speed * dt;
    pos = g.screenToFloor(from + step);
  }

  void _decide(HouseGeometry g, Room room) {
    final roll = _rng.nextDouble();
    final spots = room.catSpots
        .where((p) => !(isSpotTaken?.call(p) ?? false))
        .toList();
    if (spots.isNotEmpty && roll < 0.32) {
      final item = spots[_rng.nextInt(spots.length)];
      _approachItem = item;
      _target = Offset(
        (item.cell.x + item.spec.cols / 2).clamp(0.35, room.cols - 0.35),
        (item.depth + 0.35).clamp(0.25, room.rows - 0.2),
      );
      if (_planPath(room)) {
        _setMode(CatMode.approach);
        return;
      }
      _approachItem = null;
    }
    if (roll < 0.42) {
      say('하암~', 1.2);
      _setMode(CatMode.rest, _rand(5, 9));
      return;
    }
    // Wander to a free spot on the floor that can be reached.
    for (var i = 0; i < 12; i++) {
      final x = _rand(0.5, room.cols - 0.5);
      final y = _rand(0.4, room.rows - 0.3);
      if (room.cellBlocked(x.floor(), y.floor())) continue;
      _target = Offset(x, y);
      if (_planPath(room)) {
        _setMode(CatMode.walk);
        return;
      }
    }
    _setMode(CatMode.idle, _rand(1.0, 2.0));
  }

  /// Plans a route around solid furniture to [_target] through free cells
  /// (breadth-first search on the floor grid). Returns false if unreachable.
  bool _planPath(Room room) {
    _path.clear();
    final start = (
      pos.dx.floor().clamp(0, room.cols - 1),
      pos.dy.floor().clamp(0, room.rows - 1)
    );
    final goal = (
      _target.dx.floor().clamp(0, room.cols - 1),
      _target.dy.floor().clamp(0, room.rows - 1)
    );
    if (room.cellBlocked(goal.$1, goal.$2)) return false;
    final prev = <(int, int), (int, int)>{};
    final queue = <(int, int)>[start];
    final seen = <(int, int)>{start};
    var found = start == goal;
    while (queue.isNotEmpty && !found) {
      final c = queue.removeAt(0);
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final n = (c.$1 + d.$1, c.$2 + d.$2);
        if (n.$1 < 0 || n.$2 < 0 || n.$1 >= room.cols || n.$2 >= room.rows) continue;
        if (seen.contains(n) || room.cellBlocked(n.$1, n.$2)) continue;
        seen.add(n);
        prev[n] = c;
        if (n == goal) {
          found = true;
          break;
        }
        queue.add(n);
      }
    }
    if (!found) return false;
    final cells = <(int, int)>[];
    var c = goal;
    while (c != start) {
      cells.add(c);
      c = prev[c]!;
    }
    // Waypoints are cell centres, skipping the goal cell (we walk to the
    // exact target instead).
    for (final cell in cells.reversed) {
      if (cell == goal) break;
      _path.add(Offset(cell.$1 + 0.5, cell.$2 + 0.55));
    }
    return true;
  }
}
