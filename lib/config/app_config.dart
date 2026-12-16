class AppConfig {
  const AppConfig._();

  static const appName = 'ATLAS 030';
  static const appSubtitle = 'Taktischer Open-World-Begleiter';
  static const appVersion = '1.0.0';
  static const storageSchemaVersion = 1;
  static const maxRouteStops = 5;
  static const legalContactName = '[PLATZHALTER]';
  static const legalContactEmail = '[PLATZHALTER]';
  static const legalImprint = '[PLATZHALTER]';
  static const legalPrivacyPolicy = '[PLATZHALTER]';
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
}
