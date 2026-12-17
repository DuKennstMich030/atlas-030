import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../core/companion/companion_data.dart';
import '../core/companion/world_pack/world_pack_models.dart';
import '../core/companion/world_pack/world_pack_validator.dart';
import 'schema_migration_service.dart';

/// Startup cleanup for stale `SharedPreferences` entries.
///
/// Every stored pin reference is keyed strictly as `packId:itemId`: entries
/// of unknown packs or pins are dropped and duplicates collapse to one.
class DataSanitizer {
  DataSanitizer(this.preferences) : _storage = SchemaMigrationService(preferences);

  static const _validator = WorldPackValidator();
  static const legacyWorldThemes = {
    'Korallenbucht-Lagune': 'Keys-Lagune',
    'Südkap-Sturm': 'Kalaga-Sturm',
  };
  static const _progressPrefix = 'atlas_pack_progress__';
  static const _routePrefix = '${AppConfig.routePinIdsPreferenceKey}__';

  final SharedPreferences preferences;
  final SchemaMigrationService _storage;

  /// Runs before the schema migration. Picks [defaultPackId] for a new
  /// install, and once for an older install that still sits on the
  /// automatically assigned legacy world.
  Future<void> applyBundledDefault(String? defaultPackId) async {
    if (defaultPackId == null ||
        !_storage.canWrite ||
        preferences.containsKey(AppConfig.bundledDefaultAppliedKey)) {
      return;
    }
    final active = preferences.get(AppConfig.activePackPreferenceKey);
    final legacyAutoDefault = active == AppConfig.builtinPackId &&
        preferences.containsKey(AppConfig.storageSchemaVersionPreferenceKey);
    if (!isPackId(active) || legacyAutoDefault) {
      await preferences.setString(AppConfig.activePackPreferenceKey, defaultPackId);
    }
    await preferences.setBool(AppConfig.bundledDefaultAppliedKey, true);
  }

  /// Runs after the schema migration. [knownPinIds] lists the pins of the
  /// built-in and bundled worlds; imported packs are read from storage.
  /// Data of [protectedPackIds] (configured bundled packs) is never removed,
  /// even if their asset failed to load; it is only deduplicated then.
  /// Returns the number of rewritten or removed keys.
  Future<int> sanitize({
    required Map<String, Set<String>> knownPinIds,
    Set<String> protectedPackIds = const {},
  }) async {
    if (!_storage.canWrite) return 0;
    var changes = 0;
    final known = {...knownPinIds};
    bool keep(String packId) =>
        known.containsKey(packId) || protectedPackIds.contains(packId);

    final rawPacks = _storage.readJson<List<Object?>>(
      AppConfig.installedPacksPreferenceKey,
    );
    if (rawPacks != null) {
      final installed = <String, WorldPackData>{};
      for (final entry in rawPacks) {
        final pack = _validator.validateDecoded(entry).pack;
        if (pack != null) installed[pack.packId] = pack;
      }
      for (final pack in installed.values) {
        known[pack.packId] = {...?known[pack.packId], ...pack.pins.map((pin) => pin.id)};
      }
      if (installed.length != rawPacks.length) {
        await preferences.setString(
          AppConfig.installedPacksPreferenceKey,
          jsonEncode(installed.values.toList()),
        );
        changes++;
      }
    }

    final active = preferences.get(AppConfig.activePackPreferenceKey);
    if (active is String && !keep(active)) {
      await preferences.setString(
        AppConfig.activePackPreferenceKey,
        known.containsKey(AppConfig.defaultWorldPackId)
            ? AppConfig.defaultWorldPackId
            : AppConfig.builtinPackId,
      );
      changes++;
    }

    for (final key in preferences.getKeys().toList()) {
      final packId = switch (key) {
        AppConfig.completedPinIdsPreferenceKey ||
        AppConfig.routePinIdsPreferenceKey =>
          AppConfig.builtinPackId,
        _ when key.startsWith(_progressPrefix) =>
          key.substring(_progressPrefix.length),
        _ when key.startsWith(_routePrefix) => key.substring(_routePrefix.length),
        _ => null,
      };
      if (packId == null) continue;
      if (!keep(packId)) {
        await preferences.remove(key);
        changes++;
        continue;
      }
      final stored = preferences.get(key);
      final ids = stored is List ? stored.whereType<String>().toList() : null;
      final cleaned = ids == null ? null : dedupePackItems(packId, ids, known[packId]);
      if (cleaned == null) {
        await preferences.remove(key);
        changes++;
      } else if (cleaned.length != (stored as List).length) {
        await preferences.setStringList(key, cleaned);
        changes++;
      }
    }

    final hunts = _storage.readJson<Map<String, Object?>>(
      AppConfig.dailyHuntPreferenceKey,
    );
    if (hunts != null && hunts.keys.any((id) => !keep(id))) {
      hunts.removeWhere((id, _) => !keep(id));
      await preferences.setString(AppConfig.dailyHuntPreferenceKey, jsonEncode(hunts));
      changes++;
    }

    final theme = legacyWorldThemes[preferences.get(AppConfig.worldThemePreferenceKey)];
    if (theme != null) {
      await preferences.setString(AppConfig.worldThemePreferenceKey, theme);
      changes++;
    }
    return changes;
  }

  /// Keeps the first occurrence of every `packId:itemId` whose item exists;
  /// without [validItemIds] every non-empty item is kept.
  static List<String> dedupePackItems(
    String packId,
    Iterable<String> itemIds,
    Set<String>? validItemIds,
  ) {
    final seen = <String>{};
    return [
      for (final id in itemIds)
        if (id.trim().isNotEmpty &&
            (validItemIds?.contains(id) ?? true) &&
            seen.add('$packId:$id'))
          id,
    ];
  }
}
