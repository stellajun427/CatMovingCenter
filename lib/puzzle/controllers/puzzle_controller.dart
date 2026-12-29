import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/controllers/game_controller.dart';
import '../../core/models/cat_skill.dart';
import '../../core/models/catalog.dart';
import '../../core/models/economy.dart';
import '../../core/models/missions.dart';
import '../../core/models/stage_data.dart';
import '../../core/services/game_service.dart';
import '../../core/services/sound.dart';
import '../models/board.dart';
import '../models/puzzle_fx.dart';
import '../services/puzzle_service.dart';

/// Runs one moving job: the board, the clock, the furniture drops and the
/// animations the page draws. The page calls [tick] every frame and passes
/// on touches; it never changes the board itself.
class PuzzleController extends ChangeNotifier {
  PuzzleController({
    required this.game,
    required this.stage,
    math.Random? random,
  })  : _service = PuzzleService(random: random),
        _rng = random ?? math.Random() {
    final layout = stage.layout;
    board = _service.generate(layout.cols, layout.rows, stage.colors, holes: layout.holes);
    _service.placeCages(board, layout.cages, stage.colors);
    skills = game.skillBonus;
    timeLeft = (stage.seconds + skills.seconds).toDouble();
    _placeStartBombs();
  }

  /// What the cats living in houses add to this stage.
  late final SkillBonus skills;

  /// Seconds the stage starts with (60 plus the cats' time skills).
  int get startSeconds => stage.seconds + skills.seconds;

  /// Bombs from 5★ cats' skills, put on random free blocks before the start.
  void _placeStartBombs() {
    final kinds = [
      for (var i = 0; i < skills.startLine; i++) _rng.nextBool() ? Special.lineH : Special.lineV,
      for (var i = 0; i < skills.startBomb; i++) Special.bomb,
      for (var i = 0; i < skills.startRainbow; i++) Special.colorBomb,
    ];
    if (kinds.isEmpty) return;
    final cells = <(int, int)>[
      for (var r = 2; r < rows; r++)
        for (var c = 0; c < cols; c++)
          if (board.usable(r, c) &&
              !board.caged(r, c) &&
              board.tile(r, c)?.special == Special.none)
            (r, c),
    ]..shuffle(_rng);
    for (var i = 0; i < kinds.length && i < cells.length; i++) {
      final (r, c) = cells[i];
      board.tile(r, c)!.special = kinds[i];
    }
  }

  /// Board size; each stage has its own.
  int get cols => board.cols;
  int get rows => board.rows;

  /// Seconds before the clock starts.
  static const readySeconds = 1.8;

  /// Only one piece of furniture is on the board at a time: the next one
  /// drops this long after the last one is moved off.
  static const nextPieceDelay = 1.0;

  final GameController game;
  final StageDef stage;
  final PuzzleService _service;
  final math.Random _rng;
  late Board board;

  PuzzlePhase _phase = PuzzlePhase.ready;
  PuzzlePhase get phase => _phase;
  PuzzleResult _result = PuzzleResult.none;
  PuzzleResult get result => _result;

  /// Gold paid out on clear.
  int reward = 0;

  /// Diamonds for a first clear (0 on a replay).
  int rewardDiamonds = 0;

  /// The three pieces are moved: the job counts as done. Play goes on until
  /// the clock runs out or the player stops, for extra furniture.
  bool _cleared = false;
  bool get cleared => _cleared;

  /// Furniture moved after the clear. Each piece is kept right away.
  final List<FurnitureKind> extras = [];
  FurnitureKind? _extraNext;

  /// Seconds left on the "이사 완료" flash shown at the clear.
  double clearFlash = 0;

  // ------------------------------------------------------------ items

  /// 냥냥펀치 is armed: the next tap breaks one block.
  bool punchMode = false;
  int punchesUsed = 0;
  bool get canUsePunch => punchesUsed < Economy.punchesPerStage;

  bool _paused = false;
  bool get paused => _paused;

  double timeLeft = 0;
  double readyLeft = readySeconds;

  /// Furniture lifted off the board, in order.
  final List<FurnitureKind> collected = [];

