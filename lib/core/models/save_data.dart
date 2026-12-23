import 'cat_coat.dart';
import 'cat_skill.dart';
import 'catalog.dart';
import 'economy.dart';
import 'missions.dart';

/// A cat the player owns.
class OwnedCat {
  OwnedCat({
    required this.id,
    required this.name,
    required this.breed,
    required this.stars,
    required this.goldGain,
    required this.inHouse,
    required this.arrivedOn,
    this.skill,
    this.coat,
    this.house = 0,
  });

  final int id;
  final String name;
  final CatBreed breed;
  final int stars;

  /// Gold per minute before the furniture bonus.
  final int goldGain;

  /// In the house (true) or in storage (false).
  bool inHouse;

  /// Day it arrived, `yyyy-mm-dd`.
  final String arrivedOn;

  /// Its skill, rolled when it arrived (cats from before skills get one
  /// the first time the game loads).
  CatSkill? skill;

  /// Its coat. Cats from before coats have none and keep their breed look.
  final CatCoat? coat;

  /// Which house it lives in (0 = the first), when [inHouse].
  int house;

  /// Name of its look, e.g. "민트 젖소" or "치즈 태비".
  String get coatLabel => coat?.label ?? breed.label;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'breed': breed.name,
        'stars': stars,
        'goldGain': goldGain,
        'inHouse': inHouse,
        'arrivedOn': arrivedOn,
        'skill': skill?.name,
        'coat': coat?.key,
        'house': house,
      };

  static OwnedCat fromJson(Map<String, Object?> j) => OwnedCat(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String,
        breed: CatBreed.values.firstWhere((b) => b.name == j['breed'],
            orElse: () => CatBreed.cheese),
        stars: (j['stars'] as num).toInt().clamp(1, Economy.maxStars),
        goldGain: (j['goldGain'] as num).toInt(),
        inHouse: j['inHouse'] as bool? ?? false,
        arrivedOn: j['arrivedOn'] as String? ?? '',
        skill: CatSkill.values.where((k) => k.name == j['skill']).firstOrNull,
        coat: CatCoat.fromKey(j['coat'] as String?),
        house: (j['house'] as num?)?.toInt() ?? 0,
      );
}

/// A piece of furniture standing in the house, by floor cell.
class PlacedRecord {
  const PlacedRecord(this.kind, this.x, this.y);
  final FurnitureKind kind;
  final int x;
  final int y;

  Map<String, Object?> toJson() => {'kind': kind.name, 'x': x, 'y': y};

  static PlacedRecord? fromJson(Map<String, Object?> j) {
    final kind =
        FurnitureKind.values.where((k) => k.name == j['kind']).firstOrNull;
    if (kind == null) return null;
    return PlacedRecord(
        kind, (j['x'] as num).toInt(), (j['y'] as num).toInt());
  }
}

/// One house: its size step and its furniture layout.
class HouseSave {
  HouseSave({this.level = 1, List<PlacedRecord>? placed}) : placed = placed ?? [];
  int level;
  List<PlacedRecord> placed;

  Map<String, Object?> toJson() =>
      {'level': level, 'placed': [for (final p in placed) p.toJson()]};

  static HouseSave fromJson(Map<String, Object?> j) => HouseSave(
        level: ((j['level'] as num?)?.toInt() ?? 1).clamp(1, Economy.maxHouseLevel),
        placed: [
          for (final p in (j['placed'] as List?) ?? const [])
            ?PlacedRecord.fromJson((p as Map).cast<String, Object?>()),
        ],
      );
}

/// Everything that is saved between app launches.
class SaveData {
  SaveData();

  static const version = 1;

  int gold = 0;

  /// Part of a gold coin earned but not yet paid out.
  double goldFraction = 0;

  /// How many of each furniture the player owns.
  final Map<FurnitureKind, int> counts = {
    for (final k in FurnitureKind.values) k: 0,
  };

  /// Upgrade level of each furniture kind (1..5).
  final Map<FurnitureKind, int> levels = {
    for (final k in FurnitureKind.values) k: 1,
  };

  /// The houses opened so far (a new one opens after the last one's third
  /// upgrade), and the one shown on the home screen.
  final List<HouseSave> houses = [HouseSave()];
  int currentHouse = 0;

  HouseSave get house => houses[currentHouse];

  /// Furniture layout of the house on screen.
  List<PlacedRecord> get placed => house.placed;
  set placed(List<PlacedRecord> v) => house.placed = v;

  /// Size step of the house on screen.
  int get houseLevel => house.level;
  set houseLevel(int v) => house.level = v;

