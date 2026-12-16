/// Pure game data shared by every page (no Flutter imports, so it can be
/// tested and reasoned about on its own).
library;

/// Every kind of furniture in the game.
enum FurnitureKind {
  plant,
  cushion,
  lamp,
  bookshelf,
  rug,
  catTower,
  sofa,
  catHouse,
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

  static const all = <FurnitureInfo>[
    FurnitureInfo(FurnitureKind.plant, '몬스테라 화분', 1, 1),
    FurnitureInfo(FurnitureKind.cushion, '폭신 방석', 2, 1),
    FurnitureInfo(FurnitureKind.lamp, '달빛 스탠드', 1, 2),
    FurnitureInfo(FurnitureKind.bookshelf, '작은 책장', 2, 2),
    FurnitureInfo(FurnitureKind.rug, '보라 러그', 3, 1),
    FurnitureInfo(FurnitureKind.catTower, '캣타워', 2, 3),
    FurnitureInfo(FurnitureKind.sofa, '하늘 소파', 3, 2),
    FurnitureInfo(FurnitureKind.catHouse, '고양이 하우스', 3, 3),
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
