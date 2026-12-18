class AppConfig {
  const AppConfig._();

  static const appName = 'ATLAS 030';
  static const appSubtitle = 'INTERACTIVE MAP & COMPANION · BY MONTANA 030';
  static const creatorHandle = '@montana030dev';
  static const creator = 'Montana361 · DuKennstMich030 ($creatorHandle)';
  static const creatorLinks = {
    'TikTok': 'https://www.tiktok.com/$creatorHandle',
    'Instagram': 'https://www.instagram.com/montana030dev/',
    'Facebook': 'https://www.facebook.com/montana030dev',
    'Twitch': 'https://www.twitch.tv/montana030dev',
    'YouTube': 'https://www.youtube.com/$creatorHandle',
    'Linktree': 'https://linktr.ee/montana030dev',
  };
  static const appVersion = '1.0.0';
  static const storageSchemaVersion = 9;
  static const maxRouteStops = 5;
  static const legalContactEmail = 'montana030.dev@web.de';
  static const legalImprint =
      'ATLAS 030 ist ein nicht-kommerzielles Community-Fanprojekt von '
      '$creatorHandle. Es gibt keine Werbung, keine Käufe und kein Konto.';
  static const legalDisclaimer =
      'Unabhängiges Fanprojekt – nicht verbunden mit, unterstützt oder '
      'genehmigt von Rockstar Games oder Take-Two Interactive. Alle '
      'genannten Marken gehören ihren jeweiligen Inhabern.';
  static const legalPrivacyPolicy =
      'ATLAS 030 arbeitet vollständig offline. Fortschritt, Routen und '
      'Weltpakete bleiben lokal auf diesem Gerät; es gibt kein Konto, keine '
      'Telemetrie und keine Weitergabe an Dritte';
  static const telemetryEnabled = false;
  static const backupVersion = 1;
  static const mapWidthKm = 14.0;
  static const mapHeightKm = 14.0;

  static const worldMapArtworkAsset = 'assets/images/world_map_hd.jpg';

  /// World packs shipped with the app. They are trusted, read-only and skip
  /// the import checksum; the first one is the default world on a new start.
  static const bundledWorldPackAssets = ['assets/data/leonida_pack.json'];
  static const heroArtwork = 'assets/images/heroes/home_bg_2027.jpg';

  /// 2027 key art behind the Codex header, onboarding and 9:16 share cards.
  /// A missing file falls back to [heroArtwork] and then to a gradient.
  static const heroArtwork2027 = 'assets/images/home_bg_2027_v2.jpg';

  /// Hero artwork candidates, newest first.
  static const heroArtworkChain = [heroArtwork2027, heroArtwork];

  /// Launcher icon source for `flutter_launcher_icons` (Android, iOS, web).
  /// `tool/check_brand_assets.py` verifies the PNG header before CI runs it.
  static const appIcon2027 = 'assets/images/app_icon_2027.png';

  /// Adaptive foreground: [appIcon2027] inside the 66 dp safe zone.
  static const appIconAdaptiveForeground =
      'assets/images/icon/app_icon_2027_foreground.png';
  static const appIconFallback = 'assets/images/icon/app_icon_1024.png';

  /// Pitch-obsidian behind the adaptive launcher icon and the web manifest.
  static const brandBackgroundHex = '#070609';

  /// Creator Card monogram; a vector emblem replaces it when missing.
  static const creatorMonogram2027 = 'assets/images/creator_m_2027.png';
  static String notesKey(String packId) => 'atlas_notes__$packId';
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

  /// 15-slot save plan and trading card sets of a pack.
  static String savePlanKey(String packId) => 'atlas_save_plan__$packId';
  static String packRouteKey(String packId) => packId == builtinPackId
      ? routePinIdsPreferenceKey
      : '${routePinIdsPreferenceKey}__$packId';
}
