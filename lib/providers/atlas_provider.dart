import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../core/companion/companion_data.dart';
import '../core/companion/daily_hunt/daily_hunt_engine.dart';
import '../core/companion/daily_hunt/daily_hunt_models.dart';
import '../core/companion/daily_hunt/explorer_rank.dart';
import '../core/companion/save_slots/save_slot_models.dart';
import '../core/companion/trophies/trophy_models.dart';
import '../core/companion/trophies/trophy_notification_queue.dart';
import '../core/companion/world_pack/atlas_pack_indexer.dart';
import '../core/companion/world_pack/world_pack_engine.dart';
import '../core/companion/world_pack/world_pack_models.dart';
import '../models/atlas_chapter.dart';
import '../models/atlas_code.dart';
import '../models/atlas_contract.dart';
import '../models/atlas_gear.dart';
import '../models/atlas_pin.dart';
import '../models/atlas_progress.dart';
import '../models/atlas_safehouse.dart';
import '../models/atlas_spoiler.dart';
import '../models/atlas_taxonomy.dart';
import '../models/atlas_vehicle.dart';
import '../models/atlas_world_catalog.dart';
import '../services/atlas_repository.dart';
import '../services/atlas_search_engine.dart';
import '../services/atlas_world_settings.dart';
import '../services/data_sanitizer.dart';
import '../services/map_image_store.dart';
import '../services/schema_migration_service.dart';

export '../models/atlas_chapter.dart';
export '../models/atlas_code.dart';
export '../models/atlas_contract.dart';
export '../models/atlas_gear.dart';
export '../models/atlas_pin.dart';
export '../models/atlas_progress.dart';
export '../core/companion/save_slots/save_slot_models.dart';
export '../core/companion/world_pack/atlas_pack_indexer.dart';
export '../models/atlas_safehouse.dart';
export '../models/atlas_schema.dart';
export '../models/atlas_spoiler.dart';
export '../models/atlas_taxonomy.dart';
export '../models/atlas_vehicle.dart';
export '../models/atlas_world_catalog.dart';

final atlasStateProvider = ChangeNotifierProvider<AtlasState>(
  create: (_) {
    final state = AtlasState();
    unawaited(state.load());
    return state;
  },
);

class AtlasState extends ChangeNotifier {
  AtlasState({
    AtlasRepository? repository,
    Future<SharedPreferences> Function()? preferencesLoader,
    this._searchEngine = const AtlasSearchEngine(),
    MapImageStore? mapImages,
    int Function()? clock,
    this._trophyEvaluator = const TrophyEvaluator(),
  })  : _repository = repository ?? AtlasRepository(),
        _preferencesLoader =
            preferencesLoader ?? SharedPreferences.getInstance,
        _mapImages = mapImages ?? MapImageStore(),
        _clock = clock ?? _systemClock;

  final AtlasRepository _repository;
  final Future<SharedPreferences> Function() _preferencesLoader;
  final AtlasSearchEngine _searchEngine;
  final int Function() _clock;
  final TrophyEvaluator _trophyEvaluator;
  final TrophyNotificationQueue _trophyQueue = TrophyNotificationQueue();
  final Stopwatch _routeStopwatch = Stopwatch();
  DailyHuntEngine? _dailyHunt;
  final MapImageStore _mapImages;
  WorldPackEngine? _worldPacks;
  WorldPackData? _builtinPack;
  AtlasCatalog? _builtinCatalog;
  String _notes = '';
  String? _section;
  List<WorldPackData> _bundledPacks = const [];
  WorldPackData? _activeWorldPack;
  Uint8List? _activeMapImage;
  bool _onboardingCompleted = false;
  Map<String, int> _unlockedTrophies = const {};
  int _completedRoutes = 0;

  static int _systemClock() => DateTime.now().millisecondsSinceEpoch;
  static final _idleHunt = DailyHuntState(dateKey: '', tasks: const []);

  List<AtlasChapter> _chapters = const [];
  List<AtlasPin> _pins = const [];
  List<AtlasCode> _codes = const [];
  List<AtlasVehicle> _vehicles = const [];
  List<AtlasGear> _gear = const [];
  List<AtlasSafehouse> _safehouses = const [];
  List<AtlasContract> _contracts = const [];
  List<AtlasCharacter> _characters = const [];
  List<AtlasWorldEntry> _worldEntries = const [];
  List<AtlasTrophy> _trophies = const [];
  List<AtlasCollectibleSet> _collectibleSets = const [];
  List<AtlasWildlife> _wildlife = const [];
  AtlasGuideCatalog _guide = AtlasGuideCatalog(
    secrets: const [],
    districtGuides: const [],
    storyEndings: const [],
  );
  AtlasSearchIndex? _searchIndex;
  AtlasPackIndex _packIndex = AtlasPackIndex.empty;
  AtlasSavePlan _savePlan = AtlasSavePlan.empty();
  (AtlasPackIndex, int, Set<String>, List<AtlasPin>)? _nowOrNeverCache;
  (AtlasPackIndex, int, List<String>)? _sectionsCache;
  Set<String> _completedPinIds = const {};
  Set<String> _completedContractIds = const {};
  Set<String> _completedTrophyIds = const {};
  Set<String> _scannedWildlifeIds = const {};
  Map<String, int> _collectibleCounts = const {};
  List<String> _routePinIds = const [];
  String? _activeVehicleId;
  String? _activeSafehouseId;
  AtlasPin? _selectedPin;
  Set<String> _hiddenCategories = const {};
  bool _missableOnly = false;
  bool _hideCompleted = false;
  AtlasSpoilerLevel _mapSpoilerLevel = AtlasSpoilerLevel.hint;
  String? _districtFilter;
  String _query = '';
  static const _defaultChapter = 5;
  static const _defaultPlayerName = 'Montana';
  static const _defaultCompanionName = 'Begleitung';
  int _activeChapter = _defaultChapter;
  String _playerName = _defaultPlayerName;
  String _activeCompanionName = _defaultCompanionName;
  String? _activeCompanionId;
  bool _spoilerShieldEnabled = true;
  bool _movingScenes = true;
  String _worldTheme = atlasWorldThemes.first;
  String _weatherEffect = atlasWeatherEffects.first;
  String _avatarEmblem = atlasAvatarEmblems.first;
  int? _sessionEndEpochMs;
  double _viewportCenterX = 0.5;
  double _viewportCenterY = 0.5;
  bool _isLoading = false;
  Object? _error;
  bool _storageWritable = true;
  Future<void> _saveQueue = Future<void>.value();

  List<AtlasChapter> get chapters => _chapters;
  String get notes => _notes;
  String? get section => _section;
  String get worldSubtitle => activeWorldPack?.manifest.title ?? AppConfig.appSubtitle;
  Iterable<AtlasPin> get unlockedPins =>
      _pins.where((pin) => pin.chapterMin <= activeChapter);
  /// Codex sections in taxonomy order, including the featured categories.
  /// Cached per pack and chapter so `build()` never recomputes them.
  List<String> get sections {
    final cached = _sectionsCache;
    if (cached != null && identical(cached.$1, _packIndex) && cached.$2 == activeChapter) {
      return cached.$3;
    }
    final keys = {
      for (final pin in unlockedPins) pin.taxonomyKey,
      ...atlasFeaturedCategoryKeys,
    }.toList()
      ..sort(compareAtlasCategories);
    final result = List<String>.unmodifiable(keys.map(atlasCategoryLabel).toSet());
    _sectionsCache = (_packIndex, activeChapter, result);
    return result;
  }

  /// O(1) lookup tables of the active pack, built once on load.
  AtlasPackIndex get packIndex => _packIndex;

  /// All pins of the same building or interior as [pin], including [pin].
  List<AtlasPin> interiorSiblings(AtlasPin pin) => [
        for (final sibling in _packIndex.interiorGroup(pin.interiorGroupId))
          if (sibling.chapterMin <= activeChapter) sibling,
      ];

