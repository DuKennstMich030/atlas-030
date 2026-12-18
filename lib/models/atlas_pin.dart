import 'atlas_schema.dart';
import 'atlas_taxonomy.dart';

/// Schema v2 alias used by pack tooling and documentation.
typedef AtlasEntry = AtlasPin;

class AtlasPin {
  const AtlasPin({
    required this.id,
    required this.title,
    required this.district,
    required this.category,
    required this.x,
    required this.y,
    required this.chapterMin,
    required this.missable,
    required this.tip,
    this.reward = '',
    this.spoilerHint = '',
    this.safeCode = '',
    // Dart 3.13 private named parameter: callers pass `availabilityType:`.
    this._availabilityType,
    this.lockTrigger,
    this.interiorGroupId,
    this.reopensInChapter,
    this.codeType,
    this.countsFor100Percent = true,
    this.trophyBlocker = false,
    this.searchAliases = const [],
    this.coordLocked = false,
    this.verified = true,
    this.isSafehouse,
  });

  final String id;
  final String title;
  final String district;
  final String category;
  final double x;
  final double y;
  final int chapterMin;
  final bool missable;
  final String tip;
  final String reward;

  /// Optional vague hint shown while the spoiler shield hides the full tip.
  final String spoilerHint;

  /// Optional explicit code (v2 `code`); only revealed at the exact spoiler
  /// level. Always a string so leading zeros such as `"0104"` survive.
  final String safeCode;

  final AtlasAvailabilityType? _availabilityType;
  final AtlasLockTrigger? lockTrigger;

  /// Pins sharing this ID are inside the same building or interior.
  final String? interiorGroupId;
  final int? reopensInChapter;
  final AtlasCodeType? codeType;
  final bool countsFor100Percent;
  final bool trophyBlocker;

  /// German PS5 and English original names used by the search.
  final List<String> searchAliases;

  /// Coordinates belong to the verified baseline and must not be moved.
  final bool coordLocked;

  /// `false` for unconfirmed community entries; they never count for 100 %.
  final bool verified;

  /// Explicit `isSafehouse` flag; `null` when the pack does not set it.
  /// See `atlasIsSafehousePin` for the strict `Unterschlupf` allowlist.
  final bool? isSafehouse;

  /// v2 `code`; identical to [safeCode].
  String get code => safeCode;

  /// Falls back deterministically to the legacy `missable` flag.
  AtlasAvailabilityType get availabilityType =>
      _availabilityType ?? AtlasAvailabilityType.fromLegacyMissable(missable);

  bool get countsTowardsCompletion => verified && countsFor100Percent;

  String get categoryLabel => atlasCategoryLabel(subtype);

  /// Unified taxonomy key. v1 packs may encode a more specific type in the
  /// reward prefix.
  String get subtype {
    final prefix = reward.split(RegExp(r'\s+[·/]')).first.trim().toLowerCase();
    return switch (prefix) {
      'fahrzeug' => 'vehicle',
      'waffe' => 'weapon',
      'charakter' => 'character',
      'fraktion' => 'faction',
      'geheimnis' || 'easter egg' => 'secret',
      'tierwelt' => 'wildlife',
      'radio' => 'radio',
      'fremde & freaks' => 'stranger',
      'sammelkarte' => 'trading_card',
      _ => atlasCanonicalCategory(category),
    };
  }

  String get taxonomyKey => subtype;

  String get section => atlasCategoryLabel(subtype);

  factory AtlasPin.fromJson(Map<String, Object?> json) {
    final missable = json['missable'];
    final availabilityRaw = json['availabilityType'];
    final availability = AtlasAvailabilityType.fromJson(availabilityRaw);
    if (availabilityRaw != null && availability == null) {
      throw const FormatException('Pin "availabilityType" is unknown.');
    }
    if (missable != null && missable is! bool) {
      throw const FormatException('Pin "missable" must be a boolean.');
    }
    if (missable == null && availability == null) {
      throw const FormatException('Pin needs "missable" or "availabilityType".');
    }
    final fields = AtlasPinV2Fields.parse(json);
    return AtlasPin(
      id: _string(json, 'id'),
      title: _string(json, 'title'),
      district: _string(json, 'district'),
      category: _string(json, 'category'),
      x: _number(json, 'x'),
      y: _number(json, 'y'),
      chapterMin: _integer(json, 'chapterMin'),
      missable: missable as bool? ?? availability!.isMissable,
      tip: _string(json, 'tip'),
      reward: json.containsKey('reward') ? _string(json, 'reward') : '',
      spoilerHint: _optional(json, 'spoilerHint'),
      safeCode: fields.code,
      availabilityType: availability,
      lockTrigger: fields.lockTrigger,
      interiorGroupId: fields.interiorGroupId,
      reopensInChapter: fields.reopensInChapter,
      codeType: fields.codeType,
      countsFor100Percent: fields.countsFor100Percent,
      trophyBlocker: fields.trophyBlocker,
      searchAliases: fields.searchAliases,
      coordLocked: fields.coordLocked,
      verified: fields.verified,
      isSafehouse: fields.isSafehouse,
    );
  }

