import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/models/catalog.dart';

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
    this.patches = false,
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

  /// Orange and dark patches (calico).
  final bool patches;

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
            patches: true,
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
}
