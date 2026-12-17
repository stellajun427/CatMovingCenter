import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../game/furniture.dart';
import '../../game/room.dart';
import '../models/economy.dart';
import '../models/save_data.dart';
import '../models/stage_data.dart';
import '../services/game_service.dart';
import '../services/storage_service.dart';

/// The whole game's state, shared by every page: gold, furniture, cats and
/// stage progress. It saves itself shortly after every change.
class GameController extends ChangeNotifier {
  GameController({
    GameService? service,
    StorageService? storage,
    DateTime Function()? clock,
    this.runTimers = true,
  })  : _service = service ?? GameService(),
        _storage = storage ?? StorageService(),
        _clock = clock ?? DateTime.now;

  final GameService _service;
  final StorageService _storage;
  final DateTime Function() _clock;

  /// Tests turn the payout and save timers off.
  final bool runTimers;

  SaveData _save = SaveData.fresh(dayKey(DateTime.now()));
  late Room _room = _buildRoom(_save);
  bool _ready = false;

  Timer? _payoutTimer;
  Timer? _saveTimer;
  bool _disposed = false;

  /// Cats that arrived and haven't been shown to the player yet.
  final List<OwnedCat> _arrivals = [];

  /// Gold earned while the app was closed, not yet shown.
  int _offlineGold = 0;

  /// Coins each cat brought in at the last payout (cat id -> coins).
  Map<int, int> lastPayout = const {};

  /// Goes up by one on every payout, so the house knows to show coins.
  int payoutSerial = 0;

  SaveData get save => _save;
  Room get room => _room;
  bool get ready => _ready;
  int get gold => _save.gold;
  int get houseLevel => _save.houseLevel;
  List<OwnedCat> get cats => List.unmodifiable(_save.cats);
  List<OwnedCat> get houseCats => _save.houseCats;
  List<OwnedCat> get storedCats => _save.storedCats;
  OwnedCat? get nextArrival => _arrivals.firstOrNull;
  int get offlineGold => _offlineGold;

  double get goldPerMinute => _service.housePerMinute(_save);
  double catPerMinute(OwnedCat cat) => _service.catPerMinute(_save, cat);
  double get comfort => _service.comfort(_save);
  int get luck => _service.luck(_save);
  List<double> get starOdds => Economy.starOdds(luck);

  OwnedCat? catById(int id) => _save.cats.where((c) => c.id == id).firstOrNull;

  // ------------------------------------------------------------ lifecycle

  Future<void> initialize() async {
    final now = _clock();
    final loaded = await _storage.load();
    _save = loaded ?? SaveData.fresh(dayKey(now));
    _room = _buildRoom(_save);
    // Keep the save in step with what actually fits in the room, so comfort
    // and luck count only furniture that is really there.
    _syncPlaced();
    if (loaded != null) {
      _offlineGold = _service.earnOffline(_save, now.millisecondsSinceEpoch);
    }
    _save.lastSeenMillis = now.millisecondsSinceEpoch;
    _checkVisit(now);
    _ready = true;
    if (runTimers) {
      _payoutTimer = Timer.periodic(
          const Duration(seconds: Economy.payoutSeconds), (_) => payout());
    }
    _changed();
  }

  /// The app came back to the front: count gold earned meanwhile and check
  /// whether today's cat has come.
  void resumed() {
    if (!_ready) return;
    final now = _clock();
    _offlineGold += _service.earnOffline(_save, now.millisecondsSinceEpoch);
    _checkVisit(now);
    _changed();
  }

  /// The app went to the background: save right away.
  Future<void> paused() async {
    if (!_ready) return;
    _save.lastSeenMillis = _clock().millisecondsSinceEpoch;
    await flush();
  }

  void _checkVisit(DateTime now) {
    _service.refreshOffers(_save, dayKey(now));
    final cat = _service.dailyVisit(_save, now);
    if (cat != null) _arrivals.add(cat);
  }

  /// Cats in the house earn gold (called every few seconds).
  void payout([double? seconds]) {
    if (!_ready) return;
    final now = _clock();
    final gap = (now.millisecondsSinceEpoch - _save.lastSeenMillis) / 1000.0;
    if (seconds == null && gap > 30) {
      // The app was asleep in the background and this timer fired late:
      // pay the time away as offline gold instead of one small payout.
      _offlineGold += _service.earnOffline(_save, now.millisecondsSinceEpoch);
      _checkVisit(now);
      _changed();
      return;
    }
    // A new day while the app stays open: new cat, new furniture lists.
    if (_save.lastVisitDay != dayKey(now)) _checkVisit(now);
    lastPayout = _service.earn(_save, seconds ?? Economy.payoutSeconds.toDouble());
    _save.lastSeenMillis = _clock().millisecondsSinceEpoch;
    if (lastPayout.isNotEmpty) payoutSerial++;
    _changed();
  }

