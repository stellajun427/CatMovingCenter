import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/models/cat_coat.dart';
import '../core/models/catalog.dart';
import '../core/models/save_data.dart';

export '../core/models/cat_coat.dart' show CoatPattern;

/// Colours of one cat's coat. Every breed is drawn with the same chibi
/// shapes; only the colours and markings change.
@immutable
class CatLook {
  const CatLook({
    required this.fur,
    required this.belly,
    this.stripe,
    Color? legs,
    Color? ear,
    Color? tail,
    Color? muzzle,
    this.innerEar = Palette.catInnerEar,
    this.eye = Palette.catEye,
    this.pattern = CoatPattern.solid,
    this.mark = patchOrange,
    this.mark2 = patchDark,
  })  : legs = legs ?? fur,
        ear = ear ?? fur,
        tail = tail ?? fur,
        muzzle = muzzle ?? belly;

  final Color fur;
  final Color belly;

  /// Tabby stripes, or null for none.
  final Color? stripe;
  final Color legs;
  final Color ear;
  final Color tail;
  final Color muzzle;
  final Color innerEar;
  final Color eye;

  /// Markings drawn over the body and head (stripes use [stripe]).
  final CoatPattern pattern;

  /// The main and second colour of the markings.
  final Color mark;
  final Color mark2;

  /// Any markings drawn as shapes over the body.
  bool get patches =>
      pattern != CoatPattern.solid && pattern != CoatPattern.stripes &&
      pattern != CoatPattern.tuxedo && pattern != CoatPattern.points;

  static const patchOrange = Color(0xFFF2A65A);
  static const patchDark = Color(0xFF6B5348);

  static const cheese = CatLook(
    fur: Palette.catFur,
    stripe: Palette.catStripe,
    belly: Palette.catBelly,
  );

  static CatLook of(CatBreed breed) => switch (breed) {
        CatBreed.cheese => cheese,
        CatBreed.mackerel => const CatLook(
            fur: Color(0xFFC9C2B8),
            stripe: Color(0xFF857A6E),
            belly: Color(0xFFF7F2EA),
          ),
        CatBreed.tuxedo => const CatLook(
            fur: Color(0xFF55505C),
            belly: Color(0xFFFFFFFF),
            legs: Color(0xFFFFFFFF),
            eye: Color(0xFF3B2A22),
            innerEar: Color(0xFFE79AA5),
          ),
        CatBreed.calico => const CatLook(
            fur: Color(0xFFFFFAF3),
            belly: Color(0xFFFFFFFF),
            tail: patchOrange,
            pattern: CoatPattern.calico,
          ),
        CatBreed.siamese => const CatLook(
            fur: Color(0xFFF7EBDA),
            belly: Color(0xFFFFF8EE),
            legs: Color(0xFF8A6A58),
            ear: Color(0xFF8A6A58),
            tail: Color(0xFF8A6A58),
            muzzle: Color(0xFFB89580),
            eye: Color(0xFF4F8FD0),
          ),
        CatBreed.black => const CatLook(
            fur: Color(0xFF45404C),
            belly: Color(0xFF57515E),
            muzzle: Color(0xFF5E5866),
            eye: Color(0xFFE3C64E),
            innerEar: Color(0xFFD58E9C),
          ),
        CatBreed.white => const CatLook(
            fur: Color(0xFFFFFFFF),
            belly: Color(0xFFFFF6EC),
            eye: Color(0xFF5A9BD8),
          ),
        CatBreed.blue => const CatLook(
            fur: Color(0xFFA9B5C9),
            belly: Color(0xFFC9D2E0),
            muzzle: Color(0xFFC9D2E0),
            eye: Color(0xFF63A86E),
          ),
      };

  /// The look of an owned cat: its coat, or its breed for older cats.
  static CatLook ofCat(OwnedCat cat) {
    final coat = cat.coat;
    return coat == null ? of(cat.breed) : forCoat(coat);
  }

  static const _white = Color(0xFFFFFCF7);