  /// How many of [StageDef.furniture] have been dropped in.
  int dropped = 0;
  FurnitureKind? get nextFurniture => dropped < stage.furniture.length
      ? stage.furniture[dropped]
      : (_cleared ? _extraNext : null);
  double _spawnClock = 0;

  /// Obstacles (from stage 13): seconds since the last one, and how many
  /// have been cleared off the board.
  double _junkClock = 0;
  int junkCleared = 0;

  /// Bonus gold already paid for trash cleared this stage.
  int junkGold = 0;

  /// Drawing offsets in cells (where a block or piece is drawn, relative to
  /// its board cell), by tile or piece id. They slide back to zero.
  final Map<int, (double, double)> offsets = {};
  final Map<int, double> _speed = {};

  final List<PopFx> pops = [];
  final List<BlastFx> blasts = [];
  final List<CollectFx> lifts = [];
  final List<FloatText> floats = [];

  /// Boxes that just took a hit, by cell (row * cols + col): time left on
  /// their shake.
  final Map<int, double> boxShake = {};

  Cell? selected;
  Cell? _swapA;
  Cell? _swapB;
  Set<Cell> _swapped = {};
  bool _needGravity = false;
  double _wait = 0;
  int _combo = 0;
  double _idleTime = 0;
  double _endDelay = 0;
  bool _showResult = false;

  /// The result card shows a moment after the last piece lands.
  bool get showResult => _showResult;

  /// Two cells that would make a match, shown after a while without moves.
  (Cell, Cell)? hint;

  double time = 0;

  // ----------------------------------------------------------------- clock

  /// The clock stops while the item shop is open.
  bool _held = false;
  bool get held => _held;
  set held(bool v) {
    _held = v;
    notifyListeners();
  }

  void tick(double dt) {
    if (_paused || _held) return;
    time += dt;
    if (clearFlash > 0) clearFlash = math.max(0, clearFlash - dt);
    _animate(dt);
    switch (_phase) {
      case PuzzlePhase.ready:
        readyLeft -= dt;
        if (readyLeft <= 0) {
          _phase = PuzzlePhase.idle;
          _spawnClock = nextPieceDelay; // the first piece comes right away
          _junkClock = stage.obstacleEvery - 7; // first obstacle a bit later
        }
      case PuzzlePhase.idle:
        _runClock(dt);
        if (_phase != PuzzlePhase.idle) break;
        _idleTime += dt;
        if (_idleTime > 6 && hint == null) {
          hint = _service.findMove(board);
        }
        _maybeSpawn(dt);
        if (_phase == PuzzlePhase.idle) _maybeSpawnJunk();
      case PuzzlePhase.swap:
      case PuzzlePhase.swapBack:
        _runClock(dt);
        if (_phase != PuzzlePhase.swap && _phase != PuzzlePhase.swapBack) break;
        if (_settled) _afterSwap();
      case PuzzlePhase.settle:
        _runClock(dt);
        if (_phase != PuzzlePhase.settle) break;
        _wait -= dt;
        _spawnClock += dt;
        if (_settled && _wait <= 0) _resolveStep();
      case PuzzlePhase.ended:
        if (!_showResult) {
          _endDelay -= dt;
          if (_endDelay <= 0) _showResult = true;
        }
    }
    notifyListeners();
  }

  void _runClock(double dt) {
    timeLeft -= dt;
    _junkClock += dt;
    if (timeLeft <= 0) {
      timeLeft = 0;
      _finish(_cleared ? PuzzleResult.cleared : PuzzleResult.failed);
    }
  }

  bool get _settled => offsets.isEmpty;