  void arrivalShown() {
    if (_arrivals.isNotEmpty) _arrivals.removeAt(0);
    notifyListeners();
  }

  void offlineGoldShown() {
    _offlineGold = 0;
    notifyListeners();
  }

  /// Hands over the offline gold still to be announced, without notifying
  /// (safe to call while widgets are being built).
  int takeOfflineGold() {
    final g = _offlineGold;
    _offlineGold = 0;
    return g;
  }

  // ------------------------------------------------------------ furniture

  static Room _buildRoom(SaveData s) {
    final (cols, rows) = Economy.houseSizes[s.houseLevel - 1];
    final room = Room(cols: cols, rows: rows, owned: s.counts);
    for (final p in s.placed) {
      room.place(p.kind, Point(p.x, p.y));
    }
    return room;
  }

  void _syncPlaced() {
    _save.placed = [
      for (final p in _room.placed) PlacedRecord(p.spec.kind, p.cell.x, p.cell.y),
    ];
  }

  int owned(FurnitureKind kind) => _save.counts[kind] ?? 0;
  int level(FurnitureKind kind) => _save.levels[kind] ?? 1;

  PlacedFurniture? placeAt(FurnitureKind kind, Point<int> cell) {
    final p = _room.place(kind, cell);
    if (p != null) _furnitureChanged();
    return p;
  }

  PlacedFurniture? placeAnywhere(FurnitureKind kind) {
    final p = _room.placeAnywhere(kind);
    if (p != null) _furnitureChanged();
    return p;
  }

  bool moveItem(PlacedFurniture item, Point<int> cell) {
    final ok = _room.move(item, cell);
    if (ok) _furnitureChanged();
    return ok;
  }

  void storeItem(PlacedFurniture item) {
    _room.remove(item);
    _furnitureChanged();
  }

  void _furnitureChanged() {
    _syncPlaced();
    _changed();
  }

  UpgradeBlock upgradeBlock(FurnitureKind kind) =>
      _service.upgradeBlock(_save, kind);

  bool upgrade(FurnitureKind kind) {
    final ok = _service.upgrade(_save, kind);
    if (ok) _changed();
    return ok;
  }

  // ------------------------------------------------------------ house

  int? get nextHouseCost => _service.nextHouseCost(_save);

  bool expandHouse() {
    if (!_service.expandHouse(_save)) return false;
    final (cols, rows) = Economy.houseSizes[_save.houseLevel - 1];
    _room.resize(cols, rows);
    _changed();
    return true;
  }

  // ------------------------------------------------------------ cats

  bool putInHouse(int id) => _done(_service.putInHouse(_save, id));
  bool putInStorage(int id) => _done(_service.putInStorage(_save, id));
  bool swapCats(int storedId, int houseId) =>
      _done(_service.swap(_save, storedId, houseId));

  bool _done(bool ok) {
    if (ok) _changed();
    return ok;
  }

  // ------------------------------------------------------------ stages

  int get clearedStage => _save.clearedStage;
  bool isUnlocked(StageDef stage) => _service.isUnlocked(_save, stage);

  /// [stage] with today's furniture list.
  StageDef offerFor(StageDef stage) => _service.offerFor(_save, stage);

  /// Pays gold for a new furniture list for [stage]; false if short of gold.
  bool buyOfferRefresh(StageDef stage) {
    final ok = _service.buyRefresh(_save, stage);
    if (ok) _changed();
    return ok;
  }

  /// Records a cleared stage and returns the gold reward.
  int stageCleared(
      StageDef stage, List<FurnitureKind> collected, int secondsLeft) {
    final reward = _service.stageCleared(_save, stage, collected, secondsLeft);
    _changed();
    return reward;
  }

  // ------------------------------------------------------------ saving

  void _changed() {
    if (_disposed) return;
    notifyListeners();
    if (!_ready) return;
    _saveTimer?.cancel();
    if (runTimers) {
      _saveTimer = Timer(const Duration(milliseconds: 600), flush);
    } else {
      unawaited(flush());
    }
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    try {
      await _storage.save(_save);
    } catch (e) {
      debugPrint('save failed: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _payoutTimer?.cancel();
    _saveTimer?.cancel();
    super.dispose();
  }
}
