import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../core/companion/world_pack/world_pack_models.dart';
import '../core/companion/world_pack/world_pack_validator.dart';
import '../models/atlas_chapter.dart';
import '../models/atlas_code.dart';
import '../models/atlas_contract.dart';
import '../models/atlas_gear.dart';
import '../models/atlas_pin.dart';
import '../models/atlas_safehouse.dart';
import '../models/atlas_vehicle.dart';
import '../models/atlas_world_catalog.dart';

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
    required List<AtlasCharacter> characters,
    required List<AtlasWorldEntry> worldEntries,
    required List<AtlasTrophy> trophies,
    required List<AtlasCollectibleSet> collectibleSets,
    required List<AtlasWildlife> wildlife,
    required AtlasGuideCatalog guide,
  })  : chapters = List.unmodifiable(chapters),
        pins = List.unmodifiable(pins),
        codes = List.unmodifiable(codes),
        vehicles = List.unmodifiable(vehicles),
        gear = List.unmodifiable(gear),
        safehouses = List.unmodifiable(safehouses),
        contracts = List.unmodifiable(contracts),
        characters = List.unmodifiable(characters),
        worldEntries = List.unmodifiable(worldEntries),
        trophies = List.unmodifiable(trophies),
        collectibleSets = List.unmodifiable(collectibleSets),
        wildlife = List.unmodifiable(wildlife),
        guide = guide;

  final List<AtlasChapter> chapters;
  final List<AtlasPin> pins;
  final List<AtlasCode> codes;
  final List<AtlasVehicle> vehicles;
  final List<AtlasGear> gear;
  final List<AtlasSafehouse> safehouses;
  final List<AtlasContract> contracts;
  final List<AtlasCharacter> characters;
  final List<AtlasWorldEntry> worldEntries;
  final List<AtlasTrophy> trophies;
  final List<AtlasCollectibleSet> collectibleSets;
  final List<AtlasWildlife> wildlife;
  final AtlasGuideCatalog guide;
}

class AtlasRepository {
  AtlasRepository({AssetTextLoader? loadAsset})
      : _loadAsset = loadAsset ?? rootBundle.loadString;

  final AssetTextLoader _loadAsset;

  /// Trusted world packs from `assets/data/`; missing or broken assets are
  /// skipped so the built-in world always remains available.
  Future<List<WorldPackData>> loadBundledWorldPacks() async {
    final packs = <WorldPackData>[];
    for (final asset in AppConfig.bundledWorldPackAssets) {
      try {
        final result = const WorldPackValidator().validate(
          await _loadAsset(asset),
          trusted: true,
        );
        final pack = result.pack;
        if (pack != null && packs.every((item) => item.packId != pack.packId)) {
          packs.add(pack);
        } else if (pack == null) {
          debugPrint('ATLAS 030: $asset ${result.errors.join(' ')}');
        }
      } catch (error) {
        debugPrint('ATLAS 030: $asset unavailable (${error.runtimeType})');
      }
    }
    return List.unmodifiable(packs);
  }