  void _animate(double dt) {
    final done = <int>[];
    offsets.updateAll((id, o) {
      final speed = _speed[id] ?? 9;
      final d = math.sqrt(o.$1 * o.$1 + o.$2 * o.$2);
      final step = speed * dt;
      if (d <= step) {
        done.add(id);
        return (0, 0);
      }
      // Falling speeds up a little, like gravity.
      _speed[id] = math.min(speed + 30 * dt, 22);
      final k = (d - step) / d;
      return (o.$1 * k, o.$2 * k);
    });
    for (final id in done) {
      offsets.remove(id);
      _speed.remove(id);
    }
    for (final p in pops) {
      p.t += dt;
    }
    pops.removeWhere((p) => p.t > 0.35);
    for (final b in blasts) {
      b.t += dt;
    }
    blasts.removeWhere((b) => b.t > 0.4);
    for (final l in lifts) {
      l.t += dt;
    }
    lifts.removeWhere((l) => l.t > 1.0);
    for (final f in floats) {
      f.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
    boxShake.updateAll((_, t) => t - dt);
    boxShake.removeWhere((_, t) => t <= 0);
  }

  // ----------------------------------------------------------------- input

  bool get acceptsInput => _phase == PuzzlePhase.idle && !_paused && !_held;

  /// A tap on a cell: select it, or swap with the selected neighbour.
  void tapCell(Cell cell) {
    if (!acceptsInput) return;
    if (punchMode) {
      _punch(cell);
      return;
    }
    final s = selected;
    if (s != null && _service.adjacent(s, cell)) {
      trySwap(s, cell);
      return;
    }
    selected = board.tile(cell.$1, cell.$2) == null || s == cell ? null : cell;
    notifyListeners();
  }

  /// Finger put down on a cell (start of a swipe).
  void pressCell(Cell cell) {
    if (!acceptsInput || punchMode) return;
    if (board.tile(cell.$1, cell.$2) != null) {
      selected = cell;
      notifyListeners();
    }
  }

  /// Finger slid onto another cell.
  /// Returns true if the drag started a swap.
  bool dragTo(Cell cell) {
    final s = selected;
    if (!acceptsInput || punchMode || s == null || s == cell) return false;
    return _service.adjacent(s, cell) && trySwap(s, cell);
  }

  bool trySwap(Cell a, Cell b) {
    if (!acceptsInput || !_service.canSwapCells(board, a, b)) return false;
    selected = null;
    hint = null;
    _idleTime = 0;
    _service.swap(board, a, b);
    _slideSwap(a, b);
    _swapA = a;
    _swapB = b;
    _phase = PuzzlePhase.swap;
    notifyListeners();
    return true;
  }

  void _slideSwap(Cell a, Cell b) {
    final ta = board.tile(a.$1, a.$2);
    final tb = board.tile(b.$1, b.$2);
    if (ta != null) _setOffset(ta.id, (b.$1 - a.$1).toDouble(), (b.$2 - a.$2).toDouble(), 7);
    if (tb != null) _setOffset(tb.id, (a.$1 - b.$1).toDouble(), (a.$2 - b.$2).toDouble(), 7);
  }

  void _setOffset(int id, double dRow, double dCol, double speed) {
    final o = offsets[id] ?? (0.0, 0.0);
    offsets[id] = (o.$1 + dRow, o.$2 + dCol);
    _speed[id] = speed;
  }

  void _afterSwap() {
    final a = _swapA!;
    final b = _swapB!;
    if (_phase == PuzzlePhase.swapBack) {
      _phase = PuzzlePhase.idle;
      return;
    }
    if (_service.findMatches(board).isEmpty) {
      _service.swap(board, a, b);
      _slideSwap(a, b);
      _phase = PuzzlePhase.swapBack;
      return;
    }
    _swapped = {a, b};
    _combo = 0;
    _phase = PuzzlePhase.settle;
  }

  // ------------------------------------------------------- resolving a move

  /// One step of the chain: let things fall, lift furniture at the guide
  /// line, clear new matches, and finally hand control back.
  void _resolveStep() {
    if (_needGravity) {
      _needGravity = false;
      _fall();
      return;
    }
    final ready = _service.collectable(board);
    if (ready.isNotEmpty) {
      for (final p in ready) {
        lifts.add(CollectFx(p.kind, p.row, p.col, p.w, p.h, junk: p.junk));
        floats.add(FloatText(
            p.isJunk
                ? '${p.junk!.label} 치움 +${p.junk!.gold}골드'
                : '${FurnitureInfo.of(p.kind).name} 획득!',
            p.row.toDouble(), p.col + p.w / 2));
        // The bottom-row blocks under it break as if matched.
        _show(_service.collect(board, p));
        offsets.remove(p.id);
        if (p.isJunk) {
          // Trash pays a little bonus gold right away.
          junkCleared++;
          junkGold += p.junk!.gold;
          game.bonusGold(p.junk!.gold);
          Sound.play(Sfx.coin);
        } else if (_cleared) {
          Sound.play(Sfx.load);
          extras.add(p.kind);
          game.extraFurniture(p.kind);
        } else {
          Sound.play(Sfx.load);
          collected.add(p.kind);
        }
        if (!p.isJunk) _spawnClock = 0; // the next piece comes a moment later
      }
      if (!_cleared && collected.length >= StageDef.goal) _clear();
      _needGravity = true;
      _wait = 0.3;
      return;
    }
    final m = _service.findMatches(board, swapped: _swapped);
    _swapped = {};
    if (!m.isEmpty) {
      _show(_service.clear(board, m));
      _combo++;
      if (_combo >= 2) {
        final (r, c) = m.cells.first;
        floats.add(FloatText('$_combo 콤보!', r.toDouble(), c + 0.5));
      }
      _needGravity = true;
      _wait = 0.18;
      return;
    }
    if (!_service.hasMove(board)) {
      _service.shuffle(board, stage.colors);
      floats.add(FloatText('블럭을 섞어요', rows / 2, cols / 2));
      _wait = 0.5;
      return;
    }
    _phase = PuzzlePhase.idle;
    _idleTime = 0;
  }

  /// Pops, flashes and box shakes for a clear.
  void _show(ClearResult res) {
    if (res.removed.isNotEmpty) Sound.play(Sfx.pop);
    for (final r in res.removed) {
      pops.add(PopFx(r.tile.color, r.tile.special, r.row, r.col));
    }
    var bombs = 0;
    var rainbows = 0;
    for (final b in res.blasts) {
      blasts.add(BlastFx(b.special, b.row, b.col));
      if (b.special == Special.colorBomb) {
        rainbows++;
      } else if (b.special != Special.none) {
        bombs++;
      }
    }
    game.missionEvent(MissionKind.bombs, bombs);
    game.missionEvent(MissionKind.rainbow, rainbows);
    game.missionEvent(MissionKind.cages, res.cageHits.where((h) => h.broke).length);
    for (final h in res.cageHits) {
      if (h.broke) {
        pops.add(PopFx(PopFx.box, Special.none, h.row, h.col));
      } else {
        boxShake[h.row * cols + h.col] = 0.3;
      }
    }
  }

  void _fall() {
    final crushed = <Removed>[];
    final before = {for (final p in board.pieces) p.id: p.row};
    final fell = _service.gravity(board, crushed: crushed);
    for (final e in fell.entries) {
      _setOffset(e.key, -e.value.toDouble(), 0, before.containsKey(e.key) ? 5 : 8);
    }
    for (final r in crushed) {
      pops.add(PopFx(r.tile.color, r.tile.special, r.row, r.col, crushed: true));
    }
    for (final s in _service.refill(board, stage.colors)) {
      _setOffset(s.tile.id, s.startRow - s.row, 0, 8);
    }
  }

  // ------------------------------------------------------------ furniture

  void _maybeSpawn(double dt) {
    final next = nextFurniture;
    if (next == null) return;
    // One piece at a time: wait until the last one has been moved off.
    if (board.pieces.any((p) => !p.isJunk)) {
      _spawnClock = 0;
      return;
    }
    _spawnClock += dt;
    if (_spawnClock < nextPieceDelay) return;
    final spawned = _service.spawnPiece(board, next);
    if (spawned == null) return; // no room yet, try again next frame
    final (piece, removed) = spawned;
    dropped++;
    if (_cleared) _extraNext = _rollExtra();
    _spawnClock = 0;
    for (final r in removed) {
      pops.add(PopFx(r.tile.color, r.tile.special, r.row, r.col, crushed: true));
    }
    _setOffset(piece.id, -1.0, 0, 6);
    floats.add(FloatText('${FurnitureInfo.of(next).name} 등장!', 0.6, piece.col + piece.w / 2));
    hint = null;
    selected = null;
    _swapped = {};
    _combo = 0;
    _needGravity = true;
    _phase = PuzzlePhase.settle;
  }

  /// From stage 13 an obstacle (1x1 or 1x2) drops in now and then.
  void _maybeSpawnJunk() {
    if (!stage.hasObstacles) return;
    final onBoard = board.pieces.where((p) => p.isJunk).length;
    if (onBoard >= stage.maxObstacles || _junkClock < stage.obstacleEvery) return;
    final junk = Junk.values[_rng.nextInt(Junk.values.length)];
    final spawned = _service.spawnPiece(board, FurnitureKind.plant, junk: junk);
    if (spawned == null) return; // no room yet
    final (piece, removed) = spawned;
    _junkClock = 0;
    for (final r in removed) {
      pops.add(PopFx(r.tile.color, r.tile.special, r.row, r.col, crushed: true));
    }
    _setOffset(piece.id, -1.0, 0, 6);
    floats.add(FloatText('${junk.label} 등장!', 0.6, piece.col + 0.5));
    hint = null;
    selected = null;
    _swapped = {};
    _combo = 0;
    _needGravity = true;
    _phase = PuzzlePhase.settle;
  }

  // ------------------------------------------------------- after the clear

  /// The third piece is on the truck: pay now, then keep playing for extras.
  void _clear() {
    _cleared = true;
    Sound.play(Sfx.win);
    final ClearReward r =
        game.stageCleared(stage, List.of(collected), timeLeft.ceil());
    reward = r.gold;
    rewardDiamonds = r.diamonds;
    clearFlash = 1.6;
    _extraNext = _rollExtra();
    _spawnClock = 0;
  }

  FurnitureKind _rollExtra() {
    final pool = stage.pool;
    return pool[_rng.nextInt(pool.length)].withRarity(
        Economy.rollRarity(_rng, stage.number, bonus: skills.furniturePoints));
  }

  /// "그만하기" after the clear: ends the job and keeps everything.
  void stopNow() {
    if (!_cleared) return;
    _paused = false;
    _finish(PuzzleResult.cleared);
    _showResult = true;
    notifyListeners();
  }

  // ------------------------------------------------------------- items

  /// The paw button: arms 냥냥펀치, or puts it away again. Returns false
  /// when the player has none (the page then offers to buy some).
  bool togglePunch() {
    if (punchMode) {
      punchMode = false;
      notifyListeners();
      return true;
    }
    if (!acceptsInput || !canUsePunch) return true;
    if (game.punches <= 0) return false;
    punchMode = true;
    selected = null;
    notifyListeners();
    return true;
  }

  void _punch(Cell cell) {
    final (r, c) = cell;
    // Furniture can't be hit, and an empty cell has nothing to break.
    if (board.piece(r, c) != null || board.tile(r, c) == null) return;
    if (!game.usePunch()) {
      punchMode = false;
      notifyListeners();
      return;
    }
    final res = _service.punch(board, r, c)!;
    punchMode = false;
    punchesUsed++;
    hint = null;
    _idleTime = 0;
    floats.add(FloatText('냥냥펀치!', r.toDouble(), c + 0.5));
    _show(res);
    _swapped = {};
    _combo = 0;
    _needGravity = true;
    _wait = 0.15;
    _phase = PuzzlePhase.settle;
    notifyListeners();
  }

  // ------------------------------------------------------------- the end

  void _finish(PuzzleResult result) {
    if (_phase == PuzzlePhase.ended) return;
    _phase = PuzzlePhase.ended;
    _result = result;
    if (result != PuzzleResult.cleared) Sound.play(Sfx.fail);
    selected = null;
    hint = null;
    punchMode = false;
    _endDelay = result == PuzzleResult.cleared ? 1.1 : 0.6;
    notifyListeners();
  }

  /// Goes straight to the result card (tests, and taps during the delay).
  void skipToResult() {
    if (_phase == PuzzlePhase.ended) {
      _showResult = true;
      notifyListeners();
    }
  }

  void pause() {
    if (_phase == PuzzlePhase.ended || _paused) return;
    _paused = true;
    notifyListeners();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    notifyListeners();
  }

  /// Quit from the pause menu: a failed job, unless it was already cleared
  /// (then nothing is lost).
  void giveUp() {
    _paused = false;
    _finish(_cleared ? PuzzleResult.cleared : PuzzleResult.failed);
    _showResult = true;
    notifyListeners();
  }

  // -------------------------------------------------------------- testing

  /// Skips the countdown (tests, where no frame clock runs).
  void startNow() {
    readyLeft = 0;
    _phase = PuzzlePhase.idle;
    notifyListeners();
  }
}
