import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../core/controllers/game_controller.dart';
import '../../core/korean.dart';
import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';
import '../../core/services/game_service.dart';
import '../../game/cat.dart';
import '../../game/furniture.dart';
import '../../game/house_geometry.dart';
import '../../game/room.dart';
import '../../painters/world_painter.dart';
import '../models/home_model.dart';
import '../services/home_service.dart';
import '../../painters/cat_look.dart';
import '../../core/services/sound.dart';

/// Everything that happens in the house: cats walking around, dragging
/// cats and furniture, the 가구 tab, and the pop-up cards.
class HomeController extends ChangeNotifier {
  HomeController(this.game, {HomeService? service, math.Random? random})
      : _service = service ?? HomeService(),
        _rng = random ?? math.Random() {
    scene = WorldScene(room: game.room, cats: cats);
    _seenPayout = game.payoutSerial;
    game.addListener(_onGame);
    _syncCats();
    _announceOffline(game.takeOfflineGold());
  }

  void _announceOffline(int gold) {
    if (gold > 0) _showToast('집을 비운 동안 고양이들이 $gold 골드를 모았어요');
  }

  final GameController game;
  final HomeService _service;
  final math.Random _rng;

  /// The cats drawn in the house, one per owned cat living here.
  final List<Cat> cats = [];
  late final WorldScene scene;

  /// Ticks every frame so only the scene repaints (no widget rebuild).
  final ValueNotifier<int> frame = ValueNotifier(0);

  Room get room => game.room;
  double time = 0;

  HouseGeometry? _geo;
  HouseGeometry? get geometry => _geo;
  double _panelTop = double.infinity;

  // 가구 tab.
  bool _panelOpen = false;
  double panelValue = 0;
  bool get panelOpen => _panelOpen;
  bool get editMode => panelValue > 0.5;

  // Drag state.
  HomeDrag _drag = HomeDrag.none;
  HomeDrag get drag => _drag;
  Cat? _dragCat;
  PlacedFurniture? _dragItem;
  FurnitureSpec? _dragSpec;
  Offset _finger = Offset.zero;
  Offset _grab = Offset.zero;
  DragGhost? _ghost;

  int? selectedId;

  // Pop-ups.
  int? _statCatId;
  FurnitureKind? _detailKind;

  String? _toast;
  double _toastTime = 0;
  String? get toast => _toast;

  int _seenPayout = 0;

  // ------------------------------------------------------------ game sync

  void _onGame() {
    if (!identical(scene.room, game.room)) scene.room = game.room;
    _syncCats();
    if (game.payoutSerial != _seenPayout) {
      _seenPayout = game.payoutSerial;
      _showCoins(game.lastPayout);
    }
    _announceOffline(game.takeOfflineGold());
    final done = game.takeFinishedUpgrade();
    if (done != null) {
      _showToast('${FurnitureInfo.of(done).name} ${game.level(done)}성 강화 완료!');
    }
    notifyListeners();
  }

  /// Keeps one walking cat for each owned cat living in the house.
  void _syncCats() {
    final ids = {for (final c in game.houseCats) c.id};
    cats.removeWhere((c) => !ids.contains(c.id));
    for (final owned in game.houseCats) {
      if (cats.any((c) => c.id == owned.id)) continue;
      final cat = Cat(
        id: owned.id,
        look: CatLook.ofCat(owned),
        start: _freeSpot(),
      );
      cat.isSpotTaken = (item) =>
          cats.any((o) => !identical(o, cat) && (o.claimed == item || o.drawnOn == item));
      if (_geo != null) cat.update(0, _geo!, room);
      cats.add(cat);
    }
    if (_statCatId != null && !ids.contains(_statCatId)) _statCatId = null;
  }

  Offset _freeSpot() {
    for (var i = 0; i < 30; i++) {
      final x = 0.6 + _rng.nextDouble() * (room.cols - 1.2);
      final y = 0.5 + _rng.nextDouble() * (room.rows - 0.9);
      if (!room.cellBlocked(x.floor(), y.floor())) return Offset(x, y);
    }
    return Offset(room.cols / 2, room.rows - 0.6);
  }

