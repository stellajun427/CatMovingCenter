import 'package:material_ui/material_ui.dart';

import '../core/models/catalog.dart';

/// Colour palette for 고양이 이삿짐센터.
/// See docs/ART_CONCEPT.md for the reasoning behind each colour.
class Palette {
  Palette._();

  // Lines & text
  static const outline = Color(0xFF5A4032); // cocoa brown outline
  static const text = Color(0xFF5A4032);
  static const textSoft = Color(0xFF8A6E5C);

  // Sky & outside
  static const skyTop = Color(0xFFBFE6FF);
  static const skyBottom = Color(0xFFFFF3D6);
  static const cloud = Color(0xFFFFFFFF);
  static const hillBack = Color(0xFFC9EBB5);
  static const hillFront = Color(0xFFA6DA92);
  static const grassDot = Color(0xFF8CCB7A);

  // House
  static const roof = Color(0xFFFF9A8E);
  static const roofDark = Color(0xFFF07C72);
  static const chimney = Color(0xFFE8B47A);
  static const wallOutside = Color(0xFFFFF1DC);
  static const wallFrame = Color(0xFFE9C9A3);
  static const wallpaper = Color(0xFFCDEFE3);
  static const wallpaperDot = Color(0xFFB2E3D1);
  static const skirting = Color(0xFFFFFBF3);
  static const floor = Color(0xFFF5C98E);
  static const floorLine = Color(0xFFE2AF72);
  static const windowSky = Color(0xFFD9F1FF);
  static const windowFrame = Color(0xFFFFFFFF);

  // Cat (cream-cheese tabby)
  static const catFur = Color(0xFFFFD3A1);
  static const catStripe = Color(0xFFF2A65A);
  static const catBelly = Color(0xFFFFF4E6);
  static const catInnerEar = Color(0xFFFFB4B4);
  static const catNose = Color(0xFFF07C82);
  static const catEye = Color(0xFF3B2A22);
  static const blush = Color(0xFFFF9E9E);

  // UI
  static const yellow = Color(0xFFFFD45C);
  static const yellowShadow = Color(0xFFE9A93A);
  static const mint = Color(0xFF8FD8C8);
  static const mintShadow = Color(0xFF5DB8A6);
  static const pink = Color(0xFFFFB3C7);
  static const pinkShadow = Color(0xFFE88AA4);
  static const panel = Color(0xFFFFF8EC);
  static const panelBorder = Color(0xFFE9C9A3);
  static const navBar = Color(0xFFFFEFD9);
  static const gem = Color(0xFFC9A8FF);
  static const gemDark = Color(0xFF8E6BDB);
  static const gemLight = Color(0xFFEDE2FF);

  // Furniture
  static const wood = Color(0xFFD9A066);
  static const woodDark = Color(0xFFB97F48);
  static const sofa = Color(0xFF9CCBF0);
  static const sofaDark = Color(0xFF79AEDB);
  static const cushion = Color(0xFFFFB7C9);
  static const cushionDark = Color(0xFFF194AE);
  static const rug = Color(0xFFC7B8F2);
  static const rugDark = Color(0xFFA897E0);
  static const plantLeaf = Color(0xFF7FCB86);
  static const plantLeafDark = Color(0xFF5FB06A);
  static const pot = Color(0xFFF2A07B);
  static const sisal = Color(0xFFE8CFA0);
  static const towerCarpet = Color(0xFFB6DCF5);
  static const book1 = Color(0xFFFF9A8E);
  static const book2 = Color(0xFF8FD8C8);
  static const book3 = Color(0xFFFFD45C);

  // Feedback
  static const ok = Color(0xFF7FD69A);
  static const bad = Color(0xFFFF8080);
  static const heart = Color(0xFFFF7A90);
}

/// Furniture rarity colours: 일반 beige, 고급 green, 희귀 blue, 전설 gold.
class RarityColors {
  RarityColors._();

  static const _main = [
    Color(0xFFE9C9A3),
    Color(0xFF8ED98A),
    Color(0xFF8CC2FF),
    Color(0xFFFFC233),
  ];
  static const _dark = [
    Color(0xFFC9A57E),
    Color(0xFF4FA35A),
    Color(0xFF4F8FDB),
    Color(0xFFE5892A),
  ];

  static Color of(Rarity r) => _main[r.index];
  static Color dark(Rarity r) => _dark[r.index];
}
