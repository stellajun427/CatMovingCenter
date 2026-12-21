import 'catalog.dart';
import 'economy.dart';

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

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'breed': breed.name,
        'stars': stars,
        'goldGain': goldGain,
        'inHouse': inHouse,
        'arrivedOn': arrivedOn,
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

  /// Furniture layout of the house.
  List<PlacedRecord> placed = [];

  int houseLevel = 1;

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
    ));
    return s;
  }

  List<OwnedCat> get houseCats => cats.where((c) => c.inHouse).toList();
  List<OwnedCat> get storedCats => cats.where((c) => !c.inHouse).toList();

  Map<String, Object?> toJson() => {
        'version': version,
        'gold': gold,
        'goldFraction': goldFraction,
        'counts': {for (final e in counts.entries) e.key.name: e.value},
        'levels': {for (final e in levels.entries) e.key.name: e.value},
        'placed': [for (final p in placed) p.toJson()],
        'houseLevel': houseLevel,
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
    s.placed = [
      for (final p in (j['placed'] as List?) ?? const [])
        ?PlacedRecord.fromJson((p as Map).cast<String, Object?>()),
    ];
    s.houseLevel =
        ((j['houseLevel'] as num?)?.toInt() ?? 1).clamp(1, Economy.maxHouseLevel);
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
    // Never more cats in the house than fit.
    var inHouse = 0;
    for (final c in s.cats) {
      if (c.inHouse) {
        inHouse++;
        if (inHouse > Economy.maxCatsInHouse) c.inHouse = false;
      }
    }
    return s;
  }
}

String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