  void _showCoins(Map<int, int> coins) {
    final g = _geo;
    if (g == null) return;
    for (final cat in cats) {
      final n = coins[cat.id] ?? 0;
      if (n <= 0 || cat.isHeld) continue;
      cat.particles.add(CatParticle(
        'coin',
        cat.anchor + Offset(0, -g.catSize * 1.05),
        const Offset(0, -16),
        1.6,
        label: '+$n',
      ));
    }
  }

  // ------------------------------------------------------------ frame

  /// Called by the page every frame (not in tests).
  void tick(double dt) {
    time += dt;
    final g = _geo;
    if (g != null) {
      for (final cat in cats) {
        cat.update(dt, g, room);
      }
    }
    scene.time = time;
    if (_toastTime > 0) {
      _toastTime -= dt;
      if (_toastTime <= 0) {
        _toast = null;
        notifyListeners();
      }
    }
    frame.value++;
  }

  /// The page tells where the house is on screen.
  void layout(HouseGeometry g, double panelTop) {
    final first = _geo == null;
    _geo = g;
    _panelTop = panelTop;
    if (first) {
      // Place the cats before the first paint.
      for (final cat in cats) {
        cat.update(0, g, room);
      }
    }
    scene
      ..geometry = g
      ..time = time
      ..editMode = editMode
      ..selectedId = selectedId
      ..ghost = _ghost;
  }

  void _showToast(String text) {
    _toast = text;
    _toastTime = 2.2;
  }

  // ------------------------------------------------------------ 가구 tab

  void toggleFurniture() {
    _panelOpen = !_panelOpen;
    if (!_panelOpen) {
      selectedId = null;
      _detailKind = null;
    }
    _statCatId = null;
    notifyListeners();
  }

  /// Android back: close whatever is open. Returns false if nothing was.
  bool back() {
    if (_settingsOpen) {
      _settingsOpen = false;
    } else if (_missionsOpen) {
      _missionsOpen = false;
    } else if (_shopOpen) {
      _shopOpen = false;
    } else if (_callAsk) {
      _callAsk = false;
    } else if (_adoptId != null) {
      _adoptId = null;
    } else if (_detailKind != null) {
      _detailKind = null;
    } else if (_statCatId != null) {
      _statCatId = null;
    } else if (_panelOpen) {
      toggleFurniture();
      return true;
    } else {
      return false;
    }
    notifyListeners();
    return true;
  }

  bool get hasOverlay =>
      _panelOpen ||
      _detailKind != null ||
      _statCatId != null ||
      _shopOpen ||
      _missionsOpen ||
      _settingsOpen ||
      _callAsk ||
      _adoptId != null;

  // ------------------------------------------------------------ gestures

  Cat? _catAt(Offset p) {
    final g = _geo;
    if (g == null) return null;
    final order = [...cats]..sort((a, b) => b.depth.compareTo(a.depth));
    for (final c in order) {
      if (c.hitTest(p, g)) return c;
    }
    return null;
  }

  PlacedFurniture? _furnitureAt(Offset p) {
    final g = _geo;
    if (g == null) return null;
    for (final item in room.drawOrder.reversed) {
      if (g.visualRect(item).contains(p)) return item;
    }
    return null;
  }

  /// A short tap: on a cat it opens the cat's stat card.
  /// Returns true if a cat was tapped (for a little buzz).
  bool tapAt(Offset p) {
    final cat = _catAt(p);
    if (cat != null) {
      cat.pet();
      Sound.play(Sfx.meow);
      _statCatId = cat.id;
      _detailKind = null;
      notifyListeners();
      return true;
    }
    _statCatId = null;
    final hit = _furnitureAt(p);
    if (editMode) selectedId = hit?.id;
    // Two taps on the same piece open its info and upgrade card.
    final now = DateTime.now().millisecondsSinceEpoch;
    if (hit != null && hit.id == _lastTapId && now - _lastTapAt <= doubleTapMillis) {
      _lastTapId = null;
      openDetail(hit.spec.kind);
      return true;
    }
    _lastTapId = hit?.id;
    _lastTapAt = now;
    notifyListeners();
    return false;
  }

