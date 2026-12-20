import 'catalog.dart';

/// One moving job (stage). The furniture list is shown before the stage
/// starts and drops onto the board in that order. Each day a new list is
/// drawn from the stage's [pool] (see `GameService.refreshOffers`);
/// [furniture] here is the list a run uses.
class StageDef {
  const StageDef({
    required this.number,
    required this.customer,
    required this.seconds,
    required this.colors,
    required this.furniture,
    this.spawnEvery = 14,
  });

  final int number;

  /// Name of the cat family that is moving.
  final String customer;

  /// Time limit in seconds.
  final int seconds;

  /// Number of block colours on the board (5 or 6).
  final int colors;

  /// Furniture that will drop, in order.
  final List<FurnitureKind> furniture;

  /// Seconds between furniture drops while one is already on the board.
  final int spawnEvery;

  /// Furniture you must collect to clear the stage.
  static const goal = 3;

  String get title => '$customer네 이사';

  /// The same stage with another furniture list (today's offer).
  StageDef withFurniture(List<FurnitureKind> list) => StageDef(
        number: number,
        customer: customer,
        seconds: seconds,
        colors: colors,
        furniture: List.unmodifiable(list),
        spawnEvery: spawnEvery,
      );

  /// Furniture shapes this stage can offer (일반 kinds; the rarity of each
  /// piece is rolled when a list is drawn). Later stages bring bigger pieces.
  List<FurnitureKind> get pool {
    final k = FurnitureKindRarity.commons;
    if (number <= 2) return [k[0], k[1], k[2]]; // plant, cushion, lamp
    if (number <= 4) return k.sublist(0, 5); // up to bookshelf and rug
    if (number <= 6) return k.sublist(1, 7); // cushion .. sofa
    if (number <= 8 || number >= 13) return k.toList(); // everything
    return k.sublist(3); // bookshelf .. cat house
  }

  /// Gold to draw a new furniture list right away.
  int get refreshCost => number * 20;

  /// Box blockers on the board at the start: 1-hit boxes from stage 7,
  /// 2-hit boxes from stage 10, a few more from stage 13 and 19.
  int get boxes {
    if (number < 7) return 0;
    if (number <= 12) return const [4, 5, 6][(number - 7) % 3];
    return const [4, 5, 6][(number - 13) % 3] + (number >= 19 ? 2 : 1);
  }

  int get boxHp => number >= 10 ? 2 : 1;

  /// From stage 13, furniture-like obstacles also drop from the top. They
  /// move like furniture but give nothing when they reach the bottom.
  bool get hasObstacles => number >= firstObstacleStage;
  static const firstObstacleStage = 13;

  /// Most obstacles on the board at once, and seconds between them.
  int get maxObstacles => number >= 19 ? 2 : 1;
  double get obstacleEvery => number >= 19 ? 11 : 15;

  static const all = <StageDef>[
    StageDef(number: 1, customer: '모모', seconds: 90, colors: 5, furniture: [
      FurnitureKind.plant, FurnitureKind.cushion, FurnitureKind.plant,
    ]),
    StageDef(number: 2, customer: '보리', seconds: 90, colors: 5, furniture: [
      FurnitureKind.cushion, FurnitureKind.lamp, FurnitureKind.plant,
    ]),
    StageDef(number: 3, customer: '두부', seconds: 90, colors: 5, furniture: [
      FurnitureKind.lamp, FurnitureKind.bookshelf, FurnitureKind.cushion,
    ]),
    StageDef(number: 4, customer: '라떼', seconds: 90, colors: 5, furniture: [
      FurnitureKind.rug, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 5, customer: '콩이', seconds: 80, colors: 5, furniture: [
      FurnitureKind.bookshelf, FurnitureKind.cushion, FurnitureKind.catTower,
    ]),
    StageDef(number: 6, customer: '나비', seconds: 80, colors: 5, furniture: [
      FurnitureKind.sofa, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 7, customer: '호떡', seconds: 80, colors: 5, furniture: [
      FurnitureKind.catTower, FurnitureKind.rug, FurnitureKind.cushion,
    ]),
    StageDef(number: 8, customer: '밤이', seconds: 80, colors: 5, furniture: [
      FurnitureKind.catHouse, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 9, customer: '율무', seconds: 75, colors: 6, furniture: [
      FurnitureKind.sofa, FurnitureKind.bookshelf, FurnitureKind.catTower,
    ]),
    StageDef(number: 10, customer: '망고', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.rug, FurnitureKind.sofa,
    ]),
    StageDef(number: 11, customer: '쿠키', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catTower, FurnitureKind.catHouse, FurnitureKind.bookshelf,
    ]),
    StageDef(number: 12, customer: '연두', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.sofa, FurnitureKind.catHouse,
    ]),
    StageDef(number: 13, customer: '꼬마', seconds: 75, colors: 6, furniture: [
      FurnitureKind.plant, FurnitureKind.sofa, FurnitureKind.rug,
    ]),
    StageDef(number: 14, customer: '찹쌀', seconds: 75, colors: 6, furniture: [
      FurnitureKind.lamp, FurnitureKind.catTower, FurnitureKind.cushion,
    ]),
    StageDef(number: 15, customer: '단추', seconds: 75, colors: 6, furniture: [
      FurnitureKind.bookshelf, FurnitureKind.catHouse, FurnitureKind.plant,
    ]),
    StageDef(number: 16, customer: '마루', seconds: 75, colors: 6, furniture: [
      FurnitureKind.sofa, FurnitureKind.lamp, FurnitureKind.catTower,
    ]),
    StageDef(number: 17, customer: '양갱', seconds: 75, colors: 6, furniture: [
      FurnitureKind.rug, FurnitureKind.bookshelf, FurnitureKind.catHouse,
    ]),
    StageDef(number: 18, customer: '토리', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catTower, FurnitureKind.sofa, FurnitureKind.plant,
    ]),
    StageDef(number: 19, customer: '감자', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.cushion, FurnitureKind.bookshelf,
    ]),
    StageDef(number: 20, customer: '코코', seconds: 75, colors: 6, furniture: [
      FurnitureKind.sofa, FurnitureKind.catTower, FurnitureKind.lamp,
    ]),
    StageDef(number: 21, customer: '하루', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.rug, FurnitureKind.sofa,
    ]),
    StageDef(number: 22, customer: '누룽지', seconds: 75, colors: 6, furniture: [
      FurnitureKind.bookshelf, FurnitureKind.catTower, FurnitureKind.catHouse,
    ]),
    StageDef(number: 23, customer: '푸딩', seconds: 75, colors: 6, furniture: [
      FurnitureKind.sofa, FurnitureKind.catHouse, FurnitureKind.catTower,
    ]),
    StageDef(number: 24, customer: '깨비', seconds: 75, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.sofa, FurnitureKind.catHouse,
    ]),
  ];

  /// The time limit never goes below this.
  static const minSeconds = 75;
}
