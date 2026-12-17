class AppConfig {
  const AppConfig._();

  static const appName = 'ATLAS 030';
  static const appSubtitle = 'Taktischer Open-World-Begleiter';
  static const appVersion = '1.0.0';
  static const storageSchemaVersion = 9;
  static const maxRouteStops = 5;
  static const legalContactName = 'DuKennstMich030 (privates Fan-Projekt)';
  static const legalContactEmail =
      'über GitHub: github.com/DuKennstMich030/atlas-030/issues';
  static const legalImprint =
      'Nicht-kommerzielles Fan-Projekt ohne Verbindung zu Rockstar Games oder '
      'Take-Two Interactive. Alle Marken gehören ihren jeweiligen Inhabern';
  static const legalPrivacyPolicy =
      'ATLAS 030 arbeitet vollständig offline. Fortschritt, Routen und '
      'Weltpakete bleiben lokal auf diesem Gerät; es gibt kein Konto, keine '
      'Telemetrie und keine Weitergabe an Dritte';
  static const telemetryEnabled = false;
  static const backupVersion = 1;
  static const mapWidthKm = 14.0;
  static const mapHeightKm = 14.0;

  static const chaptersCatalogAsset = 'assets/data/chapters.json';
  static const pinsCatalogAsset = 'assets/data/pins.json';
  static const codesCatalogAsset = 'assets/data/codes.json';
  static const vehiclesCatalogAsset = 'assets/data/vehicles.json';
  static const gearCatalogAsset = 'assets/data/gear.json';
  static const safehousesCatalogAsset = 'assets/data/safehouses.json';
  static const contractsCatalogAsset = 'assets/data/contracts.json';
  static const charactersCatalogAsset = 'assets/data/characters.json';
  static const worldCatalogAsset = 'assets/data/codex_world.json';
  static const trophiesCatalogAsset = 'assets/data/trophies.json';
  static const collectiblesCatalogAsset = 'assets/data/collectible_sets.json';
  static const guideCatalogAsset = 'assets/data/guide.json';

  static const worldMapArtworkAsset = 'assets/images/world_map_hd.jpg';

  /// World packs shipped with the app. They are trusted, read-only and skip
  /// the import checksum; the first one is the default world on a new start.
  static const bundledWorldPackAssets = ['assets/data/leonida_pack.json'];
  static const defaultWorldPackId = 'leonida_vice_city_v1';
  static const launcherHeroArtworkAssets = <String, String>{
    'Küsten-Sonnenuntergang': 'assets/images/heroes/launcher_sunset.webp',
    'Neon-Hafen bei Nacht': 'assets/images/heroes/launcher_night.webp',
    'Keys-Lagune': 'assets/images/heroes/launcher_lagoon.webp',
    'Kalaga-Sturm': 'assets/images/heroes/launcher_storm.webp',
  };
  static String launcherHeroArtworkAsset(String theme) =>
      launcherHeroArtworkAssets[theme] ??
      launcherHeroArtworkAssets.values.first;
  static String districtArtworkAsset(String districtId) =>
      'assets/images/districts/$districtId.webp';
  static String arsenalArtworkAsset(String assetKey) =>
      'assets/images/arsenal/$assetKey.webp';

  static const completedPinIdsPreferenceKey = 'atlas.completed_pin_ids';
  static const completedContractIdsPreferenceKey =
      'atlas.completed_contract_ids';
  static const activeChapterPreferenceKey = 'atlas.active_chapter';
  static const activeCompanionNamePreferenceKey = 'atlas.active_companion_name';
  static const movingScenesPreferenceKey = 'atlas.moving_scenes';
  static const activeVehiclePreferenceKey = 'atlas.active_vehicle_id';
  static const activeSafehousePreferenceKey = 'atlas.active_safehouse_id';
  static const routePinIdsPreferenceKey = 'atlas.route_pin_ids';
  static const storageSchemaVersionPreferenceKey = 'atlas.schema_version';
  static const playerNamePreferenceKey = 'atlas.player_name';
  static const worldThemePreferenceKey = 'atlas.world_theme';
  static const weatherEffectPreferenceKey = 'atlas.weather_effect';
  static const avatarEmblemPreferenceKey = 'atlas.avatar_emblem';
  static const sessionEndEpochMsPreferenceKey = 'atlas.session_end_epoch_ms';
  static const activeCompanionIdPreferenceKey = 'atlas.active_companion_id';
  static const completedTrophyIdsPreferenceKey = 'atlas.completed_trophy_ids';
  static const collectibleCountsPreferenceKey = 'atlas.collectible_counts';
  static const scannedWildlifeIdsPreferenceKey = 'atlas.scanned_wildlife_ids';
  static const spoilerShieldPreferenceKey = 'atlas.spoiler_shield';
  static const mapSpoilerLevelPreferenceKey = 'atlas_map_spoiler_level';
  static const bundledDefaultAppliedKey = 'atlas_bundled_default_applied';
  static const builtinPackId = 'builtin_atlas_030';
  static const activePackPreferenceKey = 'atlas_active_pack_id';
  static const installedPacksPreferenceKey = 'atlas_installed_packs_json';
  static const dailyHuntPreferenceKey = 'atlas_daily_hunt_state_json';
  static const unlockedTrophiesPreferenceKey = 'atlas_unlocked_trophies_json';
  static const clockWatermarkPreferenceKey = 'atlas_clock_watermark_ms';
  static const streamerHudPreferenceKey = 'atlas_streamer_hud_enabled';
  static const streamerCropGuidesPreferenceKey = 'atlas_streamer_crop_guides';
  static const completedRoutesPreferenceKey = 'atlas_completed_routes_count';
  static const onboardingCompletedKey = 'atlas_onboarding_completed';

  static String packProgressKey(String packId) => 'atlas_pack_progress__$packId';
  static String packRouteKey(String packId) => packId == builtinPackId
      ? routePinIdsPreferenceKey
      : '${routePinIdsPreferenceKey}__$packId';
}
