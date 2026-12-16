import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../core/companion/companion_data.dart';

class SchemaMigrationService {
  const SchemaMigrationService(this.preferences);

  static const schemaVersion = AppConfig.storageSchemaVersion;
  final SharedPreferences preferences;

  T? read<T>(String key) {
    final value = preferences.get(key);
    return value is T ? value : null;
  }

  List<String> readIds(String key) {
    final ids = read<List<Object?>>(key);
    if (ids == null) return const [];
    return ids.whereType<String>().where((id) => id.trim().isNotEmpty).toList();
  }

  T? readJson<T>(String key) {
    final source = read<String>(key);
    if (source == null) return null;
    try {
      final Object? decoded = jsonDecode(source);
      if (decoded is T) return decoded;
      debugPrint('ATLAS 030: unexpected JSON type for $key');
    } on FormatException {
      debugPrint('ATLAS 030: invalid JSON for $key');
    }
    return null;
  }

  bool get canWrite =>
      (read<int>(AppConfig.storageSchemaVersionPreferenceKey) ?? 0) <=
      schemaVersion;

  Future<bool> migrate() async {
    if (!canWrite) return false;
    final progressKey = AppConfig.packProgressKey(AppConfig.builtinPackId);
    if (read<List<Object?>>(progressKey) == null) {
      final ids = readIds(AppConfig.completedPinIdsPreferenceKey).toSet();
      if (!await preferences.setStringList(progressKey, ids.toList())) {
        return false;
      }
    }
    if (!isPackId(preferences.get(AppConfig.activePackPreferenceKey)) &&
        !await preferences.setString(
          AppConfig.activePackPreferenceKey,
          AppConfig.builtinPackId,
        )) {
      return false;
    }
    for (final key in [
      AppConfig.installedPacksPreferenceKey,
      AppConfig.unlockedTrophiesPreferenceKey,
    ]) {
      if (readJson<List<Object?>>(key) == null &&
          !await preferences.setString(key, '[]')) {
        return false;
      }
    }
    const huntKey = AppConfig.dailyHuntPreferenceKey;
    if (readJson<Map<String, Object?>>(huntKey) == null &&
        !await preferences.setString(huntKey, '{}')) {
      return false;
    }
    const clockKey = AppConfig.clockWatermarkPreferenceKey;
    if (validEpochMs(preferences.get(clockKey)) == null &&
        !await preferences.setInt(clockKey, 0)) {
      return false;
    }
    const hudKey = AppConfig.streamerHudPreferenceKey;
    if (read<bool>(hudKey) == null && !await preferences.setBool(hudKey, false)) {
      return false;
    }

    // Commit the version last so interrupted migrations can resume.
    const versionKey = AppConfig.storageSchemaVersionPreferenceKey;
    return read<int>(versionKey) == schemaVersion ||
        await preferences.setInt(versionKey, schemaVersion);
  }
}
