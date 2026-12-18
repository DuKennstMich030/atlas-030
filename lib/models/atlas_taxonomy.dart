import 'package:material_ui/material_ui.dart';

/// One category of the unified taxonomy shared by map, filter drawer,
/// checklist and codex.
class AtlasCategory {
  const AtlasCategory({
    required this.key,
    required this.labelDe,
    required this.icon,
    required this.color,
  });

  final String key;
  final String labelDe;
  final IconData icon;
  final Color color;
}

/// Ordered taxonomy. The order is the display order everywhere.
const atlasTaxonomy = <AtlasCategory>[
  AtlasCategory(key: 'landmark', labelDe: 'Sehenswürdigkeiten',
      icon: Icons.location_city, color: Color(0xFFFFC857)),
  AtlasCategory(key: 'safe', labelDe: 'Tresore',
      icon: Icons.lock_outline, color: Color(0xFFD8A8FF)),
  AtlasCategory(key: 'stash', labelDe: 'Unterschlüpfe',
      icon: Icons.inventory_2_outlined, color: Color(0xFFFF8F70)),
  AtlasCategory(key: 'secret', labelDe: 'Geheimnisse',
      icon: Icons.auto_awesome_outlined, color: Color(0xFF9EF0FF)),
  AtlasCategory(key: 'covert_ops', labelDe: 'Verdeckte Operationen',
      icon: Icons.security_outlined, color: Color(0xFF7FA8FF)),
  AtlasCategory(key: 'random_event', labelDe: 'Zufällige Ereignisse',
      icon: Icons.bolt_outlined, color: Color(0xFFFFB347)),
  AtlasCategory(key: 'trading_card', labelDe: 'Sammelkarten',
      icon: Icons.style_outlined, color: Color(0xFFF28AC8)),
  AtlasCategory(key: 'character', labelDe: 'Charaktere',
      icon: Icons.person_outline, color: Color(0xFF8FBDFF)),
  AtlasCategory(key: 'faction', labelDe: 'Fraktionen',
      icon: Icons.groups_outlined, color: Color(0xFFC9A0FF)),
  AtlasCategory(key: 'stranger', labelDe: 'Fremde & Freaks',
      icon: Icons.theater_comedy_outlined, color: Color(0xFFFF9EC7)),
  AtlasCategory(key: 'vehicle', labelDe: 'Fahrzeuge',
      icon: Icons.directions_car_outlined, color: Color(0xFF76E0B5)),
  AtlasCategory(key: 'weapon', labelDe: 'Waffen',
      icon: Icons.gps_fixed, color: Color(0xFFFF6B6B)),
  AtlasCategory(key: 'wildlife', labelDe: 'Wildtiere',
      icon: Icons.pets_outlined, color: Color(0xFF9BE37A)),
  AtlasCategory(key: 'radio', labelDe: 'Radio',
      icon: Icons.radio_outlined, color: Color(0xFF64D2FF)),
  AtlasCategory(key: 'shop', labelDe: 'Läden & Immobilien',
      icon: Icons.storefront_outlined, color: Color(0xFFE6D28A)),
  AtlasCategory(key: 'collectible', labelDe: 'Sammelobjekte',
      icon: Icons.diamond_outlined, color: Color(0xFF76E0B5)),
  AtlasCategory(key: 'intel', labelDe: 'Hinweise',
      icon: Icons.lightbulb_outline, color: Color(0xFF8FBDFF)),
];

/// Categories that are always offered, even before a pack fills them.
const atlasFeaturedCategoryKeys = ['covert_ops', 'random_event', 'trading_card'];

final Map<String, AtlasCategory> _byKey = {
  for (final category in atlasTaxonomy) category.key: category,
};
final Map<String, int> _order = {
  for (final (index, category) in atlasTaxonomy.indexed) category.key: index,
};

/// Maps legacy, German and plural spellings to a taxonomy key.
String atlasCanonicalCategory(String category) {
  final key = category.trim().toLowerCase();
  return switch (key) {
    'safehouse' || 'versteck' || 'unterschlupf' => 'stash',
    'easter_egg' || 'easter egg' || 'geheimnis' => 'secret',
    'strangers' => 'stranger',
    'business' || 'property' => 'shop',
    'tresor' => 'safe',
    'sammelkarte' || 'card' => 'trading_card',
    'covert_operation' || 'covert_op' => 'covert_ops',
    'event' || 'random_encounter' => 'random_event',
    _ => key,
  };
}

AtlasCategory? atlasCategoryFor(String key) => _byKey[atlasCanonicalCategory(key)];

String atlasCategoryLabel(String key) => atlasCategoryFor(key)?.labelDe ?? key;

/// Stable sort position; unknown custom categories follow alphabetically.
int atlasCategoryOrder(String key) =>
    _order[atlasCanonicalCategory(key)] ?? atlasTaxonomy.length;

int compareAtlasCategories(String a, String b) {
  final byOrder = atlasCategoryOrder(a).compareTo(atlasCategoryOrder(b));
  return byOrder != 0 ? byOrder : a.compareTo(b);
}
