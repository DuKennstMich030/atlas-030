import '../../../models/atlas_code.dart';
import '../../../models/atlas_pin.dart';
import '../../../models/atlas_schema.dart';
import '../../../models/atlas_taxonomy.dart';

/// Lookup tables built exactly once when a pack is loaded, so widgets never
/// filter, sort or parse pack data inside `build()`.
class AtlasPackIndex {
  AtlasPackIndex._({
    required this.pins,
    required Map<String, AtlasPin> byId,
    required Map<String, List<AtlasPin>> byInteriorGroup,
    required Map<AtlasAvailabilityType, List<AtlasPin>> byAvailability,
    required Map<String, List<AtlasPin>> byAlias,
    required Map<String, List<AtlasPin>> byCategory,
    required Map<String, List<AtlasCode>> codesByInteriorGroup,
    required this.categories,
    required this.completionPinIds,
  })  : _byId = byId,
        _byInteriorGroup = byInteriorGroup,
        _byAvailability = byAvailability,
        _byAlias = byAlias,
        _byCategory = byCategory,
        _codesByInteriorGroup = codesByInteriorGroup;

  static final empty = AtlasPackIndexer.build(const [], const []);

  final List<AtlasPin> pins;
  final Map<String, AtlasPin> _byId;
  final Map<String, List<AtlasPin>> _byInteriorGroup;
  final Map<AtlasAvailabilityType, List<AtlasPin>> _byAvailability;
  final Map<String, List<AtlasPin>> _byAlias;
  final Map<String, List<AtlasPin>> _byCategory;
  final Map<String, List<AtlasCode>> _codesByInteriorGroup;

  /// Taxonomy keys present in the pack, in taxonomy display order.
  final List<String> categories;

  /// Verified pins that count towards 100 %.
  final Set<String> completionPinIds;

  AtlasPin? byId(String id) => _byId[id];

  List<AtlasPin> interiorGroup(String? groupId) =>
      groupId == null ? const [] : _byInteriorGroup[groupId] ?? const [];

  List<AtlasCode> interiorCodes(String? groupId) =>
      groupId == null ? const [] : _codesByInteriorGroup[groupId] ?? const [];

  List<AtlasPin> byAvailability(AtlasAvailabilityType type) =>
      _byAvailability[type] ?? const [];

  /// Case-insensitive exact alias lookup (German or English name).
  List<AtlasPin> byAlias(String alias) =>
      _byAlias[alias.trim().toLowerCase()] ?? const [];

  List<AtlasPin> byCategory(String key) => _byCategory[key] ?? const [];

  int categoryCount(String key) => _byCategory[key]?.length ?? 0;
}

class AtlasPackIndexer {
  const AtlasPackIndexer._();

  static AtlasPackIndex build(List<AtlasPin> pins, List<AtlasCode> codes) {
    final byId = <String, AtlasPin>{};
    final groups = <String, List<AtlasPin>>{};
    final availability = <AtlasAvailabilityType, List<AtlasPin>>{};
    final aliases = <String, List<AtlasPin>>{};
    final categories = <String, List<AtlasPin>>{};
    final codeGroups = <String, List<AtlasCode>>{};
    final completion = <String>{};
    for (final pin in pins) {
      byId[pin.id] = pin;
      if (pin.interiorGroupId case final group?) (groups[group] ??= []).add(pin);
      (availability[pin.availabilityType] ??= []).add(pin);
      (categories[pin.taxonomyKey] ??= []).add(pin);
      for (final alias in {pin.title, ...pin.searchAliases}) {
        final key = alias.trim().toLowerCase();
        if (key.isNotEmpty) (aliases[key] ??= []).add(pin);
      }
      if (pin.countsTowardsCompletion) completion.add(pin.id);
    }
    for (final code in codes) {
      if (code.interiorGroupId case final group?) (codeGroups[group] ??= []).add(code);
    }
    List<T> freeze<T>(List<T> list) => List.unmodifiable(list);
    return AtlasPackIndex._(
      pins: List.unmodifiable(pins),
      byId: Map.unmodifiable(byId),
      byInteriorGroup: Map.unmodifiable(groups.map((k, v) => MapEntry(k, freeze(v)))),
      byAvailability:
          Map.unmodifiable(availability.map((k, v) => MapEntry(k, freeze(v)))),
      byAlias: Map.unmodifiable(aliases.map((k, v) => MapEntry(k, freeze(v)))),
      byCategory: Map.unmodifiable(categories.map((k, v) => MapEntry(k, freeze(v)))),
      codesByInteriorGroup:
          Map.unmodifiable(codeGroups.map((k, v) => MapEntry(k, freeze(v)))),
      categories: List.unmodifiable(categories.keys.toList()..sort(compareAtlasCategories)),
      completionPinIds: Set.unmodifiable(completion),
    );
  }
}
