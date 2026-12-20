/// Pure game data shared by every page (no Flutter imports, so it can be
/// tested and reasoned about on its own).
library;

/// How rare a piece of furniture is. Every furniture shape comes in all
/// four; rarer pieces drop less often and give more per star.
enum Rarity { common, fine, rare, legend }

extension RarityInfo on Rarity {
  String get label => const ['일반', '고급', '희귀', '전설'][index];
}

/// Every kind of furniture in the game: 8 shapes x 4 rarities.
///
/// The first 8 are the 일반 (common) pieces and keep their old names, so
/// older saves still load. The rest follow in shape order, three each
/// (고급, 희귀, 전설).
enum FurnitureKind {
  plant,
  cushion,
  lamp,
  bookshelf,
  rug,
  catTower,
  sofa,
  catHouse,
  plantFine,
  plantRare,
  plantLegend,
  cushionFine,
  cushionRare,
  cushionLegend,
  lampFine,
  lampRare,
  lampLegend,
  bookshelfFine,
  bookshelfRare,
  bookshelfLegend,
  rugFine,
  rugRare,
  rugLegend,
  catTowerFine,
  catTowerRare,
  catTowerLegend,
  sofaFine,
  sofaRare,
  sofaLegend,
  catHouseFine,
  catHouseRare,
  catHouseLegend,
}

/// Number of furniture shapes (the 일반 kinds).
const furnitureShapes = 8;

extension FurnitureKindRarity on FurnitureKind {
  /// The 일반 kind with the same shape (art, size, room footprint).
  FurnitureKind get base => index < furnitureShapes
      ? this
      : FurnitureKind.values[(index - furnitureShapes) ~/ 3];

  Rarity get rarity => index < furnitureShapes
      ? Rarity.common
      : Rarity.values[1 + (index - furnitureShapes) % 3];

  /// The kind with this shape and [r].
  FurnitureKind withRarity(Rarity r) => r == Rarity.common
      ? base
      : FurnitureKind.values[furnitureShapes + base.index * 3 + r.index - 1];

  /// The 8 common kinds, small to big.
  static List<FurnitureKind> get commons =>
      FurnitureKind.values.sublist(0, furnitureShapes);
}

/// Name and puzzle size of a furniture kind.
///
/// [pw] x [ph] is how many cells the furniture takes on the 3-match board
/// (1x1 up to 3x3). Bigger furniture is harder to bring down, so it gives
/// stronger effects in the house (see `Economy`).
class FurnitureInfo {
  const FurnitureInfo(this.kind, this.name, this.pw, this.ph);

  final FurnitureKind kind;
  final String name;
  final int pw;
  final int ph;

  int get area => pw * ph;

  String get sizeLabel => '$pw×$ph';

  Rarity get rarity => kind.rarity;

  static const all = <FurnitureInfo>[
    FurnitureInfo(FurnitureKind.plant, '몬스테라 화분', 1, 1),
    FurnitureInfo(FurnitureKind.cushion, '폭신 방석', 2, 1),
    FurnitureInfo(FurnitureKind.lamp, '달빛 스탠드', 1, 2),
    FurnitureInfo(FurnitureKind.bookshelf, '작은 책장', 2, 2),
    FurnitureInfo(FurnitureKind.rug, '보라 러그', 3, 1),
    FurnitureInfo(FurnitureKind.catTower, '캣타워', 2, 3),
    FurnitureInfo(FurnitureKind.sofa, '하늘 소파', 3, 2),
    FurnitureInfo(FurnitureKind.catHouse, '고양이 하우스', 3, 3),
    FurnitureInfo(FurnitureKind.plantFine, '싱그러운 몬스테라', 1, 1),
    FurnitureInfo(FurnitureKind.plantRare, '반짝 몬스테라', 1, 1),
    FurnitureInfo(FurnitureKind.plantLegend, '황금 몬스테라', 1, 1),
    FurnitureInfo(FurnitureKind.cushionFine, '구름 방석', 2, 1),
    FurnitureInfo(FurnitureKind.cushionRare, '별사탕 방석', 2, 1),
    FurnitureInfo(FurnitureKind.cushionLegend, '황금 방석', 2, 1),
    FurnitureInfo(FurnitureKind.lampFine, '노을 스탠드', 1, 2),
    FurnitureInfo(FurnitureKind.lampRare, '오로라 스탠드', 1, 2),
    FurnitureInfo(FurnitureKind.lampLegend, '황금 스탠드', 1, 2),
    FurnitureInfo(FurnitureKind.bookshelfFine, '원목 책장', 2, 2),
    FurnitureInfo(FurnitureKind.bookshelfRare, '마법 책장', 2, 2),
    FurnitureInfo(FurnitureKind.bookshelfLegend, '황금 책장', 2, 2),
    FurnitureInfo(FurnitureKind.rugFine, '꽃밭 러그', 3, 1),
    FurnitureInfo(FurnitureKind.rugRare, '은하수 러그', 3, 1),
    FurnitureInfo(FurnitureKind.rugLegend, '황금 러그', 3, 1),
    FurnitureInfo(FurnitureKind.catTowerFine, '숲속 캣타워', 2, 3),
    FurnitureInfo(FurnitureKind.catTowerRare, '구름성 캣타워', 2, 3),
    FurnitureInfo(FurnitureKind.catTowerLegend, '황금 캣타워', 2, 3),
    FurnitureInfo(FurnitureKind.sofaFine, '벨벳 소파', 3, 2),
    FurnitureInfo(FurnitureKind.sofaRare, '별무리 소파', 3, 2),
    FurnitureInfo(FurnitureKind.sofaLegend, '황금 소파', 3, 2),
    FurnitureInfo(FurnitureKind.catHouseFine, '통나무 하우스', 3, 3),
    FurnitureInfo(FurnitureKind.catHouseRare, '별빛 하우스', 3, 3),
    FurnitureInfo(FurnitureKind.catHouseLegend, '황금 고양이 성', 3, 3),
  ];

  static FurnitureInfo of(FurnitureKind kind) => all[kind.index];
}

/// Coat patterns for the cats.
enum CatBreed { cheese, mackerel, tuxedo, calico, siamese, black, white, blue }

extension CatBreedName on CatBreed {
  String get label => switch (this) {
        CatBreed.cheese => '치즈 태비',
        CatBreed.mackerel => '고등어 태비',
        CatBreed.tuxedo => '턱시도',
        CatBreed.calico => '삼색이',
        CatBreed.siamese => '포인트',
        CatBreed.black => '까망이',
        CatBreed.white => '하양이',
        CatBreed.blue => '회색 구름',
      };
}

/// Names given to visiting cats.
const catNames = <String>[
  '모모', '보리', '두부', '라떼', '콩이', '나비', '호떡', '밤이', '율무', '망고',
  '쿠키', '연두', '꼬마', '찹쌀', '단추', '마루', '양갱', '토리', '감자', '코코',
  '하루', '누룽지', '푸딩', '깨비', '소금', '후추', '자두', '모찌', '도토리', '구름',
];
