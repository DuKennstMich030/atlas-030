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
import '../models/atlas_spoiler.dart';
import '../models/atlas_vehicle.dart';
import '../models/atlas_world_catalog.dart';

typedef AssetTextLoader = Future<String> Function(String assetPath);

class AtlasCatalog {
  factory AtlasCatalog.fromPack(WorldPackData pack) {
    final pins = pack.pins;
    final groups = <String, List<AtlasPin>>{};
    for (final pin in pins) {
      if (pin.category == 'collectible') {
        (groups[pin.district] ??= []).add(pin);
      }
    }
    return AtlasCatalog(
      pins: pins,
      codes: pack.safeCodes,
      chapters: [
        for (var i = 1; i <= 5; i++)
          AtlasChapter(
            id: i,
            code: 'CH$i',
            title: 'Story-Filter',
            summary: '${pins.where((p) => p.chapterMin <= i).length} Orte bis Kapitel $i',
            accentHex: pack.manifest.themeAccentHex,
          ),
      ],
      characters: [
        for (final pin in pins.where((p) => p.subtype == 'character'))
          AtlasCharacter(
            id: pin.id, name: pin.publicTitle, district: pin.district,
            role: pin.reward, bio: pin.tip, faction: '',
            accentHex: pack.manifest.themeAccentHex, paletteIndex: 0,
            chapterMin: pin.chapterMin, linkedPinId: pin.id,
          ),
      ],
      vehicles: [
        for (final pin in pins.where((p) => p.subtype == 'vehicle'))
          AtlasVehicle(
            id: pin.id, name: pin.publicTitle, category: pin.reward,
            speed: 0, acceleration: 0, handling: 0, topSpeedKmh: 0,
            chapterMin: pin.chapterMin,
          ),
      ],
      safehouses: [
        for (final pin in pins)
          if (const {'stash', 'versteck', 'unterschlupf', 'safehouse'}
              .contains(pin.category.toLowerCase()))
            AtlasSafehouse(
              id: pin.id, name: pin.publicTitle, district: pin.district,
              x: pin.x, y: pin.y, chapterMin: pin.chapterMin, perk: '',
            ),
      ],
      wildlife: [
        for (final pin in pins.where((p) => p.subtype == 'wildlife'))
          AtlasWildlife(
            id: pin.id, species: pin.publicTitle, habitat: pin.district,
            district: pin.district, rarity: pin.reward, chapterMin: pin.chapterMin,
          ),
      ],
      collectibleSets: [
        for (final group in groups.entries)
          AtlasCollectibleSet(
            id: group.key, title: 'Sammlung · ${group.key}', district: group.key,
            targetCount: group.value.length, chapterMin: group.value.first.chapterMin,
            linkedPinId: group.value.first.id,
          ),
      ],
      contracts: const [],
      trophies: const [],
      worldEntries: const [],
      gear: const [],
      guide: AtlasGuideCatalog(
        secrets: const [], districtGuides: const [], storyEndings: const [],
      ),
    );
  }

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

  /// A missing default must never cause cleanup of its saved progress.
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
    final packs = await loadBundledWorldPacks();
    if (packs.isEmpty) throw const FormatException('Das Weltpaket fehlt.');
    return AtlasCatalog.fromPack(packs.first);
  }
}