  /// Longest gap between the two taps of a double tap.
  static const doubleTapMillis = 400;
  int? _lastTapId;
  int _lastTapAt = 0;

  /// Returns what was picked up, if anything.
  HomeDrag beginDrag(Offset p) {
    final g = _geo;
    if (g == null || _drag != HomeDrag.none) return HomeDrag.none;
    _finger = p;
    final cat = _catAt(p);
    if (cat != null) {
      _drag = HomeDrag.cat;
      _dragCat = cat;
      cat.pickUp(p);
      selectedId = null;
      _statCatId = null;
      notifyListeners();
      return _drag;
    }
    // Furniture moves only while the 가구 tab is open.
    if (editMode) {
      final hit = _furnitureAt(p);
      if (hit != null) {
        _drag = HomeDrag.move;
        _dragItem = hit;
        selectedId = hit.id;
        _grab = g.footprintRect(hit.spec, hit.cell).center - p;
        _updateGhost();
        notifyListeners();
      }
    }
    return _drag;
  }

  void moveDrag(Offset p) {
    _finger = p;
    switch (_drag) {
      case HomeDrag.cat:
        _dragCat?.dragTo(p);
      case HomeDrag.move:
        _updateGhost();
      default:
        break;
    }
    notifyListeners();
  }

  /// Returns true if something was put down in a new place.
  bool endDrag() {
    final g = _geo;
    var placed = false;
    switch (_drag) {
      case HomeDrag.cat:
        if (g != null) _dragCat?.drop(g, room);
      case HomeDrag.move:
        final item = _dragItem!;
        if (_finger.dy > _panelTop && editMode) {
          game.storeItem(item);
          selectedId = null;
          _showToast('${withParticle(item.spec.name, '을', '를')} 가구 탭에 넣었어요');
        } else if (_ghost?.cell != null && _ghost!.ok) {
          placed = game.moveItem(item, _ghost!.cell!);
        } else {
          _showToast('여기엔 놓을 수 없어요');
        }
      default:
        break;
    }
    _drag = HomeDrag.none;
    _dragCat = null;
    _dragItem = null;
    _dragSpec = null;
    _ghost = null;
    notifyListeners();
    return placed;
  }

  void _updateGhost() {
    final g = _geo;
    if (g == null) return;
    final spec = _drag == HomeDrag.move ? _dragItem!.spec : _dragSpec!;
    final center = _drag == HomeDrag.move
        ? _finger + _grab
        : _finger - Offset(0, g.cellW * 1.1);
    final overFloor = g.floor.inflate(g.cellW * 0.5).contains(center) &&
        _finger.dy < _panelTop;
    Point<int>? cell;
    var ok = false;
    if (overFloor) {
      cell = g.snapCell(spec, center);
      // Keep the preview inside the room.
      cell = Point(cell.x.clamp(0, room.cols - spec.cols),
          cell.y.clamp(0, room.rows - spec.rows));
      ok = room.canPlace(spec, cell, ignoreId: _dragItem?.id);
    }
    _ghost = DragGhost(
      spec: spec,
      center: center,
      cell: cell,
      ok: ok,
      hiddenId: _dragItem?.id,
    );
  }

  // ------------------------------------------- dragging from the 가구 tab

  void panelDragStart(FurnitureKind kind, Offset local) {
    if (_drag != HomeDrag.none) return; // e.g. a cat is already held
    if (room.available(kind) <= 0) return;
    _drag = HomeDrag.add;
    _dragSpec = FurnitureSpec.of(kind);
    selectedId = null;
    _finger = local;
    _updateGhost();
    notifyListeners();
  }