  final List<OwnedCat> cats = [];
  int nextCatId = 1;

  /// Last day a cat visited (`yyyy-mm-dd`), or null before the first visit.
  String? lastVisitDay;

  /// When the game was last running (ms since epoch), for offline gold.
  int lastSeenMillis = 0;

  /// Highest stage number cleared (0 = none).
  int clearedStage = 0;

  /// Day the stage furniture lists were last drawn (`yyyy-mm-dd`).
  String? offersDay;

  /// Today's furniture list for each stage number.
  final Map<int, List<FurnitureKind>> offers = {};

  int diamonds = 0;

  /// Days attended so far (the 7-day reward cycle repeats).
  int attendanceDays = 0;

  /// Last day an attendance reward was given (`yyyy-mm-dd`).
  String? lastAttendanceDay;

  /// Furniture being upgraded right now, and when it is done (ms since epoch).
  FurnitureKind? upgradeKind;
  int upgradeDoneMillis = 0;

  /// 냥냥펀치 items owned.
  int punches = Economy.startPunches;

  /// Day the call-now count belongs to, and how many calls were used.
  String? callDay;
  int callsToday = 0;

  /// Day the gold 냥냥펀치 count belongs to, and how many were bought.
  String? punchGoldDay;
  int punchGoldToday = 0;

  /// Day today's missions belong to, the missions, and whether the
  /// all-done diamonds were given.
  String? missionDay;
  List<Mission> missions = [];
  bool missionBonusClaimed = false;

  /// Settings: 효과음 on/off and how loud (0-1), 진동 on/off.
  bool soundOn = true;
  double soundVolume = 0.8;
  bool vibrationOn = true;

  /// A new game: a rug and a cushion set out, and one cheese tabby at home.
  factory SaveData.fresh(String today) {
    final s = SaveData();
    s.counts[FurnitureKind.rug] = 1;
    s.counts[FurnitureKind.cushion] = 1;
    s.placed = const [
      PlacedRecord(FurnitureKind.rug, 1, 2),
      PlacedRecord(FurnitureKind.cushion, 5, 3),
    ];
    s.cats.add(OwnedCat(
      id: s.nextCatId++,
      name: '치즈',
      breed: CatBreed.cheese,
      stars: 1,
      goldGain: 5,
      inHouse: true,
      arrivedOn: today,
      skill: CatSkill.time,
    ));
    return s;
  }

  /// Cats living in the house on screen.
  List<OwnedCat> get houseCats => catsIn(currentHouse);

  /// Cats living in [house].
  List<OwnedCat> catsIn(int house) =>
      cats.where((c) => c.inHouse && c.house == house).toList();

  /// Cats living in any house.
  List<OwnedCat> get allHouseCats => cats.where((c) => c.inHouse).toList();
  List<OwnedCat> get storedCats => cats.where((c) => !c.inHouse).toList();

  Map<String, Object?> toJson() => {
        'version': version,
        'gold': gold,
        'goldFraction': goldFraction,
        'counts': {for (final e in counts.entries) e.key.name: e.value},
        'levels': {for (final e in levels.entries) e.key.name: e.value},
        'houses': [for (final h in houses) h.toJson()],
        'currentHouse': currentHouse,
        'cats': [for (final c in cats) c.toJson()],
        'nextCatId': nextCatId,
        'lastVisitDay': lastVisitDay,
        'lastSeenMillis': lastSeenMillis,
        'clearedStage': clearedStage,
        'offersDay': offersDay,
        'diamonds': diamonds,
        'attendanceDays': attendanceDays,
        'lastAttendanceDay': lastAttendanceDay,
        'upgradeKind': upgradeKind?.name,
        'upgradeDoneMillis': upgradeDoneMillis,
        'punches': punches,
        'callDay': callDay,
        'callsToday': callsToday,
        'punchGoldDay': punchGoldDay,
        'punchGoldToday': punchGoldToday,
        'missionDay': missionDay,
        'missions': [for (final m in missions) m.toJson()],
        'missionBonusClaimed': missionBonusClaimed,
        'soundOn': soundOn,
        'soundVolume': soundVolume,
        'vibrationOn': vibrationOn,
        'offers': {
          for (final e in offers.entries)
            '${e.key}': [for (final k in e.value) k.name],
        },
      };

