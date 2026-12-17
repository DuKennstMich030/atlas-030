import 'dart:convert';
import 'dart:math' as math;

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/arsenal_screen.dart';
import 'package:atlas_030/screens/discover_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/services/atlas_search_engine.dart';
import 'package:atlas_030/services/atlas_world_settings.dart';
import 'package:atlas_030/widgets/map/atlas_geometry_cache.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('explorer rank progression is deterministic from saved counts', () {
    final progress = AtlasExplorerProgress.fromCounts(
      completedPins: 4,
      dailyContractsCompleted: 1,
    );

    expect(progress.xp, 650);
    expect(progress.level, 2);
    expect(progress.rank, 'Pfadfinder');
    expect(progress.rankFraction, 0.3);
    expect(progress.xpToNextRank, 350);
  });

  test('distance, travel time, and integer stat formatting stay concise', () {
    expect(formatAtlasDistance(0.45), '450 m');
    expect(formatAtlasDistance(2.44), '2,4 km');
    expect(atlasTravelTimeMinutes(14, 280), 3);
    expect(atlasTravelTimeMinutes(0, 0), 0);
    expect(formatAtlasStat(54), '54');
    expect(formatAtlasStat(54.5), '54.5');
  });

  test('session countdown uses the persisted end timestamp', () {
    expect(
      atlasSessionRemainingSeconds(endEpochMs: 12500, nowEpochMs: 1000),
      12,
    );
    expect(
      atlasSessionRemainingSeconds(endEpochMs: 1000, nowEpochMs: 1000),
      0,
    );
    expect(
      atlasSessionRemainingSeconds(endEpochMs: 500, nowEpochMs: 1000),
      0,
    );
  });

  test('screen-space label collision guard keeps the first priority', () {
    final visible = suppressAtlasLabelCollisions(
      [
        const Rect.fromLTWH(0, 0, 30, 20),
        const Rect.fromLTWH(10, 5, 30, 20),
        const Rect.fromLTWH(48, 0, 20, 20),
      ],
      priorityOrder: [1, 0, 2],
    );

    expect(visible, [1, 2]);
  });

  test('map pin clustering is discrete and world projection is consistent', () {
    const points = [
      AtlasMapPoint(
        id: 'shore-1',
        label: 'Ufer eins',
        category: 'landmark',
        x: .20,
        y: .30,
        kind: AtlasMapPointKind.pin,
      ),
      AtlasMapPoint(
        id: 'shore-2',
        label: 'Ufer zwei',
        category: 'intel',
        x: .22,
        y: .31,
        kind: AtlasMapPointKind.pin,
      ),
    ];
    final clusters = clusterAtlasMapPoints(
      points,
      zoomBucket: atlasMapZoomBucket(1.2),
    );
    expect(atlasMapZoomBucket(1.349), 0);
    expect(atlasMapZoomBucket(1.35), 1);
    expect(atlasMapZoomBucket(1.799), 1);
    expect(atlasMapZoomBucket(1.80), 2);
    expect(clusters.single.count, 2);

    final coordinate = projectAtlasWorldCoordinate(
      const Offset(.2382857143, .4268571429),
    );
    expect(coordinate.formatted, '-3664, 1024');
    for (final cluster in clusters) {
      cluster.labelPainter.dispose();
    }
  });

  test('region names cover the six Leonida regions and fade out by 2.0x', () {
    final cache = AtlasGeometryCache();
    final overview = cache.resolveRegionLabels(const Size(800, 800), scale: 1);
    expect(overview.map((label) => label.text), unorderedEquals([
      'VICE CITY', 'LEONIDA KEYS', 'GRASSRIVERS', 'PORT GELLHORN',
      'AMBROSIA', 'MOUNT KALAGA',
    ]));
    expect(atlasRegionLabelOpacity(1.6), 1);
    expect(atlasRegionLabelOpacity(1.8), closeTo(.5, 1e-9));
    expect(atlasRegionLabelOpacity(2.0), 0);
    expect(cache.resolveRegionLabels(const Size(800, 800), scale: 2), isEmpty);

    final crowded = cache.resolveRegionLabels(const Size(160, 160), scale: 1);
    expect(crowded.length, lessThan(6));
    for (final (index, label) in crowded.indexed) {
      for (final other in crowded.skip(index + 1)) {
        expect(label.rect.overlaps(other.rect), isFalse, reason: label.text);
      }
    }
    cache.dispose();
  });

  test('collision grid rejects overlaps across cell borders only', () {
    final grid = AtlasLabelCollisionGrid(cellSize: 50);
    expect(grid.tryInsert(const Rect.fromLTWH(40, 40, 30, 20)), isTrue);
    expect(grid.tryInsert(const Rect.fromLTWH(60, 50, 30, 20)), isFalse);
    expect(grid.tryInsert(const Rect.fromLTWH(71, 40, 30, 20)), isTrue);
    expect(grid.overlaps(const Rect.fromLTWH(0, 0, 10, 10)), isFalse);
  });

  test('shielded pins become unclustered search circles near the pin', () {
    AtlasPin pin(String id, String category) => AtlasPin(
          id: id,
          title: 'Ort $id',
          district: 'Vice City',
          category: category,
          x: .5,
          y: .5,
          chapterMin: 1,
          missable: false,
          tip: 'Safe-Code: 4242.',
        );
    final pins = [pin('a', 'safe'), pin('b', 'safe'), pin('c', 'landmark')];
    final shielded = {
      for (final item in pins)
        if (item.isShieldedAt(AtlasSpoilerLevel.searchCircle, completed: false))
          item.id,
    };
    expect(shielded, {'a', 'b'});
    final points = AtlasGeometryCache().resolvePoints(
      pins: pins,
      safehouse: null,
      selectedPinId: null,
      radarPinIds: const {},
      shieldedPinIds: shielded,
    );
    final circle = points.first;
    expect(circle.isShielded, isTrue);
    expect(Offset(circle.x, circle.y), pins.first.searchCircleCenter);
    expect((Offset(circle.x, circle.y) - const Offset(.5, .5)).distance,
        lessThan(atlasSearchCircleRadius));
    expect(clusterAtlasMapPoints(points, zoomBucket: 0), isEmpty);
  });

  test('spoiler shield masks codes until the exact level', () {
    const pin = AtlasPin(
      id: 'vault',
      title: 'Tresor',
      district: 'Vice City',
      category: 'safe',
      x: .5,
      y: .5,
      chapterMin: 1,
      missable: true,
      tip: 'Tür: 010317, Safe: 2975. Treffen nach 02:00 Uhr (Code 80085).',
    );
    expect(pin.revealedSafeCode, '010317 · 2975 · 80085');
    expect(pin.tipAt(AtlasSpoilerLevel.searchCircle, completed: false), isEmpty);
    expect(
      pin.tipAt(AtlasSpoilerLevel.hint, completed: false),
      'Tür: ••••••, Safe: ••••. Treffen nach 02:00 Uhr (Code •••••).',
    );
    expect(pin.tipAt(AtlasSpoilerLevel.exact, completed: false), pin.tip);
    expect(pin.tipAt(AtlasSpoilerLevel.hint, completed: true), pin.tip);

    const hinted = AtlasPin(
      id: 'hinted',
      title: 'Versteck',
      district: 'Vice City',
      category: 'stash',
      x: .5,
      y: .5,
      chapterMin: 1,
      missable: false,
      tip: 'Der Code 7777 klebt am Spind.',
      spoilerHint: 'Schau in die Umkleide.',
      safeCode: '7777',
    );
    expect(hinted.revealedSafeCode, '7777');
    expect(hinted.tipAt(AtlasSpoilerLevel.searchCircle, completed: false),
        'Schau in die Umkleide.');
    expect(atlasMaskSecretCodes('PIN 7777 merken', safeCode: '7777'),
        'PIN •••• merken');
    expect(
      atlasMaskSecretCodes('(Code 80085), code: 12345 und CODE 031462'),
      '(Code •••••), code: ••••• und CODE ••••••',
    );
    expect(
      atlasMaskSecretCodes('Treffen um 02:00 Uhr, Kapitel 12345'),
      'Treffen um 02:00 Uhr, Kapitel 12345',
    );
    const landmark = AtlasPin(
      id: 'public',
      title: 'Flugplatz',
      district: 'Vice City',
      category: 'landmark',
      x: .5,
      y: .5,
      chapterMin: 1,
      missable: false,
      tip: 'Westlich davon (Code 80085).',
      spoilerHint: 'Suche bei Code 80085.',
    );
    expect(landmark.tipAt(AtlasSpoilerLevel.searchCircle, completed: false),
        'Suche bei Code •••••.');
    expect(landmark.tipAt(AtlasSpoilerLevel.hint, completed: false),
        'Suche bei Code •••••.');
  });

  test('bundled catalogs contain the required owned records', () async {
    final catalog = await AtlasRepository().loadCatalog();

    expect(catalog.chapters, hasLength(5));
    expect(catalog.pins.length, greaterThanOrEqualTo(86));
    expect(catalog.pins.every((pin) => pin.reward.isNotEmpty), isTrue);
    final districts = catalog.pins.map((pin) => pin.district).toSet();
    expect(districts, {
      'Nordhafen', 'Altstadt-Kai', 'Korallenbucht',
      'Industrie-Pier', 'Lagunen-Insel', 'Südkap',
    });
    for (final district in districts) {
      final pins = catalog.pins.where((pin) => pin.district == district);
      expect(pins.length, greaterThanOrEqualTo(12));
      expect(pins.map((pin) => pin.chapterMin).toSet(), {1, 2, 3, 4, 5});
    }
    expect(catalog.codes, hasLength(10));
    expect(catalog.vehicles, hasLength(12));
    expect(catalog.gear, hasLength(10));
    expect(catalog.safehouses, hasLength(6));
    expect(catalog.contracts, hasLength(8));
    expect(() => catalog.pins.add(catalog.pins.first), throwsUnsupportedError);
    expect(catalog.chapters.map((chapter) => chapter.id), [1, 2, 3, 4, 5]);
    expect(catalog.pins.map((pin) => pin.category).toSet(),
        {'safe', 'collectible', 'intel', 'landmark', 'stash'});
    expect(catalog.vehicles.map((vehicle) => vehicle.category).toSet(),
        {'Sportwagen', 'Gelände', 'Boot', 'Motorrad', 'Klassiker'});
    expect(catalog.vehicles.every((vehicle) =>
        vehicle.topSpeedKmh >= 145 && vehicle.topSpeedKmh <= 340), isTrue);
    expect(catalog.contracts.every((contract) =>
        contract.xp >= 150 && contract.xp <= 500), isTrue);
  });

  test('all five world catalogs load and are indexed for search', () async {
    final catalog = await AtlasRepository().loadCatalog();
    expect(catalog.characters, hasLength(greaterThanOrEqualTo(24)));
    expect(catalog.worldEntries.map((entry) => entry.domain).toSet(),
        {'faction', 'business', 'property', 'radio'});
    expect(catalog.trophies, hasLength(greaterThanOrEqualTo(16)));
    expect(catalog.collectibleSets, hasLength(6));
    expect(catalog.wildlife, hasLength(8));
    expect(catalog.guide.secrets, hasLength(greaterThanOrEqualTo(8)));
    expect(catalog.guide.districtGuides, hasLength(6));
    expect(catalog.guide.storyEndings, hasLength(5));

    final index = const AtlasSearchEngine().buildIndex(catalog);
    for (final kind in [
      'character',
      'faction',
      'business',
      'property',
      'radio',
      'trophy',
      'collectible',
      'wildlife',
      'secret',
      'district_guide',
      'story_ending',
    ]) {
      expect(index.entries.any((entry) => entry.kind == kind), isTrue,
          reason: 'Missing search index entries for $kind');
    }
  });

  test('weighted completion reaches 100 percent across all tracker groups',
      () async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState();
    await state.load();
    state.setActiveChapter(5);
    for (final pin in state.pins) {
      state.togglePinCompleted(pin.id);
    }
    for (final contract in state.contracts) {
      state.toggleContractCompleted(contract.id);
    }
    for (final trophy in state.trophies) {
      state.toggleTrophyCompleted(trophy.id);
    }
    for (final set in state.collectibleSets) {
      state.setCollectibleCount(set.id, set.targetCount + 20);
      expect(state.collectibleCounts[set.id], set.targetCount);
    }
    expect(state.weightedCompletionFraction, 1);
    await state.flushPendingSaves();
    state.dispose();
  });

  test('missable tracker respects the active chapter and saves new fields',
      () async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    state.setActiveChapter(1);
    expect(state.openMissableTrophies, isEmpty);
    expect(state.openMissableSecrets, isEmpty);
    state.setActiveChapter(3);
    expect(state.openMissableTrophies, hasLength(1));
    expect(state.openMissableSecrets, hasLength(1));
    expect(state.setActiveCompanion('char_test'), isTrue);
    state.toggleTrophyCompleted('trophy_test');
    state.setCollectibleCount('set_test', 2);
    state.toggleWildlifeScanned('wild_test');
    final backup = await state.exportBackup();
    expect(backup, contains('"activeCompanionId": "char_test"'));
    expect(backup, contains('"trophy_test"'));
    expect(backup, contains('"set_test": 2'));
    expect(backup, contains('"wild_test"'));
    await state.flushPendingSaves();
    state.dispose();
  });

  test('search supports umlauts, German synonyms, token AND, and hidden count',
      () {
    const pins = [
      AtlasPin(
        id: 'visible',
        title: 'München Versteck',
        district: 'Süd Quay',
        category: 'Safehouse',
        x: 0.3,
        y: 0.4,
        chapterMin: 1,
        missable: false,
        tip: 'Ein ruhiger Ort.',
      ),
      AtlasPin(
        id: 'locked',
        title: 'München Versteck',
        district: 'Süd Quay',
        category: 'Safehouse',
        x: 0.5,
        y: 0.6,
        chapterMin: 3,
        missable: false,
        tip: 'Ein weiterer ruhiger Ort.',
      ),
    ];
    const engine = AtlasSearchEngine();

    final result = engine.search(
      pins: pins,
      query: 'muenchen unterschlupf',
      activeChapter: 1,
    );
    expect(result.visiblePins.map((pin) => pin.id), ['visible']);
    expect(result.hiddenCount, 1);
    expect(
      engine
          .search(
            pins: pins,
            query: 'muenchen unknown',
            activeChapter: 5,
          )
          .visiblePins,
      isEmpty,
    );
  });

  test('all-catalog index searches contracts and vehicles by German terms',
      () async {
    final catalog = await _fixtureRepository().loadCatalog();
    const engine = AtlasSearchEngine();
    final index = engine.buildIndex(catalog);

    final vehicleResults = engine.searchAll(
      index: index,
      query: 'fahrzeug',
      activeChapter: 5,
    );
    final contractResults = engine.searchAll(
      index: index,
      query: 'auftrag',
      activeChapter: 5,
    );

    expect(vehicleResults.visibleEntries.map((entry) => entry.kind),
        contains('vehicle'));
    expect(contractResults.visibleEntries.map((entry) => entry.kind),
        contains('contract'));
  });

  test('unversioned preferences preserve progress and gain a schema version',
      () async {
    SharedPreferences.setMockInitialValues({
      AppConfig.completedPinIdsPreferenceKey: ['p01'],
    });
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    final preferences = await SharedPreferences.getInstance();

    expect(state.completedPinIds, contains('p01'));
    expect(
      preferences.getInt(AppConfig.storageSchemaVersionPreferenceKey),
      AppConfig.storageSchemaVersion,
    );
    state.dispose();
  });

  test('world theme, player profile, and session target persist', () async {
    SharedPreferences.setMockInitialValues({});
    final first = AtlasState(repository: _fixtureRepository());
    await first.load();
    expect(first.activeChapter, 5);
    expect(first.searchResults, hasLength(7));
    expect(first.playerName, 'Montana');
    expect(first.activeCompanionName, 'Küstenscout Lina');
    expect(first.movingScenes, isTrue);
    first.setActiveChapter(2);
    first.setPlayerName('Küstenläufer');
    first.setActiveCompanionName('Mara vom Norddamm');
    first.setMovingScenes(false);
    first.setWorldTheme(atlasWorldThemes[1]);
    first.setWeatherEffect(atlasWeatherEffects[2]);
    first.setAvatarEmblem(atlasAvatarEmblems[3]);
    first.setSessionEndEpochMs(1893456000000);
    await first.flushPendingSaves();

    final restored = AtlasState(repository: _fixtureRepository());
    await restored.load();
    expect(restored.activeChapter, 2);
    expect(restored.playerName, 'Küstenläufer');
    expect(restored.activeCompanionName, 'Mara vom Norddamm');
    expect(restored.movingScenes, isFalse);
    expect(restored.worldTheme, atlasWorldThemes[1]);
    expect(restored.weatherEffect, atlasWeatherEffects[2]);
    expect(restored.avatarEmblem, atlasAvatarEmblems[3]);
    expect(restored.sessionEndEpochMs, 1893456000000);
    first.dispose();
    restored.dispose();
  });

  test('v9 isolates damaged preferences and mirrors built-in discoveries',
      () async {
    SharedPreferences.setMockInitialValues({
      AppConfig.completedPinIdsPreferenceKey: ['p01'],
      AppConfig.completedContractIdsPreferenceKey: ['ct01'],
      AppConfig.activeChapterPreferenceKey: '3',
      AppConfig.routePinIdsPreferenceKey: false,
      AppConfig.collectibleCountsPreferenceKey: '{',
      AppConfig.sessionEndEpochMsPreferenceKey: 253402300800000,
      AppConfig.movingScenesPreferenceKey: false,
    });
    final state = AtlasState(repository: _fixtureRepository());
    addTearDown(state.dispose);
    await state.load();
    expect(state.error, isNull);
    expect(state.activeChapter, 5);
    expect(state.completedPinIds, {'p01'});
    expect(state.completedContractIds, {'ct01'});
    expect(state.collectibleCounts, isEmpty);
    expect(state.sessionEndEpochMs, isNull);
    expect(state.movingScenes, isFalse);
    state.togglePinCompleted('p02');
    await state.flushPendingSaves();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(AppConfig.completedPinIdsPreferenceKey), ['p01', 'p02']);
    expect(prefs.get('atlas_pack_progress__builtin_atlas_030'), ['p01', 'p02']);
  });

  test('a newer storage schema is not overwritten', () async {
    final futureVersion = AppConfig.storageSchemaVersion + 1;
    SharedPreferences.setMockInitialValues({
      AppConfig.storageSchemaVersionPreferenceKey: futureVersion,
      AppConfig.completedPinIdsPreferenceKey: ['p01'],
    });
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();

    expect(state.error, isA<FormatException>());
    state.togglePinCompleted('p02');
    await state.flushPendingSaves();
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getInt(AppConfig.storageSchemaVersionPreferenceKey),
      futureVersion,
    );
    expect(
      preferences.getStringList(AppConfig.completedPinIdsPreferenceKey),
      ['p01'],
    );
    state.dispose();
  });

  test('state filters locked content and caps routes at five pins', () async {
    SharedPreferences.setMockInitialValues({
      AppConfig.activeChapterPreferenceKey: 1,
      AppConfig.completedPinIdsPreferenceKey: ['p01'],
      AppConfig.completedContractIdsPreferenceKey: ['ct01'],
    });
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();

    expect(state.completedPinIds, contains('p01'));
    expect(state.completedContractIds, contains('ct01'));
    expect(state.explorerProgress.xp, 350);
    expect(state.searchResults, hasLength(6));

    expect(state.addRoutePin('p01'), isFalse);
    for (var index = 2; index <= 6; index++) {
      expect(state.addRoutePin('p0$index'), isTrue);
    }
    expect(state.routePinIds, hasLength(5));
    expect(state.addRoutePin('p07'), isFalse);
    expect(state.hiddenCount, 1);
    await state.flushPendingSaves();
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList(AppConfig.completedPinIdsPreferenceKey),
      ['p01'],
    );
    expect(
      preferences.getStringList(AppConfig.routePinIdsPreferenceKey),
      ['p02', 'p03', 'p04', 'p05', 'p06'],
    );

    state.setActiveChapter(3);
    state.setCategoryFilter('stash');
    state.setDistrictFilter('District B');
    state.setActiveChapter(1);
    expect(state.categoryFilter, isNull);
    expect(state.districtFilter, isNull);
    expect(state.hiddenCount, 1);
    state.setActiveChapter(3);
    expect(state.hiddenCount, 0);
    expect(state.searchResults, hasLength(7));
    state.dispose();
  });

  test('radar selects nearest target without a safehouse or manual route',
      () async {
    SharedPreferences.setMockInitialValues({
      AppConfig.activeChapterPreferenceKey: 1,
      AppConfig.completedPinIdsPreferenceKey: ['p04', 'p05', 'p06'],
    });
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();

    expect(state.routePinIds, isEmpty);
    expect(state.activeSafehouse, isNull);
    expect(state.nextRoutePin?.id, 'p03');
    expect(state.radarPins.first.id, 'p03');
    expect(state.routeDistanceKm, closeTo(14 * math.sqrt(0.08), 0.0001));
    expect(state.routeEtaMinutes, 6);

    state.completeNextRoutePin();
    expect(state.completedPinIds, contains('p03'));
    expect(state.routePinIds, isEmpty);
    await state.flushPendingSaves();
    state.dispose();
  });

  test('active safehouse and vehicle drive target distance and ETA', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    state.setActiveSafehouse('s01');
    state.setActiveVehicle('v01');
    state.addRoutePin('p03');

    expect(state.routeDistanceKm, closeTo(14 * math.sqrt(0.02), 0.0001));
    expect(state.routeEtaMinutes, 2);
    await state.flushPendingSaves();
    state.dispose();
  });

  test('backup restores chapter, route, vehicle, safehouse, and completion',
      () async {
    SharedPreferences.setMockInitialValues({});
    final first = AtlasState(repository: _fixtureRepository());
    await first.load();
    first.setActiveChapter(3);
    first.setActiveVehicle('v01');
    first.setActiveSafehouse('s01');
    first.setPlayerName('Hafenkartograf');
    first.setActiveCompanionName('Küstenlotsin Mara');
    first.setMovingScenes(false);
    first.setWorldTheme(atlasWorldThemes[2]);
    first.setWeatherEffect(atlasWeatherEffects[1]);
    first.setAvatarEmblem(atlasAvatarEmblems[2]);
    first.setSessionEndEpochMs(1893456000000);
    first.togglePinCompleted('p01');
    first.toggleContractCompleted('ct01');
    first.addRoutePin('p02');

    final backup = await first.exportBackup();
    final restored = AtlasState(repository: _fixtureRepository());
    await restored.load();
    await restored.importBackup(backup);

    expect(restored.activeChapter, 3);
    expect(restored.activeVehicle?.id, 'v01');
    expect(restored.activeSafehouse?.id, 's01');
    expect(restored.completedPinIds, contains('p01'));
    expect(restored.completedContractIds, contains('ct01'));
    expect(restored.routePinIds, ['p02']);
    expect(restored.playerName, 'Hafenkartograf');
    expect(restored.activeCompanionName, 'Küstenlotsin Mara');
    expect(restored.movingScenes, isFalse);
    expect(restored.worldTheme, atlasWorldThemes[2]);
    expect(restored.weatherEffect, atlasWeatherEffects[1]);
    expect(restored.avatarEmblem, atlasAvatarEmblems[2]);
    expect(restored.sessionEndEpochMs, 1893456000000);
    first.dispose();
    restored.dispose();
  });

  test('backup rejects schema drift without changing current state', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    state.setActiveChapter(2);
    final invalid = {
      'version': AppConfig.backupVersion,
      'activeChapter': 2,
      'activeVehicleId': null,
      'activeSafehouseId': null,
      'completedPinIds': <String>[],
      'completedContractIds': <String>[],
      'routePinIds': <String>[],
      'unexpected': true,
    };

    await expectLater(
      state.importBackup(jsonEncode(invalid)),
      throwsFormatException,
    );
    invalid.remove('unexpected');
    invalid['activeChapter'] = 0;
    await expectLater(
      state.importBackup(jsonEncode(invalid)),
      throwsFormatException,
    );
    expect(state.activeChapter, 2);
    state.dispose();
  });

  testWidgets('unlocked Arsenal cards show each stat once and integer speed',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AtlasState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: ArsenalScreen(
              section: 2,
              onSectionChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Sportwagen · 100 km/h'), findsOneWidget);
    expect(find.textContaining('100.0 km/h'), findsNothing);
    expect(find.text('Tempo 50'), findsOneWidget);
    expect(find.text('Beschleunigung 50'), findsOneWidget);
    expect(find.text('Handling 50'), findsOneWidget);
    expect(
      find.text('Tempo 50 · Beschleunigung 50 · Handling 50'),
      findsNothing,
    );
    expect(find.byType(FractionallySizedBox), findsNWidgets(3));

    await tester.pumpWidget(
      ChangeNotifierProvider<AtlasState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: ArsenalScreen(
              section: 3,
              onSectionChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Kraft 50'), findsOneWidget);
    expect(find.text('Kontrolle 50'), findsOneWidget);
    expect(find.text('Mobilität 50'), findsOneWidget);
    expect(
      find.text('Kraft 50 · Kontrolle 50 · Mobilität 50'),
      findsNothing,
    );
    expect(find.byType(FractionallySizedBox), findsNWidgets(3));
  });

  testWidgets('search reveals a Story-Shield action with no visible matches',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    state.setActiveChapter(1);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AtlasState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: DiscoverScreen(
              onNavigate: (_, {arsenalSection, targetId}) {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Pin 7');
    await tester.pumpAndSettle();

    expect(state.allSearchResults, isEmpty);
    expect(state.allCatalogHiddenCount, 1);
    expect(find.text('1 passender Eintrag ist in späteren Kapiteln verborgen.'),
        findsOneWidget);
    expect(find.text('In Kap. 5 anzeigen'), findsOneWidget);
    expect(find.text('Keine Orte gefunden'), findsNothing);

    final unlockButton = find.text('In Kap. 5 anzeigen');
    await tester.ensureVisible(unlockButton);
    await tester.pumpAndSettle();
    await tester.tap(unlockButton);
    await tester.pumpAndSettle();
    await state.flushPendingSaves();

    expect(state.activeChapter, 5);
    final revealedPin = find.byKey(const ValueKey('atlas-search-result-pin-p07'));
    expect(revealedPin, findsOneWidget);
    expect(
      find.descendant(of: revealedPin, matching: find.text('Pin 7')),
      findsOneWidget,
    );
  });

  testWidgets('search keeps the Story-Shield action beside visible matches',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AtlasState(repository: _fixtureRepository());
    await state.load();
    state.setActiveChapter(1);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AtlasState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: DiscoverScreen(
              onNavigate: (_, {arsenalSection, targetId}) {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'pin');
    await tester.pumpAndSettle();

    expect(state.allSearchResults, isNotEmpty);
    expect(state.allCatalogHiddenCount, 1);
    expect(find.text('In Kap. 5 anzeigen'), findsOneWidget);
    expect(find.text('Pin 1'), findsOneWidget);
  });
}

AtlasRepository _fixtureRepository() {
  final assets = <String, Object>{
    AppConfig.chaptersCatalogAsset: jsonEncode([
      for (var index = 1; index <= 5; index++)
        {
          'id': index,
          'code': 'CH$index',
          'title': 'Chapter $index',
          'summary': 'Chapter summary',
          'accentHex': '#123456',
        },
    ]),
    AppConfig.pinsCatalogAsset: jsonEncode([
      for (var index = 1; index <= 7; index++)
        {
          'id': 'p0$index',
          'title': 'Pin $index',
          'district': index == 7 ? 'District B' : 'District A',
          'category': index == 7 ? 'stash' : 'landmark',
          'x': index / 10,
          'y': index / 10,
          'chapterMin': index == 7 ? 3 : 1,
          'missable': false,
          'tip': 'A useful place.',
        },
    ]),
    AppConfig.codesCatalogAsset: jsonEncode([
      {
        'id': 'code01',
        'title': 'Code',
        'code': 'TEST-001',
        'district': 'District A',
        'chapterMin': 1,
        'hint': 'A hint.',
      }
    ]),
    AppConfig.vehiclesCatalogAsset: jsonEncode([
      {
        'id': 'v01',
        'name': 'Test Vehicle',
        'category': 'Sportwagen',
        'speed': 50,
        'acceleration': 50,
        'handling': 50,
        'topSpeedKmh': 100,
        'chapterMin': 1,
      }
    ]),
    AppConfig.gearCatalogAsset: jsonEncode([
      {
        'id': 'g01',
        'name': 'Test Gear',
        'category': 'Utility',
        'power': 50,
        'control': 50,
        'mobility': 50,
        'chapterMin': 1,
        'note': 'A note.',
      }
    ]),
    AppConfig.safehousesCatalogAsset: jsonEncode([
      {
        'id': 's01',
        'name': 'Test House',
        'district': 'District A',
        'x': 0.2,
        'y': 0.2,
        'chapterMin': 1,
        'perk': 'A perk.',
      }
    ]),
    AppConfig.contractsCatalogAsset: jsonEncode([
      {
        'id': 'ct01',
        'title': 'Test Contract',
        'district': 'District A',
        'xp': 100,
        'chapterMin': 1,
      }
    ]),
    AppConfig.charactersCatalogAsset: jsonEncode([
      {
        'id': 'char_test',
        'name': 'Lotsin Test',
        'faction': 'Küstenwacht',
        'district': 'District A',
        'role': 'Lotsin',
        'bio': 'Eine kurze Testbeschreibung.',
        'accentHex': '#42D3C5',
        'paletteIndex': 0,
        'chapterMin': 1,
        'linkedPinId': 'p01',
      }
    ]),
    AppConfig.worldCatalogAsset: jsonEncode([
      {
        'id': 'faction_test',
        'domain': 'faction',
        'name': 'Testgemeinschaft',
        'district': 'District A',
        'category': 'Gemeinschaft',
        'summary': 'Ein Testeintrag.',
        'statA': '6 Mitglieder',
        'statB': 'Kapitel 1',
        'chapterMin': 1,
        'linkedPinId': 'p01',
      }
    ]),
    AppConfig.trophiesCatalogAsset: jsonEncode([
      {
        'id': 'trophy_test',
        'tier': 'Bronze',
        'title': 'Testmeilenstein',
        'description': 'Ein Test.',
        'weight': 1,
        'chapterMin': 3,
        'missable': true,
      }
    ]),
    AppConfig.collectiblesCatalogAsset: jsonEncode({
      'sets': [
        {
          'id': 'set_test',
          'title': 'Testfundstücke',
          'district': 'District A',
          'targetCount': 3,
          'chapterMin': 1,
          'linkedPinId': 'p01',
        }
      ],
      'wildlife': [
        {
          'id': 'wild_test',
          'species': 'Testkrabbe',
          'habitat': 'Felsrinne',
          'district': 'District A',
          'rarity': 'Häufig',
          'chapterMin': 1,
        }
      ],
    }),
    AppConfig.guideCatalogAsset: jsonEncode({
      'secrets': [
        {
          'id': 'secret_test',
          'title': 'Testgeheimnis',
          'district': 'District A',
          'timeWindow': 'Dämmerung',
          'walkthrough': 'Folge dem Testpfad.',
          'chapterMin': 3,
          'missable': true,
          'linkedPinId': 'p07',
        }
      ],
      'district_guides': [],
      'story_endings': [],
    }),
  };
  return AtlasRepository(loadAsset: (path) async => assets[path]! as String);
}
