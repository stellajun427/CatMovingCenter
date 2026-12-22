import 'dart:math' as math;

/// The markings drawn on a cat's coat.
enum CoatPattern {
  solid,
  stripes,
  cow,
  calico,
  tuxedo,
  points,
  tortie,
  // Made-up patterns, only on 3★ cats and up.
  paws,
  hearts,
  stars,
  dots,
  rainbow,
}

extension CoatPatternInfo on CoatPattern {
  String get label => switch (this) {
        CoatPattern.solid => '단색',
        CoatPattern.stripes => '줄무늬',
        CoatPattern.cow => '젖소',
        CoatPattern.calico => '삼색',
        CoatPattern.tuxedo => '턱시도',
        CoatPattern.points => '포인트',
        CoatPattern.tortie => '카오스',
        CoatPattern.paws => '발바닥',
        CoatPattern.hearts => '하트',
        CoatPattern.stars => '별',
        CoatPattern.dots => '물방울',
        CoatPattern.rainbow => '무지개',
      };

  /// Patterns no real cat has.
  bool get fantasy => index >= CoatPattern.paws.index;
}

/// The colours a coat is painted in.
enum CoatPalette {
  cheese,
  mackerel,
  choco,
  cream,
  black,
  gray,
  // Colours no real cat has.
  mint,
  lavender,
  strawberry,
  sky,
  peach,
  lemon,
}

extension CoatPaletteInfo on CoatPalette {
  String get label => switch (this) {
        CoatPalette.cheese => '치즈',
        CoatPalette.mackerel => '고등어',
        CoatPalette.choco => '초코',
        CoatPalette.cream => '크림',
        CoatPalette.black => '까망',
        CoatPalette.gray => '회색',
        CoatPalette.mint => '민트',
        CoatPalette.lavender => '라벤더',
        CoatPalette.strawberry => '딸기',
        CoatPalette.sky => '하늘',
        CoatPalette.peach => '복숭아',
        CoatPalette.lemon => '레몬',
      };

  bool get unreal => index >= CoatPalette.mint.index;
}

/// A cat's look: a pattern in a set of colours, e.g. "민트 젖소".
class CatCoat {
  const CatCoat(this.pattern, this.palette);
  final CoatPattern pattern;
  final CoatPalette palette;

  String get label => '${palette.label} ${pattern.label}';

  String get key => '${pattern.name}.${palette.name}';

  static CatCoat? fromKey(String? key) {
    if (key == null) return null;
    final parts = key.split('.');
    if (parts.length != 2) return null;
    final p = CoatPattern.values.where((x) => x.name == parts[0]).firstOrNull;
    final c = CoatPalette.values.where((x) => x.name == parts[1]).firstOrNull;
    return p == null || c == null ? null : CatCoat(p, c);
  }

  @override
  bool operator ==(Object other) =>
      other is CatCoat && other.pattern == pattern && other.palette == palette;

  @override
  int get hashCode => Object.hash(pattern, palette);

  /// Chance of a made-up pattern for a cat with [stars] (none below 3★).
  static double fantasyChance(int stars) =>
      const [0.0, 0.0, 0.0, 0.35, 0.55, 0.75][stars.clamp(1, 5)];

  /// Chance of made-up colours for a cat with [stars].
  static double unrealChance(int stars) =>
      const [0.0, 0.2, 0.35, 0.5, 0.6, 0.7][stars.clamp(1, 5)];

  /// A random coat for a new cat. Coats in [owned] are avoided when
  /// possible, so new visitors tend to look new.
  static CatCoat roll(math.Random rng, int stars, {Set<CatCoat> owned = const {}}) {
    CatCoat once() {
      final fantasy = rng.nextDouble() < fantasyChance(stars);
      final patterns =
          CoatPattern.values.where((p) => p.fantasy == fantasy).toList();
      final unreal = rng.nextDouble() < unrealChance(stars);
      final palettes =
          CoatPalette.values.where((c) => c.unreal == unreal).toList();
      return CatCoat(patterns[rng.nextInt(patterns.length)],
          palettes[rng.nextInt(palettes.length)]);
    }

    var coat = once();
    for (var i = 0; i < 6 && owned.contains(coat); i++) {
      coat = once();
    }
    return coat;
  }
}