  /// „Jetzt noch holen“: open one-time interiors and chapter-limited entries
  /// of the active Story-Shield chapter.
  List<AtlasPin> get nowOrNeverPins {
    final cached = _nowOrNeverCache;
    if (cached != null &&
        identical(cached.$1, _packIndex) &&
        cached.$2 == activeChapter &&
        identical(cached.$3, _completedPinIds)) {
      return cached.$4;
    }
    final result = List<AtlasPin>.unmodifiable([
      for (final pin in _packIndex.pins)
        if (pin.availabilityType.isNowOrNever &&
            pin.chapterMin == activeChapter &&
            !_completedPinIds.contains(pin.id))
          pin,
    ]);
    _nowOrNeverCache = (_packIndex, activeChapter, _completedPinIds, result);
    return result;
  }

  /// 15-slot save plan and trading card sets of the active pack.
  AtlasSavePlan get savePlan => _savePlan;

  Future<bool> _writeSavePlan(AtlasSavePlan? next) async {
    if (next == null || !_storageWritable) return false;
    final id = activePackId;
    _savePlan = next;
    notifyListeners();
    final prefs = await _preferencesLoader();
    return prefs.setString(AppConfig.savePlanKey(id), next.encode());
  }

  /// „Speicherstand anlegen“ for [slot].
  Future<bool> recordSaveSlot(int slot) =>
      _writeSavePlan(_savePlan.record(slot, _clock()));

  Future<bool> toggleSaveSlotLock(int slot) =>
      _writeSavePlan(_savePlan.toggleLock(slot));

  Future<bool> setSaveSlotNote(int slot, String note) =>
      _writeSavePlan(_savePlan.setNote(slot, note));

  Future<bool> toggleTradingCardSet(int set) =>
      _writeSavePlan(_savePlan.toggleCardSet(set));

  void setSection(String? value) {
    _section = value;
    resetMapFilters(keepSection: true);
  }

  Future<bool> saveNotes(String value) async {
    if (!_storageWritable || value.length > 4000) return false;
    final id = activePackId;
    final prefs = await _preferencesLoader();
    if (!await prefs.setString(AppConfig.notesKey(id), value)) return false;
    if (activePackId == id) {
      _notes = value;
      notifyListeners();
    }
    return true;
  }
  List<AtlasPin> get pins => _pins;
  List<AtlasCode> get codes => _codes;
  AtlasPin? pinForCode(AtlasCode code) {
    final matches = unlockedPins.where((pin) =>
        pin.district == code.district &&
        (pin.safeCode == code.code ||
            ((pin.category == 'safe' || pin.category == 'stash') &&
                (pin.tip.contains(code.code) || pin.title == code.title))));
    return matches.length == 1 ? matches.first : null;
  }
  List<AtlasVehicle> get vehicles => mapVehicles;
  List<AtlasGear> get gear => _gear;
  List<AtlasSafehouse> get safehouses => mapSafehouses;
  List<AtlasContract> get contracts => _contracts;
  List<AtlasCharacter> get characters => _characters;
  List<AtlasWorldEntry> get worldEntries => _worldEntries;
  List<AtlasTrophy> get trophies => _trophies;
  List<AtlasCollectibleSet> get collectibleSets => _collectibleSets;
  List<AtlasWildlife> get wildlife => _wildlife;
  AtlasGuideCatalog get guide => _guide;
  Set<String> get completedPinIds => Set.unmodifiable(_completedPinIds);
  Set<String> get completedContractIds =>
      Set.unmodifiable(_completedContractIds);
  Set<String> get completedTrophyIds => Set.unmodifiable(_completedTrophyIds);
  Set<String> get scannedWildlifeIds => Set.unmodifiable(_scannedWildlifeIds);
  Map<String, int> get collectibleCounts =>
      Map.unmodifiable(_collectibleCounts);
  List<String> get routePinIds => List.unmodifiable(_routePinIds);
  AtlasPin? get selectedPin => _selectedPin;
  /// The single visible category after a „Nur“ selection, otherwise null.
  String? get categoryFilter {
    if (_hiddenCategories.isEmpty) return null;
    final visible = _allCategories.where((item) => !_hiddenCategories.contains(item));
    return visible.length == 1 ? visible.single : null;
  }

  Set<String> get hiddenCategories => Set.unmodifiable(_hiddenCategories);
  bool isCategoryVisible(String category) => !_hiddenCategories.contains(category);
  bool get missableOnly => _missableOnly;

  /// „Erledigte ausblenden“: discovered places leave the map.
  bool get hideCompleted => _hideCompleted;

  /// Discovered places of the active pack; shared by the map's
  /// `X / Y ENTDECKT` pill and the Checklist.
  int get discoveredPinCount =>
      _pins.where((pin) => _completedPinIds.contains(pin.id)).length;
  AtlasSpoilerLevel get mapSpoilerLevel =>
      _spoilerShieldEnabled ? _mapSpoilerLevel : AtlasSpoilerLevel.exact;
  Set<String> get _allCategories =>
      {..._packIndex.categories, ...atlasFeaturedCategoryKeys};
  String? get districtFilter => _districtFilter;
  String get query => _query;
  int get activeChapter => _spoilerShieldEnabled ? _activeChapter : 5;
  String get playerName => _playerName;
  String get activeCompanionName => _activeCompanionName;
  String? get activeCompanionId => _activeCompanionId;
  bool get spoilerShieldEnabled => _spoilerShieldEnabled;
  bool get movingScenes => _movingScenes;
  String get worldTheme => _worldTheme;
  String get weatherEffect => _weatherEffect;
  String get avatarEmblem => _avatarEmblem;
  int? get sessionEndEpochMs => _sessionEndEpochMs;
  bool get isLoading => _isLoading;
  Object? get error => _error;
  int get hiddenCount => _currentSearch.hiddenCount;
  int get dailyContractsCompleted => _completedContractIds.length;
  AtlasExplorerProgress get explorerProgress =>
      AtlasExplorerProgress.fromCounts(
        completedPins: _completedPinIds.length,
        dailyContractsCompleted: dailyContractsCompleted,
      );

  /// Today's hunt for the active world pack (UTC calendar day).
  DailyHuntState get dailyHuntState => _dailyHunt?.state ?? _idleHunt;
  int get explorerXp => explorerProgress.xp + dailyHuntState.totalHuntXp;
  ExplorerRank get explorerRank => ExplorerRank.fromXp(explorerXp);
  int get explorerLevel => explorerRank.level;
  String get explorerRankTitleDe => explorerRank.titleDe;
  TrophyNotificationQueue get trophyQueue => _trophyQueue;
  Set<String> get unlockedTrophyIds => Set.unmodifiable(_unlockedTrophies.keys);
  int get completedRouteCount => _completedRoutes;
  bool get onboardingCompleted => _onboardingCompleted;

  /// The installed custom pack in use, or `null` for the built-in world.
  WorldPackData? get activeWorldPack => _activeWorldPack;
  String get activeWorldPackId =>
      _activeWorldPack?.packId ?? AppConfig.builtinPackId;
  String get activePackId => activeWorldPackId;
  Uint8List? get activeCustomMapImageBytes => _activeMapImage;
  /// Packs shipped with the app; only imported overrides can be deleted.
  bool isBundledWorldPack(String packId) =>
      _bundledPacks.any((pack) => pack.packId == packId);
  bool canDeleteWorldPack(String packId) =>
      _worldPacks?.isInstalled(packId) ?? false;
  List<WorldPackData> get installedWorldPacks => [
        if (_builtinPack case final pack?) pack,
        ...?_worldPacks?.installedPacks,
      ];

  TrophyProgress get trophyProgress {
    final districts = <String, List<AtlasPin>>{};
    for (final pin in _pins) {
      (districts[pin.district] ??= []).add(pin);
    }
    return TrophyProgress(
      completedPins: _completedPinIds.length,
      clearedDistricts: districts.values
          .where((pins) => pins.every((pin) => _completedPinIds.contains(pin.id)))
          .length,
      crackedSafes: _pins
          .where((pin) => pin.category == 'safe' && _completedPinIds.contains(pin.id))
          .length,
      completedRoutes: _completedRoutes,
      huntStreakDays: dailyHuntState.streakDays,
      completionFraction: weightedCompletionFraction,
    );
  }

  List<AtlasVehicle> get mapVehicles => _vehicles;
  List<AtlasSafehouse> get mapSafehouses => _safehouses;

