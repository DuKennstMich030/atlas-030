import 'dart:convert';

import '../../../models/atlas_code.dart';
import '../../../models/atlas_pin.dart';
import '../companion_data.dart';

class WorldPackManifest {
  const WorldPackManifest({
    required this.packId,
    required this.title,
    required this.author,
    required this.version,
    required this.attribution,
    required this.themeAccentHex,
  });

  static const schemaVersion = 'world_pack_v1';
  final String packId;
  final String title;
  final String author;
  final String version;
  final String attribution;
  final String themeAccentHex;

  Map<String, Object> toJson() => {
        'schemaVersion': schemaVersion,
        'packId': packId,
        'title': title,
        'author': author,
        'version': version,
        'attribution': attribution,
        'themeAccentHex': themeAccentHex,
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

  Map<String, Object> toJson() => {
        ...manifest.toJson(),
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
              // Optional fields stay absent so older checksums still match.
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

  static String _checksum(Map<String, Object> data) =>
      fnv1a32(jsonEncode(data)).toRadixString(16).padLeft(8, '0');

  String get checksum => _checksum(toJson());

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
  })  : errors = List.unmodifiable(errors),
        warnings = List.unmodifiable(warnings);

  final WorldPackData? pack;
  final List<String> errors;
  final List<String> warnings;
  final int droppedPinCount;
  bool get isValid => pack != null && errors.isEmpty;
}
