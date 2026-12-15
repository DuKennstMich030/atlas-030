import 'dart:convert';

import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../models/atlas_chapter.dart';
import '../models/atlas_code.dart';
import '../models/atlas_contract.dart';
import '../models/atlas_gear.dart';
import '../models/atlas_pin.dart';
import '../models/atlas_safehouse.dart';
import '../models/atlas_vehicle.dart';

typedef AssetTextLoader = Future<String> Function(String assetPath);

class AtlasCatalog {
  AtlasCatalog({
    required List<AtlasChapter> chapters,
    required List<AtlasPin> pins,
    required List<AtlasCode> codes,
    required List<AtlasVehicle> vehicles,
    required List<AtlasGear> gear,
    required List<AtlasSafehouse> safehouses,
    required List<AtlasContract> contracts,
  })  : chapters = List.unmodifiable(chapters),
        pins = List.unmodifiable(pins),
        codes = List.unmodifiable(codes),
        vehicles = List.unmodifiable(vehicles),
        gear = List.unmodifiable(gear),
        safehouses = List.unmodifiable(safehouses),
        contracts = List.unmodifiable(contracts);

  final List<AtlasChapter> chapters;
  final List<AtlasPin> pins;
  final List<AtlasCode> codes;
  final List<AtlasVehicle> vehicles;
  final List<AtlasGear> gear;
  final List<AtlasSafehouse> safehouses;
  final List<AtlasContract> contracts;
}

class AtlasRepository {
  AtlasRepository({AssetTextLoader? loadAsset})
      : _loadAsset = loadAsset ?? rootBundle.loadString;

  final AssetTextLoader _loadAsset;

  Future<AtlasCatalog> loadCatalog() async {
    final loaded = await Future.wait<Object>([
      loadChapters().then<Object>((items) => items),
      loadPins().then<Object>((items) => items),
      loadCodes().then<Object>((items) => items),
      loadVehicles().then<Object>((items) => items),
      loadGear().then<Object>((items) => items),
      loadSafehouses().then<Object>((items) => items),
      loadContracts().then<Object>((items) => items),
    ]);
    return AtlasCatalog(
      chapters: loaded[0] as List<AtlasChapter>,
      pins: loaded[1] as List<AtlasPin>,
      codes: loaded[2] as List<AtlasCode>,
      vehicles: loaded[3] as List<AtlasVehicle>,
      gear: loaded[4] as List<AtlasGear>,
      safehouses: loaded[5] as List<AtlasSafehouse>,
      contracts: loaded[6] as List<AtlasContract>,
    );
  }

  Future<List<AtlasChapter>> loadChapters() =>
      _loadCatalog(AppConfig.chaptersCatalogAsset, AtlasChapter.fromJson);

  Future<List<AtlasPin>> loadPins() =>
      _loadCatalog(AppConfig.pinsCatalogAsset, AtlasPin.fromJson);

  Future<List<AtlasCode>> loadCodes() =>
      _loadCatalog(AppConfig.codesCatalogAsset, AtlasCode.fromJson);

  Future<List<AtlasVehicle>> loadVehicles() =>
      _loadCatalog(AppConfig.vehiclesCatalogAsset, AtlasVehicle.fromJson);

  Future<List<AtlasGear>> loadGear() =>
      _loadCatalog(AppConfig.gearCatalogAsset, AtlasGear.fromJson);

  Future<List<AtlasSafehouse>> loadSafehouses() =>
      _loadCatalog(AppConfig.safehousesCatalogAsset, AtlasSafehouse.fromJson);

  Future<List<AtlasContract>> loadContracts() =>
      _loadCatalog(AppConfig.contractsCatalogAsset, AtlasContract.fromJson);

  Future<List<T>> _loadCatalog<T extends Object>(
    String assetPath,
    T Function(Map<String, Object?>) fromJson,
  ) async {
    final source = await _loadAsset(assetPath);
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      throw FormatException('Catalog "$assetPath" must contain a JSON list.');
    }

    final items = <T>[];
    final ids = <String>{};
    for (final entry in decoded) {
      if (entry is! Map) {
        throw FormatException('Catalog "$assetPath" contains a non-object entry.');
      }
      final item = fromJson(Map<String, Object?>.from(entry));
      final id = _idOf(item);
      if (id.isEmpty) {
        throw FormatException('Catalog "$assetPath" contains an empty id.');
      }
      if (!ids.add(id)) {
        throw FormatException('Catalog "$assetPath" contains duplicate id "$id".');
      }
      items.add(item);
    }
    return List.unmodifiable(items);
  }

  String _idOf(Object item) => switch (item) {
        AtlasChapter value => value.id.toString(),
        AtlasPin value => value.id,
        AtlasCode value => value.id,
        AtlasVehicle value => value.id,
        AtlasGear value => value.id,
        AtlasSafehouse value => value.id,
        AtlasContract value => value.id,
        _ => '',
      };
}
