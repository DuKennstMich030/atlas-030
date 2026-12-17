import 'dart:convert';

import '../../../config/app_config.dart';
import '../../../models/atlas_code.dart';
import '../../../models/atlas_pin.dart';
import '../companion_data.dart';
import 'world_pack_models.dart';

class WorldPackValidator {
  const WorldPackValidator();

  static const maxBytes = 5 * 1024 * 1024;
  static final _controls = RegExp(r'[\x00-\x1f\x7f-\x9f]');
  static final _accent = RegExp(r'^#[0-9a-fA-F]{6}$');

  /// Validates JSON text. Bundled app assets pass [trusted] so their
  /// checksum is recomputed instead of compared; imports are always checked.
  WorldPackValidationResult validate(Object? source, {bool trusted = false}) {
    if (source is! String) {
      return _error('Das Weltpaket muss als JSON-Text vorliegen.');
    }
    if (source.length > maxBytes || utf8.encode(source).length > maxBytes) {
      return _error('Das Weltpaket darf höchstens 5 MiB groß sein.');
    }
    try {
      return validateDecoded(jsonDecode(source), trusted: trusted);
    } on FormatException {
      return _error('Das Weltpaket enthält ungültiges JSON.');
    }
  }

  WorldPackValidationResult validateDecoded(Object? data, {bool trusted = false}) {
    if (data is! Map<String, Object?> ||
        data['schemaVersion'] != WorldPackManifest.schemaVersion) {
      return _error('Das Format des Weltpakets wird nicht unterstützt.');
    }
    final packId = data['packId'];
    if (packId is! String || !isPackId(packId)) {
      return _error('Die Paket-ID muss 3 bis 48 Zeichen lang sein und darf '
          'nur a–z, Ziffern, Bindestriche und Unterstriche enthalten.');
    }
    if (packId == AppConfig.builtinPackId) {
      return _error('Die Standardwelt kann nicht überschrieben werden.');
    }
    final manifest = WorldPackManifest(
      packId: packId,
      title: _text(data['title']),
      author: _text(data['author']),
      version: _text(data['version'], 32),
      attribution: _text(data['attribution'], 512),
      themeAccentHex: _text(data['themeAccentHex'] ?? '#42D3C5'),
    );
    if (manifest.title.isEmpty ||
        manifest.author.isEmpty ||
        manifest.version.isEmpty ||
        !_accent.hasMatch(manifest.themeAccentHex)) {
      return _error('Prüfe Titel, Urheber, Version und Akzentfarbe des Pakets.');
    }
    final rawDistricts = data['districts'];
    final rawPins = data['pins'];
    final rawCodes = data['safeCodes'] ?? const [];
    if (rawDistricts is! List || rawPins is! List || rawCodes is! List) {
      return _error('Bezirke, Orte und Tresorcodes müssen Listen sein.');
    }
    final districts = rawDistricts.map((value) => _text(value, 80)).toSet();
    if (districts.isEmpty ||
        districts.contains('') ||
        districts.length != rawDistricts.length) {
      return _error('Jeder Bezirk braucht einen eindeutigen Namen.');
    }

    final pins = <AtlasPin>[];
    final ids = <String>{};
    for (final entry in rawPins) {
      if (entry is! Map<String, Object?>) continue;
      final id = _text(entry['id'], 80);
      if (id.isEmpty) continue;
      if (!ids.add(id)) return _error('Die Orts-ID „$id“ kommt mehrfach vor.');
      final x = _coordinate(entry['x']);
      final y = _coordinate(entry['y']);
      final title = _text(entry['title']);
      final district = _text(entry['district'], 80);
      final category = _text(entry['category'], 64);
      final chapter = entry['chapterMin'] ?? 1;
      if (x == null ||
          y == null ||
          title.isEmpty ||
          !districts.contains(district) ||
          category.isEmpty ||
          chapter is! int ||
          chapter < 1 ||
          chapter > 5) {
        continue;
      }
      pins.add(AtlasPin(
        id: id,
        title: title,
        district: district,
        category: category,
        x: x,
        y: y,
        chapterMin: chapter,
        missable: entry['missable'] == true,
        tip: _text(entry['tip'], 512),
        reward: _text(entry['reward'], 256),
        spoilerHint: _text(entry['spoilerHint'], 512),
        safeCode: _text(entry['safeCode'], 64),
      ));
    }
    final dropped = rawPins.length - pins.length;
    final warnings = [
      if (dropped > 0)
        'Einige Orte haben ungültige Angaben oder Koordinaten.',
    ];
    if (pins.isEmpty) {
      return WorldPackValidationResult(
        errors: ['Das Weltpaket enthält keinen gültigen Ort.'],
        warnings: warnings,
        droppedPinCount: dropped,
      );
    }

    final codes = <AtlasCode>[];
    final codeIds = <String>{};
    for (final entry in rawCodes) {
      if (entry is! Map<String, Object?>) {
        return _error('Ein Tresorcode ist fehlerhaft.');
      }
      final id = _text(entry['id'], 80);
      final title = _text(entry['title']);
      final code = _text(entry['code'], 64);
      final district = _text(entry['district'], 80);
      final chapter = entry['chapterMin'] ?? 1;
      if (id.isEmpty ||
          !codeIds.add(id) ||
          title.isEmpty ||
          code.isEmpty ||
          !districts.contains(district) ||
          chapter is! int ||
          chapter < 1 ||
          chapter > 5) {
        return _error('Ein Tresorcode ist ungültig oder doppelt vergeben.');
      }
      codes.add(AtlasCode(
        id: id,
        title: title,
        code: code,
        district: district,
        chapterMin: chapter,
        hint: _text(entry['hint'], 512),
      ));
    }
    final pack = WorldPackData(
      manifest: manifest,
      districts: districts,
      pins: pins,
      safeCodes: codes,
    );
    if (!trusted &&
        data.containsKey('checksum') &&
        data['checksum'] != pack.checksum) {
      return _error('Die Prüfsumme des Weltpakets stimmt nicht überein.');
    }
    return WorldPackValidationResult(
      pack: pack,
      warnings: warnings,
      droppedPinCount: dropped,
    );
  }

  static String _text(Object? value, [int limit = 120]) {
    if (value is! String) return '';
    final text = value.replaceAll(_controls, '').trim();
    return String.fromCharCodes(text.runes.take(limit)).trimRight();
  }

  static double? _coordinate(Object? value) =>
      value is num && value.isFinite && value >= 0 && value <= 1
          ? value.toDouble()
          : null;

  static WorldPackValidationResult _error(String message) =>
      WorldPackValidationResult(errors: [message]);
}