  void panelDragUpdate(Offset local) {
    if (_drag != HomeDrag.add) return;
    _finger = local;
    _updateGhost();
    notifyListeners();
  }

  /// Returns true if the furniture was placed.
  bool panelDragEnd() {
    if (_drag != HomeDrag.add) return false;
    final gh = _ghost;
    var placed = false;
    if (gh?.cell != null && gh!.ok) {
      final p = game.placeAt(gh.spec.kind, gh.cell!);
      if (p != null) {
        selectedId = p.id;
        placed = true;
      }
    } else if (gh?.cell != null) {
      _showToast('여기엔 놓을 수 없어요');
    }
    _drag = HomeDrag.none;
    _dragSpec = null;
    _ghost = null;
    notifyListeners();
    return placed;
  }

  void storeSelected() {
    final item = room.placed.where((p) => p.id == selectedId).firstOrNull;
    if (item == null) return;
    game.storeItem(item);
    selectedId = null;
    _showToast('${withParticle(item.spec.name, '을', '를')} 가구 탭에 넣었어요');
    notifyListeners();
  }

  PlacedFurniture? get selectedItem => editMode && _drag == HomeDrag.none
      ? room.placed.where((p) => p.id == selectedId).firstOrNull
      : null;

  // ------------------------------------------------------ furniture card

  FurnitureKind? get detailKind => _detailKind;

  FurnitureDetail? get detail => _detailKind == null
      ? null
      : _service.detail(game.save, _detailKind!, game.now.millisecondsSinceEpoch);

  void openDetail(FurnitureKind kind) {
    _detailKind = kind;
    _statCatId = null;
    notifyListeners();
  }

  void closeDetail() {
    _detailKind = null;
    notifyListeners();
  }

  void placeFromDetail() {
    final kind = _detailKind;
    if (kind == null) return;
    final p = game.placeAnywhere(kind);
    if (p == null) {
      _showToast(room.standing(kind)
          ? '같은 가구는 모든 집을 합쳐 1개만 놓을 수 있어요'
          : room.available(kind) <= 0
              ? '남은 가구가 없어요'
              : '빈 자리가 없어요');
    } else {
      selectedId = p.id;
      _detailKind = null;
    }
    notifyListeners();
  }

  void upgradeFromDetail() {
    final kind = _detailKind;
    if (kind == null) return;
    if (game.upgrade(kind)) {
      final left = game.upgradeLeft ?? Duration.zero;
      _showToast('${FurnitureInfo.of(kind).name} ${game.level(kind) + 1}성 강화 시작 · ${formatLeft(left)} 뒤 완성');
    } else if (game.upgradeBlock(kind) == UpgradeBlock.busy) {
      _showToast('강화는 한 번에 하나씩만 할 수 있어요');
    }
    notifyListeners();
  }

