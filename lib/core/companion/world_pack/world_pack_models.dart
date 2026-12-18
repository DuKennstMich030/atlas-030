import 'dart:convert';

import '../../../models/atlas_code.dart';
import '../../../models/atlas_pin.dart';
import '../../../models/atlas_schema.dart';
import '../companion_data.dart';

/// Schema v2 alias used by pack tooling and documentation.
typedef AtlasPack = WorldPackData;

class WorldPackManifest {
  const WorldPackManifest({
    required this.packId,
    required this.title,
    required this.author,
    required this.version,
    required this.attribution,
    required this.themeAccentHex,
    this.packChecksum,
  });

  static const schemaVersion = atlasSchemaV2;
  static const legacySchemaVersion = atlasSchemaV1;
  final String packId;
  final String title;
  final String author;
  final String version;
  final String attribution;
  final String themeAccentHex;

  /// Optional content revision of the pack author. Offline updates compare
  /// it to detect a new revision; it is excluded from [WorldPackData.checksum].
  final String? packChecksum;

  Map<String, Object> toJson() => {
        'schemaVersion': schemaVersion,
        'packId': packId,
        'title': title,
        'author': author,
        'version': version,
        'attribution': attribution,
        'themeAccentHex': themeAccentHex,
        if (packChecksum case final checksum?) 'packChecksum': checksum,
      };
}

class WorldPackData {
  WorldPackData({
    required this.manifest,
    required Iterable<String> districts,
    required Iterable<AtlasPin> pins,
    required Iterable<AtlasCode> safeCodes,
  })  : districts = List.unmodifiable(districts),
        pins = List.unmodifiable(pins),
        safeCodes = List.unmodifiable(safeCodes);

  final WorldPackManifest manifest;
  final List<String> districts;
  final List<AtlasPin> pins;
  final List<AtlasCode> safeCodes;
  String get packId => manifest.packId;

  /// Canonical schema v2 JSON.
  Map<String, Object> toJson() => {
        ...manifest.toJson(),
        'districts': districts,
        'pins': [for (final pin in pins) pin.toJson(coordinate: _coordinate)],
        'safeCodes': [for (final code in safeCodes) code.toJson()],
      };

  /// The exact v1 serialization, used to verify checksums of v1 exports.
  Map<String, Object> toLegacyJson() => {
        'schemaVersion': WorldPackManifest.legacySchemaVersion,
        'packId': packId,
        'title': manifest.title,
        'author': manifest.author,
        'version': manifest.version,
        'attribution': manifest.attribution,
        'themeAccentHex': manifest.themeAccentHex,
        'districts': districts,
        'pins': [
          for (final pin in pins)
            {
              'id': pin.id,
              'title': pin.title,
              'district': pin.district,
              'category': pin.category,
              'x': _coordinate(pin.x),
              'y': _coordinate(pin.y),
              'chapterMin': pin.chapterMin,
              'missable': pin.missable,
              'tip': pin.tip,
              'reward': pin.reward,
              if (pin.spoilerHint.isNotEmpty) 'spoilerHint': pin.spoilerHint,
              if (pin.safeCode.isNotEmpty) 'safeCode': pin.safeCode,
            },
        ],
        'safeCodes': [
          for (final code in safeCodes)
            {
              'id': code.id,
              'title': code.title,
              'district': code.district,
              'code': code.code,
              'chapterMin': code.chapterMin,
              'hint': code.hint,
            },
        ],
      };

  // Keep the endpoints identical in native and web JSON.
  static num _coordinate(double value) => value == 0 ? 0 : value == 1 ? 1 : value;

  static String _checksum(Map<String, Object> data) {
    final content = {...data}..remove('packChecksum');
    return fnv1a32(jsonEncode(content)).toRadixString(16).padLeft(8, '0');
  }

  String get checksum => _checksum(toJson());

  String get legacyChecksum => _checksum(toLegacyJson());

  /// Revision used for update detection: the author's [packChecksum] or the
  /// computed content checksum.
  String get revision => manifest.packChecksum ?? checksum;

  String exportJson({String? copyId}) {
    final data = toJson();
    if (copyId != null) data['packId'] = copyId;
    data['checksum'] = _checksum(data);
    return const JsonEncoder.withIndent('  ').convert(data);
  }
}

class WorldPackValidationResult {
  WorldPackValidationResult({
    this.pack,
    Iterable<String> errors = const [],
    Iterable<String> warnings = const [],
    this.droppedPinCount = 0,
    this.migratedFrom,
  })  : errors = List.unmodifiable(errors),
        warnings = List.unmodifiable(warnings);

  final WorldPackData? pack;
  final List<String> errors;
  final List<String> warnings;
  final int droppedPinCount;

  /// Source schema when the pack was migrated on load, e.g. `world_pack_v1`.
  final String? migratedFrom;
  bool get isValid => pack != null && errors.isEmpty;

  WorldPackValidationResult withWarning(String warning) => WorldPackValidationResult(
        pack: pack,
        errors: errors,
        warnings: [...warnings, warning],
        droppedPinCount: droppedPinCount,
        migratedFrom: migratedFrom,
      );
}
