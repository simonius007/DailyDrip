import 'package:flutter/material.dart';

/// Farbpalette der App – jeweils mit einer hellen und einer dunklen Variante.
class Palette {
  const Palette({
    required this.id,
    required this.name,
    required this.seed,
    required this.primaryLight,
    required this.primaryDark,
    required this.bgLight,
    required this.bgDark,
    required this.cardLight,
    required this.cardDark,
    required this.waterLight,
    required this.waterDark,
  });

  final String id;
  final String name;
  final Color seed;
  final Color primaryLight;
  final Color primaryDark;
  final Color bgLight;
  final Color bgDark;
  final Color cardLight;
  final Color cardDark;

  /// Wasserverlauf (oben, unten).
  final (Color, Color) waterLight;
  final (Color, Color) waterDark;

  static const ocean = Palette(
    id: 'ocean',
    name: 'Ozean',
    seed: Color(0xFF2F80FF),
    primaryLight: Color(0xFF1F6BFF),
    primaryDark: Color(0xFF6FA8FF),
    bgLight: Color(0xFFF4F8FF),
    bgDark: Color(0xFF060E1D),
    cardLight: Color(0xFFFFFFFF),
    cardDark: Color(0xFF0E1A31),
    waterLight: (Color(0xFF6CC4FF), Color(0xFF1F6BFF)),
    waterDark: (Color(0xFF4AA8FF), Color(0xFF1748C9)),
  );

  static const lagoon = Palette(
    id: 'lagoon',
    name: 'Lagune',
    seed: Color(0xFF0FB5AE),
    primaryLight: Color(0xFF0A9A94),
    primaryDark: Color(0xFF4FD8CF),
    bgLight: Color(0xFFF2FBFA),
    bgDark: Color(0xFF041517),
    cardLight: Color(0xFFFFFFFF),
    cardDark: Color(0xFF0B2427),
    waterLight: (Color(0xFF6EE7DC), Color(0xFF0A9A94)),
    waterDark: (Color(0xFF3CCFC4), Color(0xFF07716D)),
  );

  static const glacier = Palette(
    id: 'glacier',
    name: 'Gletscher',
    seed: Color(0xFF38BDF8),
    primaryLight: Color(0xFF0284C7),
    primaryDark: Color(0xFF7DD3FC),
    bgLight: Color(0xFFF3FAFE),
    bgDark: Color(0xFF07131B),
    cardLight: Color(0xFFFFFFFF),
    cardDark: Color(0xFF0F222E),
    waterLight: (Color(0xFFA5E4FF), Color(0xFF0EA5E9)),
    waterDark: (Color(0xFF7DD3FC), Color(0xFF0369A1)),
  );

  static const midnight = Palette(
    id: 'midnight',
    name: 'Mitternacht',
    seed: Color(0xFF6366F1),
    primaryLight: Color(0xFF4F46E5),
    primaryDark: Color(0xFFA5B4FC),
    bgLight: Color(0xFFF5F5FF),
    bgDark: Color(0xFF09091C),
    cardLight: Color(0xFFFFFFFF),
    cardDark: Color(0xFF15153A),
    waterLight: (Color(0xFF9DA8FF), Color(0xFF4F46E5)),
    waterDark: (Color(0xFF818CF8), Color(0xFF3730A3)),
  );

  static const sunset = Palette(
    id: 'sunset',
    name: 'Abendrot',
    seed: Color(0xFFFF6B6B),
    primaryLight: Color(0xFFE5484D),
    primaryDark: Color(0xFFFF9B8F),
    bgLight: Color(0xFFFFF7F5),
    bgDark: Color(0xFF1A0B10),
    cardLight: Color(0xFFFFFFFF),
    cardDark: Color(0xFF2A121A),
    waterLight: (Color(0xFFFFB199), Color(0xFFFF5E62)),
    waterDark: (Color(0xFFFF8A80), Color(0xFFB8323F)),
  );

  static const all = [ocean, lagoon, glacier, midnight, sunset];

  static Palette byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => ocean);
}