  AtlasVehicle? get activeVehicle => _findById(mapVehicles, _activeVehicleId);
  AtlasSafehouse? get activeSafehouse =>
      _findById(mapSafehouses, _activeSafehouseId);
  AtlasSafehouse? get selectedSafehouse => activeSafehouse;
  AtlasVehicle? get selectedVehicle => activeVehicle;

  AtlasPin? get nextRoutePin {
    for (final id in _routePinIds) {
      final pin = _findById(_pins, id);
      if (pin != null && !_completedPinIds.contains(id)) return pin;
    }
    final targets = radarPins;
    return targets.isEmpty ? null : targets.first;
  }

  List<AtlasPin> get radarPins {
    final openPins = _pins
        .where((pin) =>
            pin.chapterMin <= activeChapter &&
            !_completedPinIds.contains(pin.id))
        .toList();
    if (_routePinIds.isNotEmpty) {
      final queued = _routePinIds
          .map((id) => _findById(openPins, id))
          .whereType<AtlasPin>()
          .toList(growable: false);
      return List.unmodifiable(queued.take(3));
    }
    final originX = activeSafehouse?.x ?? _viewportCenterX;
    final originY = activeSafehouse?.y ?? _viewportCenterY;
    openPins.sort((first, second) {
      final firstDistance = _distanceSquared(first.x, first.y, originX, originY);
      final secondDistance =
          _distanceSquared(second.x, second.y, originX, originY);
      return firstDistance.compareTo(secondDistance);
    });
    return List.unmodifiable(openPins.take(3));
  }

  AtlasSearchResult get _currentSearch => _searchEngine.search(
      pins: _section == null
          ? _pins
          : _pins.where((pin) => pin.section == _section).toList(),
      query: _query,
      activeChapter: activeChapter,
      district: _districtFilter,
      excludedCategories: _hiddenCategories,
      missableOnly: _missableOnly,
    );

  List<AtlasPin> get searchResults {
    final visible = _currentSearch.visiblePins;
    if (!_hideCompleted) return visible;
    return List.unmodifiable(
      visible.where((pin) => !_completedPinIds.contains(pin.id)),
    );
  }

  List<AtlasPin> get visiblePins => searchResults;

  /// Filter drawer categories in taxonomy order, including the featured
  /// categories even before a pack fills them.
  List<String> get availableCategories => List.unmodifiable({
        for (final key in _packIndex.categories)
          if (_packIndex.byCategory(key).any((pin) => pin.chapterMin <= activeChapter))
            key,
        ...atlasFeaturedCategoryKeys,
      }.toList()
        ..sort(compareAtlasCategories));

  List<String> get availableDistricts =>
      _activeWorldPack?.districts ??
      _sortedUnique(
        _pins
            .where((pin) => pin.chapterMin <= activeChapter)
            .map((pin) => pin.district),
      );

  AtlasProgress get progress => AtlasProgress(
        completedPinIds: _completedPinIds,
        totalPins: _pins.length,
        completedContractIds: _completedContractIds,
        totalContracts: _contracts.length,
      );

  double get weightedCompletionFraction {
    final trophyWeight =
        _trophies.fold<int>(0, (total, trophy) => total + trophy.weight);
    final setWeight =
        _collectibleSets.fold<int>(0, (total, set) => total + set.targetCount);
    final totalWeight =
        _pins.length + _contracts.length + trophyWeight + setWeight;
    if (totalWeight == 0) return 0;
    final earnedTrophyWeight = _trophies
        .where((trophy) => _completedTrophyIds.contains(trophy.id))
        .fold<int>(0, (total, trophy) => total + trophy.weight);
    final earnedSetCount = _collectibleSets.fold<int>(
      0,
      (total, set) =>
          total +
          (_collectibleCounts[set.id] ?? 0)
              .clamp(0, set.targetCount)
              .toInt(),
    );
    return (_completedPinIds.length +
            _completedContractIds.length +
            earnedTrophyWeight +
            earnedSetCount) /
        totalWeight;
  }

  List<AtlasTrophy> get openMissableTrophies => _trophies
      .where((item) =>
          item.missable &&
          item.chapterMin <= activeChapter &&
          !_completedTrophyIds.contains(item.id))
      .toList(growable: false);

  List<AtlasGuideSecret> get openMissableSecrets => _guide.secrets
      .where((item) =>
          item.missable &&
          item.chapterMin <= activeChapter &&
          !_completedPinIds.contains(item.linkedPinId))
      .toList(growable: false);

  AtlasCatalogSearchResult get catalogSearchResult => searchCatalog(_query);

  AtlasCatalogSearchResult searchCatalog(String query) => _searchEngine.searchAll(
        index: _searchIndex ?? AtlasSearchIndex(const []),
        query: query,
        activeChapter: activeChapter,
      );

  List<AtlasSearchEntry> get allSearchResults =>
      catalogSearchResult.visibleEntries;
  int get allCatalogHiddenCount => catalogSearchResult.hiddenCount;

  double get routeDistanceKm {
    final target = nextRoutePin;
    if (target == null) return 0;
    final originX = activeSafehouse?.x ?? _viewportCenterX;
    final originY = activeSafehouse?.y ?? _viewportCenterY;
    final dx = (target.x - originX) * AppConfig.mapWidthKm;
    final dy = (target.y - originY) * AppConfig.mapHeightKm;
    return math.sqrt(dx * dx + dy * dy);
  }