  Future<AtlasCatalog> loadCatalog() async {
    final loaded = await Future.wait<Object>([
      loadChapters().then<Object>((items) => items),
      loadPins().then<Object>((items) => items),
      loadCodes().then<Object>((items) => items),
      loadVehicles().then<Object>((items) => items),
      loadGear().then<Object>((items) => items),
      loadSafehouses().then<Object>((items) => items),
      loadContracts().then<Object>((items) => items),
      loadCharacters().then<Object>((items) => items),
      loadWorldEntries().then<Object>((items) => items),
      loadTrophies().then<Object>((items) => items),
      loadCollectibleSets().then<Object>((items) => items),
      loadWildlife().then<Object>((items) => items),
      loadGuide(),
    ]);
    return AtlasCatalog(
      chapters: loaded[0] as List<AtlasChapter>,
      pins: loaded[1] as List<AtlasPin>,
      codes: loaded[2] as List<AtlasCode>,
      vehicles: loaded[3] as List<AtlasVehicle>,
      gear: loaded[4] as List<AtlasGear>,
      safehouses: loaded[5] as List<AtlasSafehouse>,
      contracts: loaded[6] as List<AtlasContract>,
      characters: loaded[7] as List<AtlasCharacter>,
      worldEntries: loaded[8] as List<AtlasWorldEntry>,
      trophies: loaded[9] as List<AtlasTrophy>,
      collectibleSets: loaded[10] as List<AtlasCollectibleSet>,
      wildlife: loaded[11] as List<AtlasWildlife>,
      guide: loaded[12] as AtlasGuideCatalog,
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

  Future<List<AtlasCharacter>> loadCharacters() =>
      _loadCatalog(AppConfig.charactersCatalogAsset, AtlasCharacter.fromJson);

  Future<List<AtlasWorldEntry>> loadWorldEntries() =>
      _loadCatalog(AppConfig.worldCatalogAsset, AtlasWorldEntry.fromJson);

  Future<List<AtlasTrophy>> loadTrophies() =>
      _loadCatalog(AppConfig.trophiesCatalogAsset, AtlasTrophy.fromJson);

  Future<List<AtlasCollectibleSet>> loadCollectibleSets() async {
    final source = await _loadAsset(AppConfig.collectiblesCatalogAsset);
    final decoded = jsonDecode(source);
    if (decoded is! Map ||
        decoded['sets'] is! List ||
        decoded['wildlife'] is! List) {
      throw const FormatException('Collectible catalog has an invalid shape.');
    }
    return _loadList(decoded['sets'] as List, AtlasCollectibleSet.fromJson,
        AppConfig.collectiblesCatalogAsset);
  }

  Future<List<AtlasWildlife>> loadWildlife() async {
    final source = await _loadAsset(AppConfig.collectiblesCatalogAsset);
    final decoded = jsonDecode(source) as Map;
    return _loadList(decoded['wildlife'] as List, AtlasWildlife.fromJson,
        AppConfig.collectiblesCatalogAsset);
  }

  Future<AtlasGuideCatalog> loadGuide() async {
    final source = await _loadAsset(AppConfig.guideCatalogAsset);
    final decoded = jsonDecode(source);
    if (decoded is! Map ||
        decoded['secrets'] is! List ||
        decoded['district_guides'] is! List ||
        decoded['story_endings'] is! List) {
      throw const FormatException('Guide catalog has an invalid shape.');
    }
    return AtlasGuideCatalog(
      secrets: _loadList(decoded['secrets'] as List,
          AtlasGuideSecret.fromJson, AppConfig.guideCatalogAsset),
      districtGuides: _loadList(decoded['district_guides'] as List,
          AtlasDistrictGuide.fromJson, AppConfig.guideCatalogAsset),
      storyEndings: _loadList(decoded['story_endings'] as List,
          AtlasStoryEnding.fromJson, AppConfig.guideCatalogAsset),
    );
  }

  Future<List<T>> _loadCatalog<T extends Object>(
    String assetPath,
    T Function(Map<String, Object?>) fromJson,
  ) async {
    final source = await _loadAsset(assetPath);
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      throw FormatException('Catalog "$assetPath" must contain a JSON list.');
    }
    return _loadList(decoded, fromJson, assetPath);
  }

  List<T> _loadList<T extends Object>(
    List decoded,
    T Function(Map<String, Object?>) fromJson,
    String assetPath,
  ) {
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
        AtlasCharacter value => value.id,
        AtlasWorldEntry value => value.id,
        AtlasTrophy value => value.id,
        AtlasCollectibleSet value => value.id,
        AtlasWildlife value => value.id,
        AtlasGuideSecret value => value.id,
        AtlasDistrictGuide value => value.district,
        AtlasStoryEnding value => value.id,
        _ => '',
      };
}