  /// (fur, belly, mark, mark2, eye) for each palette.
  static const _palettes = <CoatPalette, (Color, Color, Color, Color, Color)>{
    CoatPalette.cheese: (Color(0xFFF6C27A), Color(0xFFFFF3E2), Color(0xFFE39448), Color(0xFFA86A3A), Palette.catEye),
    CoatPalette.mackerel: (Color(0xFFC9C2B8), Color(0xFFF7F2EA), Color(0xFF7E7368), Color(0xFFB79A7E), Color(0xFF6FA36A)),
    CoatPalette.choco: (Color(0xFFA87A5E), Color(0xFFF1DCC8), Color(0xFF6E4A39), Color(0xFFD9A47A), Color(0xFFE3B24E)),
    CoatPalette.cream: (Color(0xFFF7E7CF), Color(0xFFFFFAF2), Color(0xFFD8B48C), Color(0xFFEBA37A), Color(0xFF5A9BD8)),
    CoatPalette.black: (Color(0xFF4A4550), Color(0xFF5E5866), Color(0xFF2E2A33), Color(0xFFF2A65A), Color(0xFFE3C64E)),
    CoatPalette.gray: (Color(0xFFA9B5C9), Color(0xFFD6DDE8), Color(0xFF6E7C92), Color(0xFFE8B4C0), Color(0xFF63A86E)),
    CoatPalette.mint: (Color(0xFFAEE5D3), Color(0xFFEFFBF6), Color(0xFF4FAE92), Color(0xFFF6A9BF), Color(0xFF4F8FD0)),
    CoatPalette.lavender: (Color(0xFFCDB9EE), Color(0xFFF5EFFF), Color(0xFF8E70CC), Color(0xFFF7B9D2), Color(0xFFE3B24E)),
    CoatPalette.strawberry: (Color(0xFFF7B8C8), Color(0xFFFFF0F4), Color(0xFFE0688B), Color(0xFFF4D35E), Color(0xFF5FA86F)),
    CoatPalette.sky: (Color(0xFFA9D4F5), Color(0xFFEEF7FF), Color(0xFF4F92D0), Color(0xFFFFD96B), Color(0xFFE3B24E)),
    CoatPalette.peach: (Color(0xFFFFC9A8), Color(0xFFFFF3EA), Color(0xFFEE7E5C), Color(0xFF8FCFB0), Color(0xFF6FA36A)),
    CoatPalette.lemon: (Color(0xFFF7E38A), Color(0xFFFFFBE6), Color(0xFFD6A92C), Color(0xFFF08FAE), Color(0xFF4F8FD0)),
  };

  /// The look for a coat: a pattern painted in a palette.
  static CatLook forCoat(CatCoat coat) {
    final (fur, belly, mark, mark2, eye) = _palettes[coat.palette]!;
    return switch (coat.pattern) {
      CoatPattern.solid => CatLook(fur: fur, belly: belly, eye: eye),
      CoatPattern.stripes =>
        CatLook(fur: fur, belly: belly, stripe: mark, eye: eye, pattern: CoatPattern.stripes),
      CoatPattern.cow => CatLook(
          fur: _white, belly: _white, tail: mark, eye: eye,
          pattern: CoatPattern.cow, mark: mark, mark2: mark),
      CoatPattern.calico => CatLook(
          fur: _white, belly: _white, tail: mark, eye: eye,
          pattern: CoatPattern.calico, mark: mark, mark2: fur),
      CoatPattern.tuxedo => CatLook(
          fur: mark, belly: _white, legs: _white, muzzle: _white, eye: eye,
          pattern: CoatPattern.tuxedo),
      CoatPattern.points => CatLook(
          fur: belly, belly: _white, legs: mark, ear: mark, tail: mark,
          muzzle: Color.lerp(mark, belly, 0.45), eye: eye,
          pattern: CoatPattern.points),
      CoatPattern.tortie => CatLook(
          fur: mark, belly: Color.lerp(mark, belly, 0.35)!, eye: eye,
          pattern: CoatPattern.tortie, mark: fur, mark2: mark2),
      CoatPattern.paws ||
      CoatPattern.dots =>
        CatLook(fur: fur, belly: belly, eye: eye, pattern: coat.pattern, mark: mark, mark2: mark2),
      CoatPattern.hearts ||
      CoatPattern.stars ||
      CoatPattern.rainbow =>
        CatLook(fur: fur, belly: belly, eye: eye, pattern: coat.pattern, mark: mark2, mark2: mark),
    };
  }
}
