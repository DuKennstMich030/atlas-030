import '../../../models/atlas_schema.dart';

/// Deterministic, lossless `world_pack_v1` → `world_pack_v2` migration.
///
/// Every v1 field is kept unchanged (IDs, coordinates and codes as strings);
/// the v2 fields are derived only from the legacy `missable` flag and
/// `chapterMin`. Running it twice yields the same result.
class WorldPackMigrator {
  const WorldPackMigrator();

  /// Returns a migrated copy of [data], or [data] itself when it already is
  /// v2. Unknown schemas are returned unchanged for the validator to reject.
  Map<String, Object?> migrate(Map<String, Object?> data) {
    if (data['schemaVersion'] != atlasSchemaV1) return data;
    final pins = data['pins'];
    final codes = data['safeCodes'];
    return {
      ...data,
      'schemaVersion': atlasSchemaV2,
      if (pins is List)
        'pins': [
          for (final pin in pins)
            pin is Map<String, Object?> ? migratePin(pin) : pin,
        ],
      if (codes is List) 'safeCodes': List<Object?>.of(codes),
    };
  }

  /// v1 pin → v2 pin. `missable: true` becomes a chapter-limited entry that
  /// locks after its chapter; everything else stays always open.
  Map<String, Object?> migratePin(Map<String, Object?> pin) {
    final missable = pin['missable'] == true;
    final legacyCode = pin['safeCode'];
    final migrated = <String, Object?>{
      for (final entry in pin.entries)
        if (entry.key != 'safeCode') entry.key: entry.value,
      'missable': missable,
      'chapterMin': pin['chapterMin'] ?? 1,
    };
    migrated['availabilityType'] ??=
        AtlasAvailabilityType.fromLegacyMissable(missable).json;
    if (!migrated.containsKey('lockTrigger')) {
      final trigger = AtlasLockTrigger.fromLegacyMissable(missable);
      if (trigger != null) migrated['lockTrigger'] = trigger.json;
    }
    if (legacyCode is String && legacyCode.trim().isNotEmpty) {
      migrated['code'] ??= legacyCode;
      migrated['codeType'] ??= AtlasCodeType.static.json;
    } else if (legacyCode != null && !migrated.containsKey('code')) {
      // Keep wrong types visible so validation rejects them.
      migrated['code'] = legacyCode;
    }
    migrated['countsFor100Percent'] ??= true;
    migrated['trophyBlocker'] ??= false;
    migrated['searchAliases'] ??= const <String>[];
    migrated['coord_locked'] ??= true;
    return migrated;
  }
}