  /// Canonical v2 JSON. Optional fields stay absent when unset.
  Map<String, Object> toJson({required num Function(double) coordinate}) => {
        'id': id,
        'title': title,
        'district': district,
        'category': category,
        'x': coordinate(x),
        'y': coordinate(y),
        'chapterMin': chapterMin,
        'missable': missable,
        'tip': tip,
        'reward': reward,
        if (spoilerHint.isNotEmpty) 'spoilerHint': spoilerHint,
        if (safeCode.isNotEmpty) 'code': safeCode,
        if (codeType case final type?) 'codeType': type.json,
        'availabilityType': availabilityType.json,
        if (lockTrigger case final trigger?) 'lockTrigger': trigger.json,
        if (interiorGroupId case final group?) 'interiorGroupId': group,
        if (reopensInChapter case final chapter?) 'reopensInChapter': chapter,
        if (!countsFor100Percent) 'countsFor100Percent': false,
        if (trophyBlocker) 'trophyBlocker': true,
        if (searchAliases.isNotEmpty) 'searchAliases': searchAliases,
        if (coordLocked) 'coord_locked': true,
        if (!verified) 'verified': false,
        if (isSafehouse case final flag?) 'isSafehouse': flag,
      };

  static String _optional(Map<String, Object?> json, String key) {
    final value = json[key];
    return value is String ? value.trim() : '';
  }

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Pin "$key" must be a non-empty string.');
    }

    return value;
  }

  static double _number(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! num || !value.isFinite || value < 0 || value > 1) {
      throw FormatException('Pin "$key" must be a normalized number from 0 to 1.');
    }
    return value.toDouble();
  }

  static int _integer(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Pin "$key" must be an integer from 1 to 5.');
    }
    return value;
  }
}

/// The optional v2 pin fields with their lossless v1 defaults.
class AtlasPinV2Fields {
  const AtlasPinV2Fields({
    this.code = '',
    this.codeType,
    this.lockTrigger,
    this.interiorGroupId,
    this.reopensInChapter,
    this.countsFor100Percent = true,
    this.trophyBlocker = false,
    this.searchAliases = const [],
    this.coordLocked = false,
    this.verified = true,
    this.isSafehouse,
  });

  final String code;
  final AtlasCodeType? codeType;
  final AtlasLockTrigger? lockTrigger;
  final String? interiorGroupId;
  final int? reopensInChapter;
  final bool countsFor100Percent;
  final bool trophyBlocker;
  final List<String> searchAliases;
  final bool coordLocked;
  final bool verified;
  final bool? isSafehouse;

  static const maxAliases = 12;

  /// Parses the v2 fields and throws a [FormatException] on wrong types or
  /// contradicting availability data. `code` must be a JSON string; numbers
  /// are rejected because they would drop leading zeros.
  static AtlasPinV2Fields parse(Map<String, Object?> json) {
    final code = json['code'] ?? json['safeCode'];
    if (code != null && code is! String) {
      throw const FormatException('Pin "code" must be a string.');
    }
    final codeTypeRaw = json['codeType'];
    final codeType = AtlasCodeType.fromJson(codeTypeRaw);
    if (codeTypeRaw != null && codeType == null) {
      throw const FormatException('Pin "codeType" is unknown.');
    }
    final triggerRaw = json['lockTrigger'];
    final trigger = AtlasLockTrigger.fromJson(triggerRaw);
    if (triggerRaw != null && trigger == null) {
      throw const FormatException('Pin "lockTrigger" is unknown.');
    }
    final group = json['interiorGroupId'];
    if (group != null && (group is! String || group.trim().isEmpty)) {
      throw const FormatException('Pin "interiorGroupId" must be a string.');
    }
    final reopens = json['reopensInChapter'];
    if (reopens != null && reopens is! int) {
      throw const FormatException('Pin "reopensInChapter" must be an integer.');
    }
    final aliases = json['searchAliases'];
    if (aliases != null &&
        (aliases is! List || aliases.any((alias) => alias is! String))) {
      throw const FormatException('Pin "searchAliases" must be a string list.');
    }
    final missable = json['missable'];
    final availability = AtlasAvailabilityType.fromJson(json['availabilityType']) ??
        AtlasAvailabilityType.fromLegacyMissable(missable == true);
    final conflict = atlasAvailabilityConflict(
      availability,
      trigger,
      reopensInChapter: reopens as int?,
    );
    if (conflict != null) throw FormatException(conflict);
    return AtlasPinV2Fields(
      code: (code as String? ?? '').trim(),
      codeType: codeType,
      lockTrigger: trigger,
      interiorGroupId: (group as String?)?.trim(),
      reopensInChapter: reopens,
      countsFor100Percent: _flag(json, 'countsFor100Percent', true),
      trophyBlocker: _flag(json, 'trophyBlocker', false),
      searchAliases: List.unmodifiable({
        for (final alias in (aliases as List?)?.cast<String>() ?? const <String>[])
          if (alias.trim().isNotEmpty) alias.trim(),
      }.take(maxAliases)),
      coordLocked: _flag(json, 'coord_locked', _flag(json, 'coordLocked', false)),
      verified: _flag(json, 'verified', true),
      isSafehouse: json['isSafehouse'] == null
          ? null
          : _flag(json, 'isSafehouse', false),
    );
  }

  static bool _flag(Map<String, Object?> json, String key, bool fallback) {
    final value = json[key];
    if (value == null) return fallback;
    if (value is! bool) throw FormatException('Pin "$key" must be a boolean.');
    return value;
  }
}

String atlasPinCategoryLabel(String category) => atlasCategoryLabel(category);
