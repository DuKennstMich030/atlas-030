import 'atlas_pin.dart';

/// Normalized category keys that name a real safehouse. The broader `stash`
/// / `versteck` category also holds wrecks, yachts and underwater stations,
/// so it only qualifies through an explicit `isSafehouse: true`.
const atlasSafehouseCategoryKeys = {
  'safehouse',
  'safehouses',
  'unterschlupf',
  'unterschlüpfe',
};

final _nonSafehouseHint = RegExp(
  r'unterwasser|underwater|wrack|wreck|yacht|jacht|boot\b|boat',
);

/// Strict allowlist for the `UNTERSCHLUPF` selector: an explicit
/// `isSafehouse` flag wins; otherwise only a safehouse category key counts,
/// and never for water-bound places.
bool atlasIsSafehousePin(AtlasPin pin) {
  final flag = pin.isSafehouse;
  if (flag != null) return flag;
  if (!atlasSafehouseCategoryKeys.contains(pin.category.trim().toLowerCase())) {
    return false;
  }
  return !_nonSafehouseHint.hasMatch('${pin.id} ${pin.title}'.toLowerCase());
}

class AtlasSafehouse {
  const AtlasSafehouse({
    required this.id,
    required this.name,
    required this.district,
    required this.x,
    required this.y,
    required this.chapterMin,
    required this.perk,
  });

  final String id;
  final String name;
  final String district;
  final double x;
  final double y;
  final int chapterMin;
  final String perk;

  factory AtlasSafehouse.fromJson(Map<String, Object?> json) => AtlasSafehouse(
        id: _string(json, 'id'),
        name: _string(json, 'name'),
        district: _string(json, 'district'),
        x: _number(json, 'x'),
        y: _number(json, 'y'),
        chapterMin: _chapter(json, 'chapterMin'),
        perk: _string(json, 'perk'),
      );

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Safehouse "$key" must be a non-empty string.');
    }
    return value;
  }

  static double _number(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! num || !value.isFinite || value < 0 || value > 1) {
      throw FormatException(
        'Safehouse "$key" must be a normalized number from 0 to 1.',
      );
    }
    return value.toDouble();
  }

  static int _chapter(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Safehouse "$key" must be an integer from 1 to 5.');
    }
    return value;
  }
}
