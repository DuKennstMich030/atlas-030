/// Schema v2 vocabulary shared by world packs, pins and code entries.
///
/// Every enum has a stable snake_case JSON value and a German player-facing
/// label. Raw enum names never reach the UI.
library;

const atlasSchemaV1 = 'world_pack_v1';
const atlasSchemaV2 = 'world_pack_v2';
const atlasSupportedSchemas = {atlasSchemaV1, atlasSchemaV2};

/// How long a place or item stays obtainable.
enum AtlasAvailabilityType {
  alwaysOpen('always_open', 'Jederzeit erreichbar'),
  oneTimeInterior('one_time_interior', 'Einmaliger Innenraum'),
  chapterLimited('chapter_limited', 'Kapitel-Sperre'),
  temporarilyLocked('temporarily_locked', 'Vorübergehend gesperrt'),
  decisionLocked('decision_locked', 'Hängt von deiner Entscheidung ab'),
  timeWeatherLocked('time_weather_locked', 'Nur zu bestimmter Uhrzeit/Wetter');

  const AtlasAvailabilityType(this.json, this.labelDe);

  final String json;
  final String labelDe;

  /// Can be lost for the rest of the playthrough.
  bool get isMissable =>
      this == oneTimeInterior || this == chapterLimited || this == decisionLocked;

  /// Shown by the „Jetzt noch holen“ quick filter.
  bool get isNowOrNever => this == oneTimeInterior || this == chapterLimited;

  static AtlasAvailabilityType? fromJson(Object? value) =>
      _byJson(values, value, (item) => item.json);

  /// Deterministic v1 mapping of the legacy `missable` flag.
  static AtlasAvailabilityType fromLegacyMissable(bool missable) =>
      missable ? chapterLimited : alwaysOpen;
}

/// Event that closes access to an entry.
enum AtlasLockTrigger {
  onExit('on_exit', 'Sperrt beim Verlassen'),
  onCutoffStart('on_cutoff_start', 'Sperrt mit Beginn der Kapitel-Sperre'),
  onCutoffComplete('on_cutoff_complete', 'Sperrt nach Abschluss des Kapitels'),
  onChoice('on_choice', 'Sperrt durch eine Story-Entscheidung');

  const AtlasLockTrigger(this.json, this.labelDe);

  final String json;
  final String labelDe;

  static AtlasLockTrigger? fromJson(Object? value) =>
      _byJson(values, value, (item) => item.json);

  /// Deterministic v1 mapping of the legacy `missable` flag.
  static AtlasLockTrigger? fromLegacyMissable(bool missable) =>
      missable ? onCutoffComplete : null;
}

/// How a code is obtained in game.
enum AtlasCodeType {
  static('static', 'Fester Code'),
  firstMissionOnly('first_mission_only', 'Nur beim ersten Auftrag'),
  randomized('randomized', 'Wechselnder Code'),
  clueDerived('clue_derived', 'Aus Hinweis vor Ort');

  const AtlasCodeType(this.json, this.labelDe);

  final String json;
  final String labelDe;

  static AtlasCodeType? fromJson(Object? value) =>
      _byJson(values, value, (item) => item.json);
}

T? _byJson<T>(List<T> values, Object? value, String Function(T) json) {
  if (value is! String) return null;
  for (final item in values) {
    if (json(item) == value) return item;
  }
  return null;
}

/// Returns a German error when [type] and [trigger] contradict each other.
String? atlasAvailabilityConflict(
  AtlasAvailabilityType type,
  AtlasLockTrigger? trigger, {
  int? reopensInChapter,
}) {
  if (type == AtlasAvailabilityType.alwaysOpen && trigger != null) {
    return 'Ein jederzeit erreichbarer Ort darf keinen Sperr-Auslöser haben.';
  }
  if (reopensInChapter != null && (reopensInChapter < 1 || reopensInChapter > 5)) {
    return 'Die Wiederöffnung muss in Kapitel 1 bis 5 liegen.';
  }
  return null;
}

/// Story-Shield reopen rule: the exact chapter is only named once the player
/// has reached it, everything later stays spoiler-free.
String? atlasReopenLabel(int? reopensInChapter, int activeShieldChapter) {
  if (reopensInChapter == null) return null;
  return reopensInChapter <= activeShieldChapter
      ? 'Ab Kap. $reopensInChapter wieder zugänglich'
      : 'Später im Spiel wieder zugänglich';
}
