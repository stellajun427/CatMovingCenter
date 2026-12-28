import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../game/furniture.dart';
import '../../game/room.dart';
import '../models/cat_skill.dart';
import '../models/economy.dart';
import '../models/missions.dart';
import '../models/save_data.dart';
import '../models/stage_data.dart';
import '../services/game_service.dart';
import '../services/storage_service.dart';
import '../services/sound.dart';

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
  late List<Room> _rooms = _buildRooms(_save);
  bool _ready = false;

  Timer? _payoutTimer;
  Timer? _saveTimer;
  bool _disposed = false;

  /// Cats that arrived and haven't been shown to the player yet.
  final List<OwnedCat> _arrivals = [];

  /// Gold earned while the app was closed, not yet shown.
  int _offlineGold = 0;
  double _offlineSeconds = 0; // time away that paid out, at most 8 hours
  bool _offlineCapped = false; // away longer than the 8-hour limit

  /// Coins each cat brought in at the last payout (cat id -> coins).
  Map<int, int> lastPayout = const {};

  /// Goes up by one on every payout, so the house knows to show coins.
  int payoutSerial = 0;

  SaveData get save => _save;

  /// The house on the home screen.
  Room get room => _rooms[_save.currentHouse];
  Room roomOf(int house) => _rooms[house];
  int get currentHouse => _save.currentHouse;
  int get houseCount => _save.houses.length;
  bool get ready => _ready;
  int get gold => _save.gold;
  int get houseLevel => _save.houseLevel;
  int houseLevelOf(int house) => _save.houses[house].level;
  List<OwnedCat> get cats => List.unmodifiable(_save.cats);

  /// Cats living in the house on screen.
  List<OwnedCat> get houseCats => _save.houseCats;

  /// Cats living in [house].
  List<OwnedCat> catsIn(int house) => _save.catsIn(house);

  /// Cats living in any house (their skills count).
  List<OwnedCat> get allHouseCats => _save.allHouseCats;
  List<OwnedCat> get storedCats => _save.storedCats;
  OwnedCat? get nextArrival => _arrivals.firstOrNull;
  int get offlineGold => _offlineGold;

  /// Gold the cats made while the game was closed, still to be shown, or
  /// null when there is nothing to show.
  OfflineReport? get offlineReport => _offlineGold > 0
      ? OfflineReport(_offlineGold, _offlineSeconds, _offlineCapped)
      : null;
  int get diamonds => _save.diamonds;
  int get punches => _save.punches;

  /// Today's attendance reward, until the player has seen it.
  Attendance? attendance;

  /// Furniture whose upgrade just finished, not yet shown.
  final List<FurnitureKind> finishedUpgrades = [];

  DateTime get now => _clock();
  int get _nowMs => _clock().millisecondsSinceEpoch;

  double get goldPerMinute => _service.housePerMinute(_save);
  double catPerMinute(OwnedCat cat) => _service.catPerMinute(_save, cat);
  double get comfort => _service.comfort(_save);
  double comfortOf(int house) => _service.comfortOf(_save, house);
  int get luck => _service.luck(_save);
  SkillBonus get skillBonus => _service.skillBonus(_save);
  List<double> get starOdds => Economy.starOdds(luck, bonus: skillBonus.catPoints);

  /// Furniture grade odds on [stageNumber] with the cats' skills.
  List<double> rarityOdds(int stageNumber) =>
      Economy.rarityOdds(stageNumber, bonus: skillBonus.furniturePoints);

  OwnedCat? catById(int id) => _save.cats.where((c) => c.id == id).firstOrNull;

  // ------------------------------------------------------------ lifecycle

  Future<void> initialize() async {
    final now = _clock();
    final loaded = await _storage.load();
    _save = loaded ?? SaveData.fresh(dayKey(now));
    _applySettings();
    _service.ensureSkills(_save);
    _service.openNextHouse(_save);
    _rooms = _buildRooms(_save);
    // Keep the save in step with what actually fits in the room, so comfort
    // and luck count only furniture that is really there.
    _syncPlaced();
    if (loaded != null) {
      _collectOffline(now);
    }
    _save.lastSeenMillis = now.millisecondsSinceEpoch;
    _checkVisit(now);
    _checkUpgrade();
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
    _collectOffline(now);
    _checkVisit(now);
    _checkUpgrade();
    _changed(saveNow: true);
  }

  /// The app went to the background: save right away.
  Future<void> paused() async {
    if (!_ready) return;
    _save.lastSeenMillis = _clock().millisecondsSinceEpoch;
    await flush();
  }

  void _checkVisit(DateTime now) {
    _service.refreshOffers(_save, dayKey(now));
    _service.refreshMissions(_save, dayKey(now));
    final cat = _service.dailyVisit(_save, now);
    if (cat != null) _arrivals.add(cat);
    final a = _service.attend(_save, dayKey(now));
    if (a != null) attendance = a;
  }

  void _checkUpgrade() {
    final k = _service.finishUpgrade(_save, _nowMs);
    if (k != null) finishedUpgrades.add(k);
  }

  void attendanceShown() {
    attendance = null;
    notifyListeners();
  }

  FurnitureKind? takeFinishedUpgrade() =>
      finishedUpgrades.isEmpty ? null : finishedUpgrades.removeAt(0);

  /// Time until the next daily cat (local midnight).
  Duration get nextCatIn {
    final t = _clock();
    final midnight = DateTime(t.year, t.month, t.day + 1);
    return midnight.difference(t);
  }

  /// Cats in the house earn gold (called every few seconds).
  void payout([double? seconds]) {
    if (!_ready) return;
    final now = _clock();
    final gap = (now.millisecondsSinceEpoch - _save.lastSeenMillis) / 1000.0;
    if (seconds == null && gap > 30) {
      // The app was asleep in the background and this timer fired late:
      // pay the time away as offline gold instead of one small payout.
      _collectOffline(now);
      _checkVisit(now);
      _checkUpgrade();
      _changed(saveNow: true);
      return;
    }
    // A new day while the app stays open: new cat, new furniture lists.
    if (_save.lastVisitDay != dayKey(now)) _checkVisit(now);
    final before = finishedUpgrades.length;
    _checkUpgrade();
    final upgraded = finishedUpgrades.length > before;
    lastPayout = _service.earn(_save, seconds ?? Economy.payoutSeconds.toDouble());
    _save.lastSeenMillis = _clock().millisecondsSinceEpoch;
    if (lastPayout.isNotEmpty) payoutSerial++;
    _changed(saveNow: upgraded);
  }

  void arrivalShown() {
    if (_arrivals.isNotEmpty) _arrivals.removeAt(0);
    notifyListeners();
  }

  void offlineGoldShown() {
    _offlineGold = 0;
    _offlineSeconds = 0;
    _offlineCapped = false;
    notifyListeners();
  }

  /// Pays the time away (at most [Economy.offlineCapHours]) and keeps how
  /// long it was, for the card shown when the game opens.
  void _collectOffline(DateTime now) {
    final nowMs = now.millisecondsSinceEpoch;
    final last = _save.lastSeenMillis;
    final gold = _service.earnOffline(_save, nowMs);
    if (gold <= 0) return;
    final away = (nowMs - last) / 1000.0;
    final cap = Economy.offlineCapHours * 3600.0;
    _offlineGold += gold;
    final total = _offlineSeconds + math.min(away, cap);
    if (away > cap || total > cap) _offlineCapped = true;
    _offlineSeconds = math.min(cap, total);
  }

  // ------------------------------------------------------------ furniture

  static List<Room> _buildRooms(SaveData s) {
    final rooms = <Room>[];
    int elsewhere(int self, FurnitureKind k) {
      var n = 0;
      for (var i = 0; i < rooms.length; i++) {
        if (i != self) n += rooms[i].placedCount(k);
      }
      return n;
    }

    for (var i = 0; i < s.houses.length; i++) {
      rooms.add(_newRoom(s, i, elsewhere));
    }
    return rooms;
  }

  static Room _newRoom(SaveData s, int i, int Function(int, FurnitureKind) elsewhere) {
    final h = s.houses[i];
    final (cols, rows) = Economy.houseSizes[h.level - 1];
    final room = Room(
        cols: cols, rows: rows, owned: s.counts, elsewhere: (k) => elsewhere(i, k));
    for (final p in h.placed) {
      room.place(p.kind, Point(p.x, p.y));
    }
    return room;
  }

  void _syncPlaced() {
    for (var i = 0; i < _rooms.length && i < _save.houses.length; i++) {
      _save.houses[i].placed = [
        for (final p in _rooms[i].placed)
          PlacedRecord(p.spec.kind, p.cell.x, p.cell.y),
      ];
    }
  }

  int owned(FurnitureKind kind) => _save.counts[kind] ?? 0;
  int level(FurnitureKind kind) => _save.levels[kind] ?? 1;

  PlacedFurniture? placeAt(FurnitureKind kind, Point<int> cell) {
    final p = room.place(kind, cell);
    if (p != null) _furnitureChanged();
    return p;
  }

  PlacedFurniture? placeAnywhere(FurnitureKind kind) {
    final p = room.placeAnywhere(kind);
    if (p != null) _furnitureChanged();
    return p;
  }

  bool moveItem(PlacedFurniture item, Point<int> cell) {
    final ok = room.move(item, cell);
    if (ok) _furnitureChanged();
    return ok;
  }

  void storeItem(PlacedFurniture item) {
    room.remove(item);
    _furnitureChanged();
  }

  void _furnitureChanged() {
    _syncPlaced();
    _changed();
  }

  UpgradeBlock upgradeBlock(FurnitureKind kind) =>
      _service.upgradeBlock(_save, kind);

  /// Pays the gold and starts a timed upgrade of [kind].
  bool upgrade(FurnitureKind kind) {
    final ok = _service.startUpgrade(_save, kind, _nowMs);
    if (ok) _changed(saveNow: true);
    return ok;
  }

  FurnitureKind? get upgrading => _save.upgradeKind;
  Duration? get upgradeLeft => _service.upgradeLeft(_save, _nowMs);
  int? get speedUpCost => _service.speedUpCost(_save, _nowMs);

  /// Finishes the running upgrade now (free under 10 minutes, else diamonds).
  bool speedUp() {
    final k = _service.speedUp(_save, _nowMs);
    if (k == null) return false;
    _changed(saveNow: true);
    return true;
  }

  /// Furniture stars: each owned kind's star level, counted once.
  int get starSum => _service.starSum(_save);
  int missingStars(StageDef stage) => _service.missingStars(_save, stage);

  // ------------------------------------------------------------ house

  int? get nextHouseCost => _service.nextHouseCost(_save);

  bool expandHouse() {
    final before = _save.houses.length;
    if (!_service.expandHouse(_save)) return false;
    final (cols, rows) = Economy.houseSizes[_save.houseLevel - 1];
    room.resize(cols, rows);
    if (_save.houses.length > before) _rooms = _buildRooms(_save);
    _changed(saveNow: true);
    return true;
  }

  /// Shows house [house] on the home screen.
  bool showHouse(int house) => _done(_service.showHouse(_save, house));

  // ------------------------------------------------------------ cats

  bool putInHouse(int id, {int? house}) =>
      _done(_service.putInHouse(_save, id, house: house));
  bool putInStorage(int id) => _done(_service.putInStorage(_save, id));
  bool swapCats(int storedId, int houseId) =>
      _done(_service.swap(_save, storedId, houseId));

  bool _done(bool ok, {bool saveNow = false}) {
    if (ok) _changed(saveNow: saveNow);
    return ok;
  }

  int? get callCost => _service.callCost(_save, dayKey(_clock()));
  int get callsLeft => _service.callsLeft(_save, dayKey(_clock()));

  /// Pays diamonds and calls a cat right now. The new cat is shown like a
  /// daily visitor.
  OwnedCat? callNow() {
    final cat = _service.callNow(_save, _clock());
    if (cat == null) return null;
    _arrivals.add(cat);
    _changed(saveNow: true);
    return cat;
  }

  /// Sends a cat to a new family; returns the gold, or null.
  int? adopt(int catId) {
    final gold = _service.adopt(_save, catId);
    if (gold != null) _changed(saveNow: true);
    return gold;
  }

  // ------------------------------------------------------------ shop

  bool buyGold(int pack) => _done(_service.buyGold(_save, pack), saveNow: true);

  void buyDiamonds(int pack) {
    _service.buyDiamonds(_save, pack);
    _changed(saveNow: true);
  }

  bool buyPunches({bool bundle = false}) =>
      _done(_service.buyPunches(_save, bundle: bundle), saveNow: true);

  /// 냥냥펀치 bought for gold today (at most [Economy.punchGoldPerDay]).
  int get punchGoldBought => _service.punchGoldBought(_save, dayKey(_clock()));

  bool buyPunchWithGold() =>
      _done(_service.buyPunchWithGold(_save, dayKey(_clock())), saveNow: true);

  bool usePunch() => _done(_service.usePunch(_save), saveNow: true);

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

  /// Records a cleared stage and returns what it paid.
  ClearReward stageCleared(
      StageDef stage, List<FurnitureKind> collected, int secondsLeft) {
    final reward = _service.stageCleared(_save, stage, collected, secondsLeft);
    _changed(saveNow: true);
    return reward;
  }

  /// Bonus gold paid during a stage (trash cleared off the board).
  void bonusGold(int gold) {
    _service.bonusGold(_save, gold);
    _changed();
  }

  /// A piece moved after the stage was cleared: kept right away.
  void extraFurniture(FurnitureKind kind) {
    _service.extraFurniture(_save, kind);
    _changed(saveNow: true);
  }

  // ------------------------------------------------------------ settings

  bool get soundOn => _save.soundOn;
  double get soundVolume => _save.soundVolume;
  bool get vibrationOn => _save.vibrationOn;

  void _applySettings() {
    Sound.on = _save.soundOn;
    Sound.volume = _save.soundVolume;
    Sound.vibrate = _save.vibrationOn;
  }

  void setSoundOn(bool on) {
    _save.soundOn = on;
    _applySettings();
    _changed(saveNow: true);
  }

  /// Called while the slider moves; saved once it is let go.
  void setSoundVolume(double v, {bool save = false}) {
    _save.soundVolume = v.clamp(0.0, 1.0);
    _applySettings();
    _changed(saveNow: save);
  }

  void setVibrationOn(bool on) {
    _save.vibrationOn = on;
    _applySettings();
    _changed(saveNow: true);
  }

  // ------------------------------------------------------------ missions

  List<Mission> get missions => _save.missions;
  bool get missionBonusClaimed => _save.missionBonusClaimed;
  bool get missionBonusReady => _service.missionBonusReady(_save);

  /// Something on the mission card can be taken now (red dot).
  bool get missionClaimable => _service.missionClaimable(_save);

  /// Counts something done in a stage toward today's missions.
  void missionEvent(MissionKind kind, int n) {
    if (n <= 0) return;
    _service.addMission(_save, kind, n);
  }

  int? claimMission(int index) {
    final gold = _service.claimMission(_save, index);
    if (gold != null) _changed(saveNow: true);
    return gold;
  }

  int? claimMissionBonus() {
    final d = _service.claimMissionBonus(_save);
    if (d != null) _changed(saveNow: true);
    return d;
  }

  // ------------------------------------------------------------ saving

  /// [saveNow] writes the save straight away (stage clear, upgrades,
  /// purchases) instead of shortly after.
  void _changed({bool saveNow = false}) {
    if (_disposed) return;
    notifyListeners();
    if (!_ready) return;
    _saveTimer?.cancel();
    if (runTimers && !saveNow) {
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

/// What the cats made while the game was closed.
class OfflineReport {
  const OfflineReport(this.gold, this.seconds, this.capped);
  final int gold;
  final double seconds;

  /// Away longer than the limit: only the limit's worth was paid.
  final bool capped;
}
