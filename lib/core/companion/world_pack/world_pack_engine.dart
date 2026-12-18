import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../config/app_config.dart';
import '../../../services/schema_migration_service.dart';
import 'world_pack_models.dart';
import 'world_pack_validator.dart';

class WorldPackEngine {
  WorldPackEngine(
    SharedPreferences preferences, {
    Iterable<WorldPackData> bundledPacks = const [],
  })  : _storage = SchemaMigrationService(preferences),
        _bundled = Map.unmodifiable({
          for (final pack in bundledPacks) pack.packId: pack,
        });

  static const _validator = WorldPackValidator();
  final SchemaMigrationService _storage;
  final Map<String, WorldPackData> _bundled;
  SharedPreferences get _preferences => _storage.preferences;
  String? _cachedSource;
  Map<String, WorldPackData> _cachedPacks = const {};

  /// Read-only packs shipped as app assets.
  bool isBundled(String packId) => _bundled.containsKey(packId);

  /// Imported packs, including imported overrides of bundled ones.
  bool isInstalled(String packId) => _installed.containsKey(packId);

  /// Bundled packs first; an imported pack with the same ID overrides it.
  Map<String, WorldPackData> get _packs => {..._bundled, ..._installed};

  Map<String, WorldPackData> get _installed {
    const key = AppConfig.installedPacksPreferenceKey;
    final source = _storage.read<String>(key);
    if (_cachedSource == source) return _cachedPacks;
    final entries = _storage.readJson<List<Object?>>(key);
    final packs = <String, WorldPackData>{};
    for (final entry in entries ?? const <Object?>[]) {
      final result = _validator.validateDecoded(entry);
      final pack = result.pack;
      if (pack != null) {
        packs[pack.packId] = pack;
      } else {
        debugPrint('ATLAS 030: ${result.errors.join(' ')}');
      }
    }
    _cachedSource = source;
    _cachedPacks = Map.unmodifiable(packs);
    return _cachedPacks;
  }

  Future<bool> _writePacks(Map<String, WorldPackData> packs) =>
      _preferences.setString(
        AppConfig.installedPacksPreferenceKey,
        jsonEncode(packs.values.toList()),
      );

  List<WorldPackData> get installedPacks => List.unmodifiable(_packs.values);

  WorldPackData? get activeCustomPack {
    final id = _storage.read<String>(AppConfig.activePackPreferenceKey);
    if (id == null || id == AppConfig.builtinPackId) return null;
    return _packs[id];
  }

  String get activePackId => activeCustomPack?.packId ?? AppConfig.builtinPackId;

  /// The world that replaces a deleted active pack.
  String get fallbackPackId => _bundled.keys.firstOrNull ?? AppConfig.builtinPackId;

  static const updateNoticeDe =
      'Neue Paketversion installiert – dein Fortschritt bleibt erhalten.';

  Future<WorldPackValidationResult> installPack(Object? source) async {
    final result = _validator.validate(source);
    final pack = result.pack;
    if (pack == null) return result;
    final previous = _packs[pack.packId];
    final packs = {..._installed, pack.packId: pack};
    if (!_storage.canWrite || !await _writePacks(packs)) {
      return WorldPackValidationResult(
        errors: ['Das Weltpaket konnte nicht gespeichert werden.'],
      );
    }
    // Progress is keyed by pin ID and never rewritten by an update.
    if (previous != null && previous.revision != pack.revision) {
      return result.withWarning(updateNoticeDe);
    }
    return result;
  }

  Future<bool> switchPack(String packId) async {
    if (!_storage.canWrite ||
        (packId != AppConfig.builtinPackId && !_packs.containsKey(packId))) {
      return false;
    }
    return _preferences.setString(AppConfig.activePackPreferenceKey, packId);
  }

  Set<String> get completedPinIds {
    final pack = activeCustomPack;
    final key = AppConfig.packProgressKey(pack?.packId ?? AppConfig.builtinPackId);
    final ids = _storage.readIds(
      pack == null && !_preferences.containsKey(key)
          ? AppConfig.completedPinIdsPreferenceKey
          : key,
    );
    if (pack == null) return Set.unmodifiable(ids);
    final valid = pack.pins.map((pin) => pin.id).toSet();
    return Set.unmodifiable(ids.where(valid.contains));
  }

  Future<bool> saveCompletedPinIds(Iterable<String> pinIds) async {
    if (!_storage.canWrite) return false;
    final pack = activeCustomPack;
    final ids = pinIds.toSet();
    if (ids.any((pin) => pin.trim().isEmpty)) return false;
    final key = AppConfig.packProgressKey(pack?.packId ?? AppConfig.builtinPackId);
    if (pack != null) {
      final valid = pack.pins.map((pin) => pin.id).toSet();
      if (!valid.containsAll(ids)) return false;
      // Keep finds of pins a later pack revision dropped, so an update or a
      // rollback never silently erases progress.
      ids.addAll(_storage.readIds(key).where((id) => !valid.contains(id)));
    }
    return _preferences.setStringList(key, ids.toList()..sort());
  }

  Future<bool> deletePack(String packId) async {
    if (!_storage.canWrite || packId == AppConfig.builtinPackId) return false;
    final packs = {..._installed};
    if (packs.remove(packId) == null) return false;
    // Removing an imported override falls back to the bundled original and
    // keeps its progress.
    if (isBundled(packId)) return _writePacks(packs);
    if (activePackId == packId && !await switchPack(fallbackPackId)) {
      return false;
    }
    if (!await _writePacks(packs)) return false;
    final hunts = _storage.readJson<Map<String, Object?>>(
      AppConfig.dailyHuntPreferenceKey,
    );
    if (hunts != null && hunts.containsKey(packId)) {
      hunts.remove(packId);
      if (!await _preferences.setString(
        AppConfig.dailyHuntPreferenceKey,
        jsonEncode(hunts),
      )) {
        return false;
      }
    }
    if (!await _preferences.remove(AppConfig.packRouteKey(packId))) return false;
    if (!await _preferences.remove(AppConfig.notesKey(packId))) return false;
    if (!await _preferences.remove(AppConfig.savePlanKey(packId))) return false;
    return _preferences.remove(AppConfig.packProgressKey(packId));
  }

  String? exportPack(String packId) => _packs[packId]?.exportJson();
}
