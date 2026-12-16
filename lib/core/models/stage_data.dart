import 'catalog.dart';

/// One moving job (stage). The furniture list is fixed and shown before the
/// stage starts; it drops onto the board in this order.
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
