import 'dart:ui';

/// K2Ran's whole look: a flat three-colour print palette.
/// Ink for the world, bone for the player and platforms, vermilion for danger.
/// Ochre and teal are small accents (gun/bullets and dash), never large fills.
class K2Palette {
  K2Palette._();

  static const Color ink = Color(0xFF0C0A08);
  static const Color ink2 = Color(0xFF17130F);
  static const Color ink2b = Color(0xFF201A14);
  static const Color ink3 = Color(0xFF2A231C);
  static const Color ink4 = Color(0xFF3B3228);
  static const Color inkFaded = Color(0x990C0A08);
  static const Color inkSoft = Color(0x590C0A08);

  static const Color bone = Color(0xFFEFE5CE);
  static const Color boneDim = Color(0xFFA99D86);
  static const Color boneGhost = Color(0x1FEFE5CE);

  static const Color vermilion = Color(0xFFD74B2A);
  static const Color vermilionDark = Color(0xFF8E2E1B);
  static const Color ochre = Color(0xFFE0A43A);
  static const Color teal = Color(0xFF3F7F77);
}