  static SaveData fromJson(Map<String, Object?> j) {
    final s = SaveData();
    s.gold = (j['gold'] as num?)?.toInt() ?? 0;
    s.goldFraction = (j['goldFraction'] as num?)?.toDouble() ?? 0;
    final counts = (j['counts'] as Map?)?.cast<String, Object?>() ?? {};
    final levels = (j['levels'] as Map?)?.cast<String, Object?>() ?? {};
    for (final k in FurnitureKind.values) {
      s.counts[k] = (counts[k.name] as num?)?.toInt() ?? 0;
      s.levels[k] = ((levels[k.name] as num?)?.toInt() ?? 1)
          .clamp(1, Economy.maxFurnitureLevel);
    }
    final houses = j['houses'] as List?;
    if (houses != null && houses.isNotEmpty) {
      s.houses
        ..clear()
        ..addAll([
          for (final h in houses.take(Economy.maxHouses))
            HouseSave.fromJson((h as Map).cast<String, Object?>()),
        ]);
    } else {
      // Saves from before the second house: one house.
      s.houses.first
        ..level = ((j['houseLevel'] as num?)?.toInt() ?? 1)
            .clamp(1, Economy.maxHouseLevel)
        ..placed = [
          for (final p in (j['placed'] as List?) ?? const [])
            ?PlacedRecord.fromJson((p as Map).cast<String, Object?>()),
        ];
    }
    s.currentHouse =
        ((j['currentHouse'] as num?)?.toInt() ?? 0).clamp(0, s.houses.length - 1);
    // Each kind of furniture stands once across all houses; extra copies
    // from older saves go back to the inventory.
    final seen = <FurnitureKind>{};
    for (final h in s.houses) {
      h.placed = [for (final p in h.placed) if (seen.add(p.kind)) p];
    }
    for (final c in (j['cats'] as List?) ?? const []) {
      s.cats.add(OwnedCat.fromJson((c as Map).cast<String, Object?>()));
    }
    s.nextCatId = (j['nextCatId'] as num?)?.toInt() ??
        (s.cats.fold<int>(0, (m, c) => c.id > m ? c.id : m) + 1);
    s.lastVisitDay = j['lastVisitDay'] as String?;
    s.lastSeenMillis = (j['lastSeenMillis'] as num?)?.toInt() ?? 0;
    s.clearedStage = (j['clearedStage'] as num?)?.toInt() ?? 0;
    s.offersDay = j['offersDay'] as String?;
    final offers = (j['offers'] as Map?)?.cast<String, Object?>() ?? {};
    for (final e in offers.entries) {
      final n = int.tryParse(e.key);
      final list = [
        for (final name in (e.value as List?) ?? const [])
          ?FurnitureKind.values.where((k) => k.name == name).firstOrNull,
      ];
      if (n != null && list.isNotEmpty) s.offers[n] = list;
    }
    s.diamonds = (j['diamonds'] as num?)?.toInt() ?? 0;
    s.attendanceDays = (j['attendanceDays'] as num?)?.toInt() ?? 0;
    s.lastAttendanceDay = j['lastAttendanceDay'] as String?;
    s.upgradeKind = FurnitureKind.values
        .where((k) => k.name == j['upgradeKind'])
        .firstOrNull;
    s.upgradeDoneMillis = (j['upgradeDoneMillis'] as num?)?.toInt() ?? 0;
    s.punches = (j['punches'] as num?)?.toInt() ?? Economy.startPunches;
    s.callDay = j['callDay'] as String?;
    s.callsToday = (j['callsToday'] as num?)?.toInt() ?? 0;
    s.punchGoldDay = j['punchGoldDay'] as String?;
    s.punchGoldToday = (j['punchGoldToday'] as num?)?.toInt() ?? 0;
    s.missionDay = j['missionDay'] as String?;
    s.missions = [
      for (final m in (j['missions'] as List?) ?? const [])
        ?Mission.fromJson((m as Map).cast<String, Object?>()),
    ];
    s.missionBonusClaimed = j['missionBonusClaimed'] as bool? ?? false;
    s.soundOn = j['soundOn'] as bool? ?? true;
    s.soundVolume = ((j['soundVolume'] as num?)?.toDouble() ?? 0.8).clamp(0.0, 1.0);
    s.vibrationOn = j['vibrationOn'] as bool? ?? true;
    // Never more cats in a house than fit, and only in houses that exist.
    final inHouse = <int, int>{};
    for (final c in s.cats) {
      if (!c.inHouse) continue;
      if (c.house < 0 || c.house >= s.houses.length) c.house = 0;
      final n = (inHouse[c.house] ?? 0) + 1;
      inHouse[c.house] = n;
      if (n > Economy.maxCatsInHouse) c.inHouse = false;
    }
    return s;
  }
}

String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