  double get routeEtaMinutes => atlasTravelTimeMinutes(
        routeDistanceKm,
        activeVehicle?.topSpeedKmh ?? 45,
      ).toDouble();

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _bundledPacks = await _repository.loadBundledWorldPacks();
      if (_bundledPacks.isEmpty) {
        final catalog = _builtinCatalog = await _repository.loadCatalog();
        _builtinPack = WorldPackData(
          manifest: const WorldPackManifest(
            packId: AppConfig.builtinPackId,
            title: 'Standard-Atlas',
            author: 'DuKennstMich030',
            version: AppConfig.appVersion,
            attribution: AppConfig.appName,
            themeAccentHex: '#E8C15E',
          ),
          districts: _sortedUnique(catalog.pins.map((pin) => pin.district)),
          pins: catalog.pins,
          safeCodes: catalog.codes,
        );
      }
      await _loadPreferences();
      _queueCompanionSave();
    } catch (error) {
      _error = error;
    } finally {
      _isLoading = false;
      _refreshSelection();
      notifyListeners();
    }
  }

  void _bindCatalog(AtlasCatalog catalog) {
    _chapters = catalog.chapters;
    _pins = catalog.pins;
    _codes = catalog.codes;
    _vehicles = catalog.vehicles;
    _gear = catalog.gear;
    _safehouses = catalog.safehouses;
    _contracts = catalog.contracts;
    _characters = catalog.characters;
    _worldEntries = catalog.worldEntries;
    _trophies = catalog.trophies;
    _collectibleSets = catalog.collectibleSets;
    _wildlife = catalog.wildlife;
    _guide = catalog.guide;
  }

  Future<void> _loadPreferences() async {
    _dailyHunt = null;
    _worldPacks = null;
    _activeWorldPack = null;
    _activeMapImage = null;
    _unlockedTrophies = const {};
    _completedRoutes = 0;
    try {
      final preferences = await _preferencesLoader();
      final storage = SchemaMigrationService(preferences);
      _onboardingCompleted =
          storage.read<bool>(AppConfig.onboardingCompletedKey) ?? false;
      _storageWritable = false;
      final sanitizer = DataSanitizer(preferences);
      await sanitizer.applyBundledDefault(_bundledPacks.firstOrNull?.packId);
      if (!await storage.migrate()) {
        throw const FormatException(
          'Der Spielstand konnte nicht aktualisiert werden.',
        );
      }
      _storageWritable = true;
      await sanitizer.sanitize(
        knownPinIds: {
          if (_builtinPack case final pack?)
            AppConfig.builtinPackId: {for (final pin in pack.pins) pin.id},
          for (final pack in _bundledPacks)
            pack.packId: {for (final pin in pack.pins) pin.id},
        },
        protectedPackIds: const {AppConfig.builtinPackId},
      );
      _worldPacks = WorldPackEngine(preferences, bundledPacks: _bundledPacks);
      final engine = _worldPacks!;
      if (engine.activeCustomPack == null && _builtinPack == null &&
          !await engine.switchPack(engine.fallbackPackId)) {
        throw const FormatException('Die Standardwelt konnte nicht geladen werden.');
      }
      final active = engine.activeCustomPack;
      _bindCatalog(active == null ? _builtinCatalog! : AtlasCatalog.fromPack(active));
      final validContractIds = _contracts.map((contract) => contract.id).toSet();
      final validTrophyIds = _trophies.map((trophy) => trophy.id).toSet();
      final validWildlifeIds = _wildlife.map((item) => item.id).toSet();
      final validCollectibleIds =
          _collectibleSets.map((set) => set.id).toSet();

      _completedContractIds = storage
          .readIds(AppConfig.completedContractIdsPreferenceKey)
          .where(validContractIds.contains)
          .toSet();
      _completedTrophyIds = storage
          .readIds(AppConfig.completedTrophyIdsPreferenceKey)
          .where(validTrophyIds.contains)
          .toSet();
      _scannedWildlifeIds = storage
          .readIds(AppConfig.scannedWildlifeIdsPreferenceKey)
          .where(validWildlifeIds.contains)
          .toSet();
      final decodedCounts = storage.readJson<Map<String, Object?>>(
        AppConfig.collectibleCountsPreferenceKey,
      );
      _collectibleCounts = const {};
      if (decodedCounts != null) {
        _collectibleCounts = Map.unmodifiable({
          for (final entry in decodedCounts.entries)
            if (validCollectibleIds.contains(entry.key) &&
                entry.value is int)
              entry.key: (entry.value as int)
                  .clamp(
                    0,
                    _collectibleSets
                        .firstWhere((set) => set.id == entry.key)
                        .targetCount,
                  )
                  .toInt(),
        });
      }

      final requestedChapter =
          storage.read<int>(AppConfig.activeChapterPreferenceKey) ?? _defaultChapter;
      _activeChapter = _clampChapter(requestedChapter);
      _activeVehicleId =
          storage.read<String>(AppConfig.activeVehiclePreferenceKey);
      _activeSafehouseId =
          storage.read<String>(AppConfig.activeSafehousePreferenceKey);
      _playerName = _validPlayerName(
        storage.read<String>(AppConfig.playerNamePreferenceKey),
      );
      _activeCompanionName = _validPlayerName(
        storage.read<String>(AppConfig.activeCompanionNamePreferenceKey),
        fallback: _defaultCompanionName,
      );
      final companionId =
          storage.read<String>(AppConfig.activeCompanionIdPreferenceKey);
      _activeCompanionId = _characters.any((item) => item.id == companionId)
          ? companionId
          : null;
      if (_activeCompanionId != null) {
        _activeCompanionName = _characters
            .firstWhere((item) => item.id == _activeCompanionId)
            .name;
      }
      _spoilerShieldEnabled =
          storage.read<bool>(AppConfig.spoilerShieldPreferenceKey) ?? true;
      _mapSpoilerLevel = AtlasSpoilerLevel.fromIndex(
        preferences.get(AppConfig.mapSpoilerLevelPreferenceKey),
      );
      _movingScenes = storage.read<bool>(AppConfig.movingScenesPreferenceKey) ?? true;
      _worldTheme = _validChoice(
        storage.read<String>(AppConfig.worldThemePreferenceKey),
        atlasWorldThemes,
      );
      _weatherEffect = _validChoice(
        storage.read<String>(AppConfig.weatherEffectPreferenceKey),
        atlasWeatherEffects,
      );
      _avatarEmblem = _validChoice(
        storage.read<String>(AppConfig.avatarEmblemPreferenceKey),
        atlasAvatarEmblems,
      );
      _sessionEndEpochMs = validEpochMs(
        preferences.get(AppConfig.sessionEndEpochMsPreferenceKey),
      );
      _unlockedTrophies = _readUnlockedTrophies(storage);
      _completedRoutes = (storage.read<int>(AppConfig.completedRoutesPreferenceKey) ?? 0)
          .clamp(0, 1000000)
          .toInt();
      await _restoreWorldPack(storage);
    } on FormatException {
      rethrow;
    } catch (error) {
      debugPrint('ATLAS 030 preference load failed: ${error.runtimeType}');
      _completedPinIds = <String>{};
      _completedContractIds = <String>{};
      _routePinIds = const [];
      _activeVehicleId = null;
      _activeSafehouseId = null;
      _activeChapter = _defaultChapter;
    }
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void setViewportCenter(double x, double y) {
    if ((x - _viewportCenterX).abs() < 0.02 &&
        (y - _viewportCenterY).abs() < 0.02) {
      return;
    }
    _viewportCenterX = x.clamp(0.0, 1.0).toDouble();
    _viewportCenterY = y.clamp(0.0, 1.0).toDouble();
    if (activeSafehouse == null) notifyListeners();
  }

  void setActiveChapter(int chapter) {
    final next = _clampChapter(chapter);
    if (next == _activeChapter && _spoilerShieldEnabled) return;
    _spoilerShieldEnabled = true;
    _activeChapter = next;
    if (!sections.contains(_section)) _section = null;
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void setPlayerName(String value) {
    final next = _validPlayerName(value);
    if (_playerName == next) return;
    _playerName = next;
    _persist();
    notifyListeners();
  }

  void setWorldTheme(String value) {
    if (!atlasWorldThemes.contains(value) || _worldTheme == value) return;
    _worldTheme = value;
    _persist();
    notifyListeners();
  }

  void setActiveCompanionName(String value) {
    final next = _validPlayerName(value, fallback: _defaultCompanionName);
    if (_activeCompanionName == next && _activeCompanionId == null) return;
    _activeCompanionId = null;
    _activeCompanionName = next;
    _persist();
    notifyListeners();
  }

  bool setActiveCompanion(String id) {
    final companion = _findById(_characters, id);
    if (companion == null || companion.chapterMin > activeChapter) return false;
    _activeCompanionId = companion.id;
    _activeCompanionName = companion.name;
    _persist();
    notifyListeners();
    return true;
  }

  void setSpoilerShieldEnabled(bool value) {
    if (_spoilerShieldEnabled == value) return;
    _spoilerShieldEnabled = value;
    if (value) _mapSpoilerLevel = AtlasSpoilerLevel.hint;
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void setMapSpoilerLevel(AtlasSpoilerLevel level) {
    if (mapSpoilerLevel == level) return;
    _spoilerShieldEnabled = true;
    _mapSpoilerLevel = level;
    _persist();
    notifyListeners();
  }

  void focusPin(String id) {
    final pin = _findById(_pins, id);
    if (pin == null) return;
    _query = '';
    _section = null;
    _hiddenCategories = const {};
    _missableOnly = false;
    _districtFilter = null;
    if (pin.chapterMin > activeChapter) return;
    _selectedPin = pin;
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void toggleTrophyCompleted(String id) {
    final trophy = _findById(_trophies, id);
    if (trophy == null || trophy.chapterMin > activeChapter) return;
    final updated = Set<String>.from(_completedTrophyIds);
    if (!updated.add(id)) updated.remove(id);
    _completedTrophyIds = Set.unmodifiable(updated);
    _evaluateTrophies();
    _persist();
    notifyListeners();
  }

  void setCollectibleCount(String id, int count) {
    final set = _findById(_collectibleSets, id);
    if (set == null || set.chapterMin > activeChapter) return;
    final next = count.clamp(0, set.targetCount).toInt();
    if ((_collectibleCounts[id] ?? 0) == next) return;
    _collectibleCounts = Map.unmodifiable({..._collectibleCounts, id: next});
    _evaluateTrophies();
    _persist();
    notifyListeners();
  }

  void toggleWildlifeScanned(String id) {
    final item = _findById(_wildlife, id);
    if (item == null || item.chapterMin > activeChapter) return;
    final updated = Set<String>.from(_scannedWildlifeIds);
    if (!updated.add(id)) updated.remove(id);
    _scannedWildlifeIds = Set.unmodifiable(updated);
    _persist();
    notifyListeners();
  }

  void setMovingScenes(bool value) {
    if (_movingScenes == value) return;
    _movingScenes = value;
    _persist();
    notifyListeners();
  }

  void setWeatherEffect(String value) {
    if (!atlasWeatherEffects.contains(value) || _weatherEffect == value) {
      return;
    }
    _weatherEffect = value;
    _persist();
    notifyListeners();
  }

  void setAvatarEmblem(String value) {
    if (!atlasAvatarEmblems.contains(value) || _avatarEmblem == value) return;
    _avatarEmblem = value;
    _persist();
    notifyListeners();
  }

  void setSessionEndEpochMs(int? value) {
    if (_sessionEndEpochMs == value) return;
    _sessionEndEpochMs = value;
    _persist();
    notifyListeners();
  }

  /// `null` shows every category; a value shows only that one („Nur“).
  void setCategoryFilter(String? value) {
    _section = null;
    final next = _cleanFilter(value);
    final hidden = next == null
        ? const <String>{}
        : Set<String>.unmodifiable(_allCategories.difference({next}));
    if (setEquals(_hiddenCategories, hidden)) return;
    _hiddenCategories = hidden;
    notifyListeners();
  }

  void toggleCategoryVisible(String category) {
    _section = null;
    final hidden = {..._hiddenCategories};
    if (!hidden.remove(category)) hidden.add(category);
    _hiddenCategories = Set.unmodifiable(hidden);
    notifyListeners();
  }

  void setHideCompleted(bool value) {
    if (_hideCompleted == value) return;
    _hideCompleted = value;
    notifyListeners();
  }

  void setMissableOnly(bool value) {
    if (_missableOnly == value) return;
    _missableOnly = value;
    notifyListeners();
  }

  void resetMapFilters({bool keepSection = false}) {
    if (!keepSection) _section = null;
    _hiddenCategories = const {};
    _missableOnly = false;
    _districtFilter = null;
    notifyListeners();
  }

  void setDistrictFilter(String? value) {
    final next = _cleanFilter(value);
    if (_districtFilter == next) return;
    _districtFilter = next;
    notifyListeners();
  }

  void selectPin(AtlasPin? pin) {
    final next = pin == null ? null : _findById(_pins, pin.id);
    if (next != null && next.chapterMin > activeChapter) return;
    if (_selectedPin?.id == next?.id) return;
    _selectedPin = next;
    notifyListeners();
  }

  void setActiveVehicle(String? id) {
    final next = id == null ? null : _findById(mapVehicles, id);
    if (id != null && (next == null || next.chapterMin > activeChapter)) {
      return;
    }
    if (_activeVehicleId == next?.id) return;
    _activeVehicleId = next?.id;
    _persist();
    notifyListeners();
  }

  void setActiveSafehouse(String? id) {
    final next = id == null ? null : _findById(mapSafehouses, id);
    if (id != null && (next == null || next.chapterMin > activeChapter)) {
      return;
    }
    if (_activeSafehouseId == next?.id) return;
    _activeSafehouseId = next?.id;
    _persist();
    notifyListeners();
  }

  void togglePinCompleted(String id) {
    final pin = _findById(_pins, id);
    if (pin == null || pin.chapterMin > activeChapter) return;
    final updated = Set<String>.from(_completedPinIds);
    final newlyCompleted = updated.add(id);
    var routeFinished = false;
    if (!newlyCompleted) {
      updated.remove(id);
    } else {
      final hadRoute = _routePinIds.isNotEmpty;
      _routePinIds = List.unmodifiable(
        _routePinIds.where((routeId) => routeId != id),
      );
      routeFinished = hadRoute && _routePinIds.isEmpty;
    }
    _completedPinIds = Set.unmodifiable(updated);
    if (newlyCompleted) {
      _recordCompletion(pinId: id, routeFinished: routeFinished);
    }
    _evaluateTrophies();
    _persist();
    notifyListeners();
  }

  void toggleContractCompleted(String id) {
    final contract = _findById(_contracts, id);
    if (contract == null || contract.chapterMin > activeChapter) return;
    final updated = Set<String>.from(_completedContractIds);
    if (!updated.add(id)) updated.remove(id);
    _completedContractIds = Set.unmodifiable(updated);
    _evaluateTrophies();
    _persist();
    notifyListeners();
  }

  bool addRoutePin(String id) {
    final pin = _findById(_pins, id);
    if (pin == null ||
        pin.chapterMin > activeChapter ||
        _completedPinIds.contains(id) ||
        _routePinIds.contains(id) ||
        _routePinIds.length >= AppConfig.maxRouteStops) {
      return false;
    }
    if (_routePinIds.isEmpty) {
      // The speedrun timer is monotonic and only runs for routes planned now.
      _routeStopwatch
        ..reset()
        ..start();
    }
    _routePinIds = List.unmodifiable([..._routePinIds, id]);
    _persist();
    notifyListeners();
    return true;
  }

  void removeRoutePin(String id) {
    final updated = _routePinIds.where((routeId) => routeId != id).toList();
    if (updated.length == _routePinIds.length) return;
    _routePinIds = List.unmodifiable(updated);
    if (_routePinIds.isEmpty) {
      _routeStopwatch
        ..stop()
        ..reset();
    }
    _persist();
    notifyListeners();
  }

  void completeNextRoutePin() {
    final target = nextRoutePin;
    if (target == null) return;
    final completedId = target.id;
    final hadRoute = _routePinIds.isNotEmpty;
    _routePinIds = List.unmodifiable(
      _routePinIds.where((id) => id != completedId),
    );
    _completedPinIds = Set.unmodifiable({..._completedPinIds, completedId});
    _recordCompletion(
      pinId: completedId,
      routeFinished: hadRoute && _routePinIds.isEmpty,
    );
    _evaluateTrophies();
    _persist();
    notifyListeners();
  }

  /// Applies the map focus for a hunt task and returns a pin to zoom to for
  /// route tasks.
  String? focusDailyHuntTask(DailyHuntTask task) {
    _section = null;
    _query = '';
    _hiddenCategories = const {};
    _missableOnly = false;
    _districtFilter = null;
    String? targetPinId;
    switch (task.type) {
      case DailyHuntType.exploreDistrict:
        _districtFilter = _cleanFilter(task.targetDistrictId);
      case DailyHuntType.categoryStreak:
        final category = _cleanFilter(task.targetCategory);
        if (category != null) {
          _hiddenCategories =
              Set.unmodifiable(_allCategories.difference({category}));
        }
      case DailyHuntType.completeRoute:
      case DailyHuntType.speedrunTarget:
        targetPinId = nextRoutePin?.id;
    }
    _refreshSelection();
    notifyListeners();
    return targetPinId;
  }

  void _recordCompletion({required String pinId, required bool routeFinished}) {
    int? elapsedSeconds;
    if (routeFinished) {
      _completedRoutes = (_completedRoutes + 1).clamp(0, 1000000).toInt();
      if (_routeStopwatch.isRunning) {
        elapsedSeconds = math.max(
          1,
          (_routeStopwatch.elapsedMicroseconds / Duration.microsecondsPerSecond)
              .ceil(),
        );
      }
      _routeStopwatch
        ..stop()
        ..reset();
    }
    final hunt = _dailyHunt;
    if (hunt == null) return;
    final now = _clock();
    hunt.recordPinCompleted(pinId, nowEpochMs: now);
    if (routeFinished) {
      hunt.recordRouteCompleted(nowEpochMs: now);
      hunt.recordSpeedrunCheck(nowEpochMs: now, elapsedSeconds: elapsedSeconds);
    }
  }

  void _evaluateTrophies() {
    if (_dailyHunt == null) return;
    final events = _trophyEvaluator.evaluate(
      progress: trophyProgress,
      alreadyUnlockedIds: _unlockedTrophies.keys.toSet(),
      nowEpochMs: _clock(),
    );
    if (events.isEmpty) return;
    _unlockedTrophies = Map.unmodifiable({
      ..._unlockedTrophies,
      for (final event in events) event.trophy.id: event.unlockedAtEpochMs,
    });
    _trophyQueue.enqueueAll(events);
  }

  Future<bool> completeOnboarding() async {
    final preferences = await _preferencesLoader();
    if (!SchemaMigrationService(preferences).canWrite ||
        !await preferences.setBool(AppConfig.onboardingCompletedKey, true)) {
      return false;
    }
    _onboardingCompleted = true;
    notifyListeners();
    return true;
  }

  Future<void> _restoreWorldPack(SchemaMigrationService storage) async {
    final engine = _worldPacks!;
    final custom = engine.activeCustomPack;
    final pack = custom ?? _builtinPack!;
    final image = await _mapImages.read(pack.packId);
    _activeWorldPack = custom;
    _section = null;
    _notes = storage.read<String>(AppConfig.notesKey(pack.packId)) ?? '';
    _activeMapImage = image;
    _pins = pack.pins;
    _codes = pack.safeCodes;
    _activeVehicleId = _validVehicleId(_activeVehicleId, activeChapter);
    _activeSafehouseId = _validSafehouseId(_activeSafehouseId, activeChapter);
    _packIndex = AtlasPackIndexer.build(_pins, _codes);
    _savePlan = AtlasSavePlan.decode(
      storage.read<String>(AppConfig.savePlanKey(pack.packId)),
    );
    final validIds = _pins.map((pin) => pin.id).toSet();
    _completedPinIds = engine.completedPinIds.where(validIds.contains).toSet();
    _selectedPin = null;
    _hiddenCategories = const {};
    _missableOnly = false;
    _districtFilter = null;
    _query = '';
    _routeStopwatch
      ..stop()
      ..reset();
    _routePinIds = _validRoute(
      storage.readIds(AppConfig.packRouteKey(pack.packId)),
    );
    final searchCatalog = AtlasCatalog(
      chapters: _chapters,
      pins: _pins,
      codes: _codes,
      vehicles: _vehicles,
      gear: _gear,
      safehouses: _safehouses,
      contracts: _contracts,
      characters: _characters,
      worldEntries: _worldEntries,
      trophies: _trophies,
      collectibleSets: _collectibleSets,
      wildlife: _wildlife,
      guide: _guide,
    );
    _searchIndex = custom == null
        ? _searchEngine.buildIndex(searchCatalog)
        : _searchEngine.buildWorldPackIndex(searchCatalog);
    _dailyHunt = DailyHuntEngine.restore(
      preferences: storage.preferences,
      packId: pack.packId,
      pins: _pins,
      completedPinIds: _completedPinIds,
    )..refresh(nowEpochMs: _clock());
  }

  Future<void> _refreshWorldPacks(String changedId) async {
    if (activePackId == changedId || activePackId != _worldPacks!.activePackId) {
      await _loadPreferences();
      _queueCompanionSave();
    }
    notifyListeners();
  }

  Future<bool> switchWorldPack(String packId) async {
    if (packId == AppConfig.builtinPackId && _builtinPack == null) return false;
    await flushPendingSaves();
    final engine = _worldPacks;
    if (engine == null || !await engine.switchPack(packId)) return false;
    await _refreshWorldPacks(packId);
    return true;
  }

  Future<WorldPackValidationResult> importWorldPackJson(String rawJson) async {
    await flushPendingSaves();
    final engine = _worldPacks;
    if (engine == null) {
      return WorldPackValidationResult(
        errors: ['Der Paketspeicher ist nicht verfügbar.'],
      );
    }
    final result = await engine.installPack(rawJson);
    if (result.isValid) await _refreshWorldPacks(result.pack!.packId);
    return result;
  }

  String? exportWorldPackJson(String packId) {
    // Export a reusable copy without the reserved built-in ID.
    if (packId == AppConfig.builtinPackId) {
      return _builtinPack?.exportJson(copyId: 'atlas_030_copy');
    }
    return _worldPacks?.exportPack(packId);
  }

  Future<bool> deleteWorldPack(String packId) async {
    await flushPendingSaves();
    final engine = _worldPacks;
    if (engine == null || packId == AppConfig.builtinPackId) return false;
    final deleted = await engine.deletePack(packId);
    await _refreshWorldPacks(packId);
    if (deleted) await _mapImages.clear(packId);
    return deleted;
  }

  void _checkImageTarget(String packId) {
    if (!_storageWritable ||
        !installedWorldPacks.any((pack) => pack.packId == packId)) {
      throw const FormatException('Das Weltpaket kann nicht geändert werden.');
    }
  }

  Future<void> setCustomMapImage(String packId, Uint8List bytes) async {
    _checkImageTarget(packId);
    await _mapImages.write(packId, bytes);
    if (packId == activePackId) {
      _activeMapImage = bytes;
      notifyListeners();
    }
  }

  Future<void> clearCustomMapImage(String packId) async {
    _checkImageTarget(packId);
    await _mapImages.clear(packId);
    if (packId == activePackId) {
      _activeMapImage = null;
      notifyListeners();
    }
  }

  static Map<String, int> _readUnlockedTrophies(SchemaMigrationService storage) {
    final known = {for (final trophy in TrophyEvaluator.catalog) trophy.id};
    final entries = storage.readJson<List<Object?>>(
      AppConfig.unlockedTrophiesPreferenceKey,
    );
    final unlocked = <String, int>{};
    for (final entry in entries ?? const <Object?>[]) {
      if (entry is String && known.contains(entry)) {
        unlocked.putIfAbsent(entry, () => 0);
      } else if (entry is Map) {
        final id = entry['id'];
        if (id is String && known.contains(id)) {
          unlocked[id] = validEpochMs(entry['unlockedAtEpochMs']) ?? 0;
        }
      }
    }
    return Map.unmodifiable(unlocked);
  }

  String _encodeUnlockedTrophies() {
    final entries = _unlockedTrophies.entries.toList()
      ..sort((a, b) => a.value != b.value
          ? a.value.compareTo(b.value)
          : a.key.compareTo(b.key));
    return jsonEncode([
      for (final entry in entries)
        {'id': entry.key, 'unlockedAtEpochMs': entry.value},
    ]);
  }

  void _queueCompanionSave() {
    final hunt = _dailyHunt;
    if (!_storageWritable || hunt == null) return;
    _saveQueue = _saveQueue
        .then((_) async {
          await hunt.save(await _preferencesLoader());
        })
        .catchError((Object error) {
          debugPrint('ATLAS 030 daily hunt save failed: ${error.runtimeType}');
        });
    unawaited(_saveQueue);
  }

  static double _distanceSquared(
    double x,
    double y,
    double originX,
    double originY,
  ) {
    final dx = x - originX;
    final dy = y - originY;
    return dx * dx + dy * dy;
  }

  Future<String> exportBackup() async {
    return const JsonEncoder.withIndent('  ').convert({
      'version': AppConfig.backupVersion,
      'notes': _notes,
      'activeChapter': activeChapter,
      'activeVehicleId': _activeVehicleId,
      'activeSafehouseId': _activeSafehouseId,
      'completedPinIds': (_completedPinIds.toList()..sort()),
      'completedContractIds': (_completedContractIds.toList()..sort()),
      'routePinIds': _routePinIds,
      'playerName': _playerName,
      'activeCompanionName': _activeCompanionName,
      'activeCompanionId': _activeCompanionId,
      'completedTrophyIds': (_completedTrophyIds.toList()..sort()),
      'collectibleCounts': _collectibleCounts,
      'scannedWildlifeIds': (_scannedWildlifeIds.toList()..sort()),
      'spoilerShieldEnabled': _spoilerShieldEnabled,
      'movingScenes': _movingScenes,
      'worldTheme': _worldTheme,
      'weatherEffect': _weatherEffect,
      'avatarEmblem': _avatarEmblem,
      'sessionEndEpochMs': _sessionEndEpochMs,
    });
  }

  Future<void> importBackup(String source) async {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Backup must be a JSON object.');
    }
    final backup = Map<String, Object?>.from(decoded);
    const requiredKeys = {
      'version',
      'activeChapter',
      'activeVehicleId',
      'activeSafehouseId',
      'completedPinIds',
      'completedContractIds',
      'routePinIds',
    };
    const optionalKeys = {
      'notes',
      'playerName',
      'activeCompanionName',
      'movingScenes',
      'worldTheme',
      'weatherEffect',
      'avatarEmblem',
      'sessionEndEpochMs',
      'activeCompanionId',
      'completedTrophyIds',
      'collectibleCounts',
      'scannedWildlifeIds',
      'spoilerShieldEnabled',
    };
    if (backup.keys.toSet().difference({...requiredKeys, ...optionalKeys}).isNotEmpty ||
        requiredKeys.difference(backup.keys.toSet()).isNotEmpty) {
      throw const FormatException('Backup has an invalid schema.');
    }
    if (backup['version'] is! int ||
        backup['version'] != AppConfig.backupVersion) {
      throw const FormatException('Unsupported backup version.');
    }

    final activeChapterValue = backup['activeChapter'];
    if (activeChapterValue is! int ||
        activeChapterValue < 1 ||
        activeChapterValue > _chapters.length) {
      throw const FormatException('Backup activeChapter is out of range.');
    }
    final completedPinList = _readIdList(backup, 'completedPinIds');
    final completedContractList =
        _readIdList(backup, 'completedContractIds');
    final routeList = _readIdList(backup, 'routePinIds');
    final validPinIds = _pins.map((pin) => pin.id).toSet();
    final validContractIds = _contracts.map((contract) => contract.id).toSet();
    final validTrophyIds = _trophies.map((trophy) => trophy.id).toSet();
    final validWildlifeIds = _wildlife.map((item) => item.id).toSet();
    final validSetById = {
      for (final set in _collectibleSets) set.id: set,
    };
    if (!validPinIds.containsAll(completedPinList) ||
        !validContractIds.containsAll(completedContractList)) {
      throw const FormatException('Backup contains unknown completion ids.');
    }
    final completedTrophyList = backup.containsKey('completedTrophyIds')
        ? _readIdList(backup, 'completedTrophyIds')
        : _completedTrophyIds.toList();
    final scannedWildlifeList = backup.containsKey('scannedWildlifeIds')
        ? _readIdList(backup, 'scannedWildlifeIds')
        : _scannedWildlifeIds.toList();
    if (!validTrophyIds.containsAll(completedTrophyList) ||
        !validWildlifeIds.containsAll(scannedWildlifeList)) {
      throw const FormatException('Backup contains unknown tracker ids.');
    }
    final importedCounts = backup.containsKey('collectibleCounts')
        ? _validatedCollectibleCounts(backup['collectibleCounts'], validSetById)
        : Map<String, int>.from(_collectibleCounts);
    if (routeList.length > AppConfig.maxRouteStops ||
        !validPinIds.containsAll(routeList) ||
        routeList.any((id) => _findById(_pins, id)!.chapterMin > activeChapterValue)) {
      throw const FormatException('Backup route is invalid for this chapter.');
    }

    final importedChapter = activeChapterValue;
    final importedVehicleId = _optionalString(backup['activeVehicleId']);
    final importedSafehouseId = _optionalString(backup['activeSafehouseId']);
    final importedValidVehicle =
        _validVehicleId(importedVehicleId, importedChapter);
    final importedValidSafehouse =
        _validSafehouseId(importedSafehouseId, importedChapter);
    if (importedVehicleId != null && importedValidVehicle == null) {
      throw const FormatException('Backup vehicle is unknown or locked.');
    }
    if (importedSafehouseId != null && importedValidSafehouse == null) {
      throw const FormatException('Backup safehouse is unknown or locked.');
    }
    final importedName = backup.containsKey('playerName')
        ? _validatedBackupName(backup['playerName'])
        : _playerName;
    final importedCompanion = backup.containsKey('activeCompanionName')
        ? _validatedBackupName(backup['activeCompanionName'], key: 'activeCompanionName')
        : _activeCompanionName;
    final importedCompanionId =
        backup.containsKey('activeCompanionId')
            ? _optionalString(backup['activeCompanionId'])
            : _activeCompanionId;
    if (importedCompanionId != null &&
        !_characters.any((item) =>
            item.id == importedCompanionId &&
            item.chapterMin <= importedChapter)) {
      throw const FormatException('Backup companion is unknown.');
    }
    final importedSpoilerShield = backup.containsKey('spoilerShieldEnabled')
        ? backup['spoilerShieldEnabled']
        : _spoilerShieldEnabled;
    if (importedSpoilerShield is! bool) {
      throw const FormatException('Backup spoilerShieldEnabled must be boolean.');
    }
    final importedMotion = backup.containsKey('movingScenes')
        ? backup['movingScenes']
        : _movingScenes;
    if (importedMotion is! bool) {
      throw const FormatException('Backup movingScenes must be a boolean.');
    }
    final importedTheme = _validatedBackupChoice(
      backup,
      'worldTheme',
      atlasWorldThemes,
      _worldTheme,
    );
    final importedWeather = _validatedBackupChoice(
      backup,
      'weatherEffect',
      atlasWeatherEffects,
      _weatherEffect,
    );
    final importedAvatar = _validatedBackupChoice(
      backup,
      'avatarEmblem',
      atlasAvatarEmblems,
      _avatarEmblem,
    );
    final importedSessionEnd = backup.containsKey('sessionEndEpochMs')
        ? _validatedBackupTimestamp(backup['sessionEndEpochMs'])
        : _sessionEndEpochMs;

    if (backup.containsKey('notes')) {
      final notes = backup['notes'];
      if (notes is! String || !await saveNotes(notes)) {
        throw const FormatException('Die Notizen konnten nicht übernommen werden.');
      }
    }
    _activeChapter = importedChapter;
    _completedPinIds = Set.unmodifiable(completedPinList);
    _completedContractIds = Set.unmodifiable(completedContractList);
    _activeVehicleId = importedValidVehicle;
    _activeSafehouseId = importedValidSafehouse;
    _playerName = importedName;
    _activeCompanionName = importedCompanion;
    _activeCompanionId = importedCompanionId;
    if (importedCompanionId != null) {
      _activeCompanionName = _characters
          .firstWhere((item) => item.id == importedCompanionId)
          .name;
    }
    _completedTrophyIds = Set.unmodifiable(completedTrophyList);
    _collectibleCounts = Map.unmodifiable(importedCounts);
    _scannedWildlifeIds = Set.unmodifiable(scannedWildlifeList);
    _spoilerShieldEnabled = importedSpoilerShield;
    _movingScenes = importedMotion;
    _worldTheme = importedTheme;
    _weatherEffect = importedWeather;
    _avatarEmblem = importedAvatar;
    _sessionEndEpochMs = importedSessionEnd;
    _routePinIds = List.unmodifiable(
      routeList.where((id) => !completedPinList.contains(id)),
    );
    _routeStopwatch
      ..stop()
      ..reset();
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void _refreshSelection() {
    // A filter that leaves no unlocked category visible is reset.
    if (_hiddenCategories.isNotEmpty &&
        availableCategories.every(_hiddenCategories.contains)) {
      _hiddenCategories = const {};
    }
    if (_districtFilter != null &&
        !availableDistricts.contains(_districtFilter)) {
      _districtFilter = null;
    }
    if (_selectedPin != null &&
        (_selectedPin!.chapterMin > activeChapter ||
            !_pins.any((pin) => pin.id == _selectedPin!.id))) {
      _selectedPin = null;
    }
    _activeVehicleId = _validVehicleId(_activeVehicleId, activeChapter);
    _activeSafehouseId = _validSafehouseId(
      _activeSafehouseId,
      activeChapter,
    );
    _routePinIds = _validRoute(_routePinIds, chapter: activeChapter);
  }

  List<String> _validRoute(List<String> requested, {int? chapter}) {
    final maxChapter = chapter ?? activeChapter;
    final validIds = _pins
        .where((pin) => pin.chapterMin <= maxChapter)
        .map((pin) => pin.id)
        .toSet();
    final unique = <String>[];
    for (final id in requested) {
      if (validIds.contains(id) &&
          !_completedPinIds.contains(id) &&
          !unique.contains(id)) {
        unique.add(id);
      }
      if (unique.length == AppConfig.maxRouteStops) break;
    }
    return List.unmodifiable(unique);
  }

  String? _validVehicleId(String? id, int chapter) {
    if (id == null) return null;
    final vehicle = _findById(mapVehicles, id);
    return vehicle != null && vehicle.chapterMin <= chapter ? id : null;
  }

  String? _validSafehouseId(String? id, int chapter) {
    if (id == null) return null;
    final safehouse = _findById(mapSafehouses, id);
    return safehouse != null && safehouse.chapterMin <= chapter ? id : null;
  }

  int _clampChapter(int chapter) {
    final highest = _chapters.isEmpty ? 1 : _chapters.length;
    return chapter.clamp(1, highest).toInt();
  }

  static T? _findById<T>(Iterable<T> values, String? id) {
    if (id == null) return null;
    for (final value in values) {
      final valueId = switch (value) {
        AtlasChapter item => item.id.toString(),
        AtlasPin item => item.id,
        AtlasCode item => item.id,
        AtlasVehicle item => item.id,
        AtlasGear item => item.id,
        AtlasSafehouse item => item.id,
        AtlasContract item => item.id,
        AtlasCharacter item => item.id,
        AtlasWorldEntry item => item.id,
        AtlasTrophy item => item.id,
        AtlasCollectibleSet item => item.id,
        AtlasWildlife item => item.id,
        AtlasGuideSecret item => item.id,
        AtlasDistrictGuide item => item.district,
        AtlasStoryEnding item => item.id,
        _ => null,
      };
      if (valueId == id) return value;
    }
    return null;
  }

  static List<String> _sortedUnique(Iterable<String> values) {
    final result = values.toSet().toList()..sort();
    return List.unmodifiable(result);
  }

  static String? _cleanFilter(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }

  static String _validPlayerName(String? value, {String fallback = _defaultPlayerName}) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty
        ? fallback
        : String.fromCharCodes(cleaned.runes.take(24));
  }

  static String _validatedBackupName(Object? value, {String key = 'playerName'}) {
    if (value is! String || value.trim().isEmpty || value.runes.length > 24) {
      throw FormatException('Backup $key is invalid.');
    }
    return value.trim();
  }

  static String _validChoice(String? value, List<String> choices) =>
      choices.contains(value) ? value! : choices.first;

  static String _validatedBackupChoice(
    Map<String, Object?> backup,
    String key,
    List<String> choices,
    String fallback,
  ) {
    if (!backup.containsKey(key)) return fallback;
    final value = backup[key];
    if (value is! String || !choices.contains(value)) {
      throw FormatException('Backup "$key" is invalid.');
    }
    return value;
  }

  static int? _validatedBackupTimestamp(Object? value) {
    if (value == null) return null;
    final timestamp = validEpochMs(value);
    if (timestamp == null) {
      throw const FormatException('Der Zeitstempel der Sicherung ist ungültig.');
    }
    return timestamp;
  }

  static Map<String, int> _validatedCollectibleCounts(
    Object? value,
    Map<String, AtlasCollectibleSet> validSets,
  ) {
    if (value is! Map) {
      throw const FormatException('Backup collectibleCounts must be an object.');
    }
    final result = <String, int>{};
    for (final entry in value.entries) {
      final set = validSets[entry.key];
      if (set == null || entry.value is! int) {
        throw const FormatException('Backup collectible count is invalid.');
      }
      result[set.id] =
          (entry.value as int).clamp(0, set.targetCount).toInt();
    }
    return result;
  }

  static List<String> _readIdList(Map<String, Object?> data, String key) {
    final value = data[key];
    if (value is! List || value.any((element) => element is! String)) {
      throw FormatException('Backup "$key" must be a list of strings.');
    }
    final ids = List<String>.from(value);
    if (ids.toSet().length != ids.length) {
      throw FormatException('Backup "$key" must not contain duplicate ids.');
    }
    return ids;
  }

  static String? _optionalString(Object? value) {
    if (value == null) return null;
    if (value is String) return value;
    throw const FormatException('Backup identifiers must be strings or null.');
  }

  void _persist() {
    if (!_storageWritable) return;
    final chapter = _activeChapter;
    final vehicleId = _activeVehicleId;
    final safehouseId = _activeSafehouseId;
    final completedPins = _completedPinIds.toList()..sort();
    final completedContracts = _completedContractIds.toList()..sort();
    final route = List<String>.from(_routePinIds);
    final playerName = _playerName;
    final companionName = _activeCompanionName;
    final movingScenes = _movingScenes;
    final worldTheme = _worldTheme;
    final weatherEffect = _weatherEffect;
    final avatarEmblem = _avatarEmblem;
    final sessionEndEpochMs = _sessionEndEpochMs;
    final companionId = _activeCompanionId;
    final completedTrophies = _completedTrophyIds.toList()..sort();
    final collectibleCounts = jsonEncode(_collectibleCounts);
    final scannedWildlife = _scannedWildlifeIds.toList()..sort();
    final spoilerShieldEnabled = _spoilerShieldEnabled;
    final mapSpoilerLevel = _mapSpoilerLevel.index;
    final packId = activeWorldPackId;
    final unlockedTrophies = _encodeUnlockedTrophies();
    final completedRoutes = _completedRoutes;
    final hunt = _dailyHunt;
    _saveQueue = _saveQueue
        .then((_) async {
          final preferences = await _preferencesLoader();
          await preferences.setInt(AppConfig.activeChapterPreferenceKey, chapter);
          await _setOrRemove(
            preferences,
            AppConfig.activeVehiclePreferenceKey,
            vehicleId,
          );
          await _setOrRemove(
            preferences,
            AppConfig.activeSafehousePreferenceKey,
            safehouseId,
          );
          if (packId == AppConfig.builtinPackId) {
            await preferences.setStringList(
              AppConfig.completedPinIdsPreferenceKey,
              completedPins,
            );
          }
          await preferences.setStringList(
            AppConfig.packProgressKey(packId),
            completedPins,
          );
          await preferences.setStringList(
            AppConfig.completedContractIdsPreferenceKey,
            completedContracts,
          );
          await preferences.setStringList(
            AppConfig.packRouteKey(packId),
            route,
          );
          await preferences.setString(
            AppConfig.playerNamePreferenceKey,
            playerName,
          );
          await preferences.setString(AppConfig.activeCompanionNamePreferenceKey, companionName);
          await _setOrRemove(
            preferences,
            AppConfig.activeCompanionIdPreferenceKey,
            companionId,
          );
          await preferences.setStringList(
            AppConfig.completedTrophyIdsPreferenceKey,
            completedTrophies,
          );
          await preferences.setString(
            AppConfig.collectibleCountsPreferenceKey,
            collectibleCounts,
          );
          await preferences.setStringList(
            AppConfig.scannedWildlifeIdsPreferenceKey,
            scannedWildlife,
          );
          await preferences.setBool(
            AppConfig.spoilerShieldPreferenceKey,
            spoilerShieldEnabled,
          );
          await preferences.setInt(
            AppConfig.mapSpoilerLevelPreferenceKey,
            mapSpoilerLevel,
          );
          await preferences.setBool(AppConfig.movingScenesPreferenceKey, movingScenes);
          await preferences.setString(
            AppConfig.worldThemePreferenceKey,
            worldTheme,
          );
          await preferences.setString(
            AppConfig.weatherEffectPreferenceKey,
            weatherEffect,
          );
          await preferences.setString(
            AppConfig.avatarEmblemPreferenceKey,
            avatarEmblem,
          );
          if (sessionEndEpochMs == null) {
            await preferences.remove(
              AppConfig.sessionEndEpochMsPreferenceKey,
            );
          } else {
            await preferences.setInt(
              AppConfig.sessionEndEpochMsPreferenceKey,
              sessionEndEpochMs,
            );
          }
          await preferences.setString(
            AppConfig.unlockedTrophiesPreferenceKey,
            unlockedTrophies,
          );
          await preferences.setInt(
            AppConfig.completedRoutesPreferenceKey,
            completedRoutes,
          );
          if (hunt != null) await hunt.save(preferences);
          await preferences.setInt(
            AppConfig.storageSchemaVersionPreferenceKey,
            AppConfig.storageSchemaVersion,
          );
        })
        .catchError((Object error) {
          debugPrint('ATLAS 030 preference save failed: ${error.runtimeType}');
        });
    unawaited(_saveQueue);
  }

  Future<void> flushPendingSaves() => _saveQueue;

  @override
  void dispose() {
    _trophyQueue.dispose();
    super.dispose();
  }

  static Future<void> _setOrRemove(
    SharedPreferences preferences,
    String key,
    String? value,
  ) async {
    if (value == null) {
      await preferences.remove(key);
    } else {
      await preferences.setString(key, value);
    }
  }
}