  /// Finishes the running upgrade now (free under 10 minutes).
  void speedUpFromDetail() {
    final cost = game.speedUpCost;
    if (cost == null) return;
    if (game.diamonds < cost) {
      _showToast('다이아가 ${cost - game.diamonds}개 모자라요');
      _detailKind = null;
      _shopOpen = true;
    } else {
      game.speedUp();
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ shop

  bool _shopOpen = false;
  bool get shopOpen => _shopOpen;

  void openShop() {
    _shopOpen = true;
    notifyListeners();
  }

  void closeShop() {
    _shopOpen = false;
    notifyListeners();
  }

  void buyGold(int pack) {
    final (cost, gold) = Economy.goldPacks[pack];
    if (game.buyGold(pack)) {
      _showToast('골드 $gold 를 받았어요');
    } else {
      _showToast('다이아가 ${cost - game.diamonds}개 모자라요');
    }
    notifyListeners();
  }

  void buyDiamonds(int pack) {
    game.buyDiamonds(pack);
    _showToast('다이아 ${Economy.diamondPacks[pack].$1}개를 받았어요');
    notifyListeners();
  }

  // ------------------------------------------------------------ call now

  bool _callAsk = false;
  bool get callAsk => _callAsk;

  void askCall() {
    if (game.callCost == null) {
      _showToast('오늘은 3번 모두 불렀어요. 자정에 또 와요');
    } else {
      _callAsk = true;
    }
    notifyListeners();
  }

  void cancelCall() {
    _callAsk = false;
    notifyListeners();
  }

  void confirmCall() {
    final cost = game.callCost;
    _callAsk = false;
    if (cost == null) return;
    if (game.diamonds < cost) {
      _showToast('다이아가 ${cost - game.diamonds}개 모자라요');
      _shopOpen = true;
    } else {
      game.callNow();
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ adoption

  int? _adoptId;
  OwnedCat? get adoptCat => _adoptId == null ? null : game.catById(_adoptId!);

  void askAdopt(int catId) {
    if (game.cats.length <= 1) {
      _showToast('마지막 고양이는 입양 보낼 수 없어요');
    } else {
      _statCatId = null;
      _adoptId = catId;
    }
    notifyListeners();
  }

  void cancelAdopt() {
    _adoptId = null;
    notifyListeners();
  }

  void confirmAdopt() {
    final cat = adoptCat;
    _adoptId = null;
    if (cat == null) return;
    final gold = game.adopt(cat.id);
    if (gold != null) _showToast('${withParticle(cat.name, '이', '가')} 새 가족에게 갔어요 · 골드 +$gold');
    notifyListeners();
  }

  // ------------------------------------------------------------ cat card

  OwnedCat? get statCat =>
      _statCatId == null ? null : game.catById(_statCatId!);

  void closeStats() {
    _statCatId = null;
    notifyListeners();
  }

  int get bonusPercent => _service.bonusPercent(game.comfort);

  // ------------------------------------------------------------ house

  void expandHouse() {
    final cost = game.nextHouseCost;
    final houses = game.houseCount;
    if (cost == null) {
      _showToast('집이 가장 넓어요');
    } else if (game.gold < cost) {
      _showToast('골드가 ${cost - game.gold} 모자라요');
    } else if (game.expandHouse()) {
      if (game.houseCount > houses) {
        _showToast('새 집이 열렸어요! 화살표로 ${game.houseCount}번 집에 가 보세요');
      } else {
        _showToast('집이 넓어졌어요! ${room.cols}×${room.rows}칸');
      }
    }
    notifyListeners();
  }

  /// Shows the house before or after this one ([step] -1 or 1).
  void switchHouse(int step) {
    final n = game.houseCount;
    if (n <= 1) return;
    _statCatId = null;
    selectedId = null;
    game.showHouse((game.currentHouse + step + n) % n);
  }

  // ------------------------------------------------------------ missions

  bool _missionsOpen = false;

  // ------------------------------------------------------------ settings

  bool _settingsOpen = false;
  bool get settingsOpen => _settingsOpen;

  void openSettings() {
    _settingsOpen = true;
    _statCatId = null;
    _detailKind = null;
    notifyListeners();
  }

  void closeSettings() {
    _settingsOpen = false;
    notifyListeners();
  }

  bool get missionsOpen => _missionsOpen;

  void openMissions() {
    _missionsOpen = true;
    notifyListeners();
  }

  void closeMissions() {
    _missionsOpen = false;
    notifyListeners();
  }

  void claimMission(int index) {
    final gold = game.claimMission(index);
    if (gold != null) _showToast('미션 보상 $gold 골드를 받았어요');
    notifyListeners();
  }

  void claimMissionBonus() {
    final d = game.claimMissionBonus();
    if (d != null) _showToast('오늘 미션을 모두 마쳐서 다이아 $d개를 받았어요');
    notifyListeners();
  }

  @override
  void dispose() {
    game.removeListener(_onGame);
    frame.dispose();
    super.dispose();
  }
}
