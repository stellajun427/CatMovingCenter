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

  /// Furniture this stage can offer. Later stages bring bigger pieces.
  List<FurnitureKind> get pool {
    const k = FurnitureKind.values;
    if (number <= 2) return [k[0], k[1], k[2]]; // plant, cushion, lamp
    if (number <= 4) return k.sublist(0, 5); // up to bookshelf and rug
    if (number <= 6) return k.sublist(1, 7); // cushion .. sofa
    if (number <= 8) return k.toList(); // everything
    return k.sublist(3); // bookshelf .. cat house
  }

  /// Gold to draw a new furniture list right away.
  int get refreshCost => number * 20;

  /// Box blockers on the board at the start: 1-hit boxes from stage 7,
  /// 2-hit boxes from stage 10.
  int get boxes => number < 7 ? 0 : const [4, 5, 6, 4, 5, 6][(number - 7) % 6];
  int get boxHp => number >= 10 ? 2 : 1;

  static const all = <StageDef>[
    StageDef(number: 1, customer: '모모', seconds: 120, colors: 5, furniture: [
      FurnitureKind.plant, FurnitureKind.cushion, FurnitureKind.plant,
    ]),
    StageDef(number: 2, customer: '보리', seconds: 120, colors: 5, furniture: [
      FurnitureKind.cushion, FurnitureKind.lamp, FurnitureKind.plant,
    ]),
    StageDef(number: 3, customer: '두부', seconds: 120, colors: 5, furniture: [
      FurnitureKind.lamp, FurnitureKind.bookshelf, FurnitureKind.cushion,
    ]),
    StageDef(number: 4, customer: '라떼', seconds: 120, colors: 5, furniture: [
      FurnitureKind.rug, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 5, customer: '콩이', seconds: 110, colors: 5, furniture: [
      FurnitureKind.bookshelf, FurnitureKind.cushion, FurnitureKind.catTower,
    ]),
    StageDef(number: 6, customer: '나비', seconds: 110, colors: 5, furniture: [
      FurnitureKind.sofa, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 7, customer: '호떡', seconds: 110, colors: 5, furniture: [
      FurnitureKind.catTower, FurnitureKind.rug, FurnitureKind.cushion,
    ]),
    StageDef(number: 8, customer: '밤이', seconds: 110, colors: 5, furniture: [
      FurnitureKind.catHouse, FurnitureKind.plant, FurnitureKind.lamp,
    ]),
    StageDef(number: 9, customer: '율무', seconds: 100, colors: 6, furniture: [
      FurnitureKind.sofa, FurnitureKind.bookshelf, FurnitureKind.catTower,
    ]),
    StageDef(number: 10, customer: '망고', seconds: 100, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.rug, FurnitureKind.sofa,
    ]),
    StageDef(number: 11, customer: '쿠키', seconds: 100, colors: 6, furniture: [
      FurnitureKind.catTower, FurnitureKind.catHouse, FurnitureKind.bookshelf,
    ]),
    StageDef(number: 12, customer: '연두', seconds: 100, colors: 6, furniture: [
      FurnitureKind.catHouse, FurnitureKind.sofa, FurnitureKind.catHouse,
    ]),
  ];
}
