import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/atlas_chapter.dart';
import '../models/atlas_code.dart';
import '../models/atlas_contract.dart';
import '../models/atlas_gear.dart';
import '../models/atlas_pin.dart';
import '../models/atlas_progress.dart';
import '../models/atlas_safehouse.dart';
import '../models/atlas_vehicle.dart';
import '../services/atlas_repository.dart';
import '../services/atlas_search_engine.dart';

export '../models/atlas_chapter.dart';
export '../models/atlas_code.dart';
export '../models/atlas_contract.dart';
export '../models/atlas_gear.dart';
export '../models/atlas_pin.dart';
export '../models/atlas_progress.dart';
export '../models/atlas_safehouse.dart';
export '../models/atlas_vehicle.dart';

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
    AtlasSearchEngine searchEngine = const AtlasSearchEngine(),
  })  : _repository = repository ?? AtlasRepository(),
        _preferencesLoader =
            preferencesLoader ?? SharedPreferences.getInstance,
        _searchEngine = searchEngine;

  final AtlasRepository _repository;
  final Future<SharedPreferences> Function() _preferencesLoader;
  final AtlasSearchEngine _searchEngine;

  List<AtlasChapter> _chapters = const [];
  List<AtlasPin> _pins = const [];
  List<AtlasCode> _codes = const [];
  List<AtlasVehicle> _vehicles = const [];
  List<AtlasGear> _gear = const [];
  List<AtlasSafehouse> _safehouses = const [];
  List<AtlasContract> _contracts = const [];
  AtlasSearchIndex? _searchIndex;
  Set<String> _completedPinIds = const {};
  Set<String> _completedContractIds = const {};
  List<String> _routePinIds = const [];
  String? _activeVehicleId;
  String? _activeSafehouseId;
  AtlasPin? _selectedPin;
  String? _categoryFilter;
  String? _districtFilter;
  String _query = '';
  int _activeChapter = 1;
  bool _isLoading = false;
  Object? _error;
  bool _storageWritable = true;
  Future<void> _saveQueue = Future<void>.value();

  List<AtlasChapter> get chapters => _chapters;
  List<AtlasPin> get pins => _pins;
  List<AtlasCode> get codes => _codes;
  List<AtlasVehicle> get vehicles => _vehicles;
  List<AtlasGear> get gear => _gear;
  List<AtlasSafehouse> get safehouses => _safehouses;
  List<AtlasContract> get contracts => _contracts;
  Set<String> get completedPinIds => Set.unmodifiable(_completedPinIds);
  Set<String> get completedContractIds =>
      Set.unmodifiable(_completedContractIds);
  List<String> get routePinIds => List.unmodifiable(_routePinIds);
  AtlasPin? get selectedPin => _selectedPin;
  String? get categoryFilter => _categoryFilter;
  String? get districtFilter => _districtFilter;
  String get query => _query;
  int get activeChapter => _activeChapter;
  bool get isLoading => _isLoading;
  Object? get error => _error;
  int get hiddenCount => _currentSearch.hiddenCount;

  AtlasVehicle? get activeVehicle => _findById(_vehicles, _activeVehicleId);
  AtlasSafehouse? get activeSafehouse =>
      _findById(_safehouses, _activeSafehouseId);
  AtlasSafehouse? get selectedSafehouse => activeSafehouse;
  AtlasVehicle? get selectedVehicle => activeVehicle;

  AtlasPin? get nextRoutePin =>
      _routePinIds.isEmpty ? null : _findById(_pins, _routePinIds.first);

  List<AtlasPin> get radarPins => List.unmodifiable(
        _routePinIds
            .take(3)
            .map((id) => _findById(_pins, id))
            .whereType<AtlasPin>(),
      );

  AtlasSearchResult get _currentSearch => _searchEngine.search(
      pins: _pins,
      query: _query,
      activeChapter: _activeChapter,
      category: _categoryFilter,
      district: _districtFilter,
    );

  List<AtlasPin> get searchResults => _currentSearch.visiblePins;

  List<AtlasPin> get visiblePins => searchResults;

  List<String> get availableCategories => _sortedUnique(
        _pins
            .where((pin) => pin.chapterMin <= _activeChapter)
            .map((pin) => pin.category),
      );

  List<String> get availableDistricts => _sortedUnique(
        _pins
            .where((pin) => pin.chapterMin <= _activeChapter)
            .map((pin) => pin.district),
      );

  AtlasProgress get progress => AtlasProgress(
        completedPinIds: _completedPinIds,
        totalPins: _pins.length,
        completedContractIds: _completedContractIds,
        totalContracts: _contracts.length,
      );

  AtlasCatalogSearchResult get catalogSearchResult => _searchEngine.searchAll(
        index: _searchIndex ?? AtlasSearchIndex(const []),
        query: _query,
        activeChapter: _activeChapter,
      );

  List<AtlasSearchEntry> get allSearchResults =>
      catalogSearchResult.visibleEntries;
  int get allCatalogHiddenCount => catalogSearchResult.hiddenCount;

  double get routeDistanceKm {
    final route = _routePinIds
        .map((id) => _findById(_pins, id))
        .whereType<AtlasPin>()
        .toList(growable: false);
    if (route.isEmpty) return 0;

    var distance = 0.0;
    var previousX = activeSafehouse?.x;
    var previousY = activeSafehouse?.y;
    for (final pin in route) {
      if (previousX != null && previousY != null) {
        final dx = (pin.x - previousX) * AppConfig.mapWidthKm;
        final dy = (pin.y - previousY) * AppConfig.mapHeightKm;
        distance += math.sqrt(dx * dx + dy * dy);
      }
      previousX = pin.x;
      previousY = pin.y;
    }
    return distance;
  }

  double get routeEtaMinutes {
    final speed = activeVehicle?.topSpeedKmh ?? 0;
    if (routeDistanceKm <= 0 || speed <= 0) return 0;
    return routeDistanceKm / speed * 60;
  }

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final catalog = await _repository.loadCatalog();
      _chapters = catalog.chapters;
      _pins = catalog.pins;
      _codes = catalog.codes;
      _vehicles = catalog.vehicles;
      _gear = catalog.gear;
      _safehouses = catalog.safehouses;
      _contracts = catalog.contracts;
      _searchIndex = _searchEngine.buildIndex(catalog);
      await _loadPreferences();
    } catch (error) {
      _error = error;
    } finally {
      _isLoading = false;
      _refreshSelection();
      notifyListeners();
    }
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await _preferencesLoader();
      final storedVersion = preferences.get(AppConfig.storageSchemaVersionPreferenceKey);
      if (storedVersion != null &&
          (storedVersion is! int ||
              storedVersion < 0 ||
              storedVersion > AppConfig.storageSchemaVersion)) {
        _storageWritable = false;
        throw const FormatException('Unsupported stored schema version.');
      }
      _storageWritable = true;
      final validPinIds = _pins.map((pin) => pin.id).toSet();
      final validContractIds = _contracts.map((contract) => contract.id).toSet();

      _completedPinIds = (preferences.getStringList(
                AppConfig.completedPinIdsPreferenceKey,
              ) ??
              const <String>[])
          .where(validPinIds.contains)
          .toSet();
      _completedContractIds = (preferences.getStringList(
                AppConfig.completedContractIdsPreferenceKey,
              ) ??
              const <String>[])
          .where(validContractIds.contains)
          .toSet();

      final requestedChapter =
          preferences.getInt(AppConfig.activeChapterPreferenceKey) ?? 1;
      _activeChapter = _clampChapter(requestedChapter);
      _activeVehicleId =
          preferences.getString(AppConfig.activeVehiclePreferenceKey);
      _activeSafehouseId =
          preferences.getString(AppConfig.activeSafehousePreferenceKey);
      _routePinIds = _validRoute(
        preferences.getStringList(AppConfig.routePinIdsPreferenceKey) ??
            const <String>[],
      );
      if (storedVersion != AppConfig.storageSchemaVersion) {
        await preferences.setInt(
          AppConfig.storageSchemaVersionPreferenceKey,
          AppConfig.storageSchemaVersion,
        );
      }
    } on FormatException {
      rethrow;
    } catch (_) {
      _completedPinIds = <String>{};
      _completedContractIds = <String>{};
      _routePinIds = const [];
      _activeVehicleId = null;
      _activeSafehouseId = null;
      _activeChapter = 1;
    }
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void setActiveChapter(int chapter) {
    final next = _clampChapter(chapter);
    if (next == _activeChapter) return;
    _activeChapter = next;
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void setCategoryFilter(String? value) {
    final next = _cleanFilter(value);
    if (_categoryFilter == next) return;
    _categoryFilter = next;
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
    if (next != null && next.chapterMin > _activeChapter) return;
    if (_selectedPin?.id == next?.id) return;
    _selectedPin = next;
    notifyListeners();
  }

  void setActiveVehicle(String? id) {
    final next = id == null ? null : _findById(_vehicles, id);
    if (id != null && (next == null || next.chapterMin > _activeChapter)) {
      return;
    }
    if (_activeVehicleId == next?.id) return;
    _activeVehicleId = next?.id;
    _persist();
    notifyListeners();
  }

  void setActiveSafehouse(String? id) {
    final next = id == null ? null : _findById(_safehouses, id);
    if (id != null && (next == null || next.chapterMin > _activeChapter)) {
      return;
    }
    if (_activeSafehouseId == next?.id) return;
    _activeSafehouseId = next?.id;
    _persist();
    notifyListeners();
  }

  void togglePinCompleted(String id) {
    final pin = _findById(_pins, id);
    if (pin == null || pin.chapterMin > _activeChapter) return;
    final updated = Set<String>.from(_completedPinIds);
    if (!updated.add(id)) updated.remove(id);
    _completedPinIds = Set.unmodifiable(updated);
    _persist();
    notifyListeners();
  }

  void toggleContractCompleted(String id) {
    final contract = _findById(_contracts, id);
    if (contract == null || contract.chapterMin > _activeChapter) return;
    final updated = Set<String>.from(_completedContractIds);
    if (!updated.add(id)) updated.remove(id);
    _completedContractIds = Set.unmodifiable(updated);
    _persist();
    notifyListeners();
  }

  bool addRoutePin(String id) {
    final pin = _findById(_pins, id);
    if (pin == null ||
        pin.chapterMin > _activeChapter ||
        _routePinIds.contains(id) ||
        _routePinIds.length >= AppConfig.maxRouteStops) {
      return false;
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
    _persist();
    notifyListeners();
  }

  void completeNextRoutePin() {
    if (_routePinIds.isEmpty) return;
    final completedId = _routePinIds.first;
    _routePinIds = List.unmodifiable(_routePinIds.skip(1));
    _completedPinIds = Set.unmodifiable({..._completedPinIds, completedId});
    _persist();
    notifyListeners();
  }

  Future<String> exportBackup() async {
    return const JsonEncoder.withIndent('  ').convert({
      'version': AppConfig.backupVersion,
      'activeChapter': _activeChapter,
      'activeVehicleId': _activeVehicleId,
      'activeSafehouseId': _activeSafehouseId,
      'completedPinIds': (_completedPinIds.toList()..sort()),
      'completedContractIds': (_completedContractIds.toList()..sort()),
      'routePinIds': _routePinIds,
    });
  }

  Future<void> importBackup(String source) async {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Backup must be a JSON object.');
    }
    final backup = Map<String, Object?>.from(decoded);
    const expectedKeys = {
      'version',
      'activeChapter',
      'activeVehicleId',
      'activeSafehouseId',
      'completedPinIds',
      'completedContractIds',
      'routePinIds',
    };
    if (backup.keys.toSet().difference(expectedKeys).isNotEmpty ||
        expectedKeys.difference(backup.keys.toSet()).isNotEmpty) {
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
    if (!validPinIds.containsAll(completedPinList) ||
        !validContractIds.containsAll(completedContractList)) {
      throw const FormatException('Backup contains unknown completion ids.');
    }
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

    _activeChapter = importedChapter;
    _completedPinIds = Set.unmodifiable(completedPinList);
    _completedContractIds = Set.unmodifiable(completedContractList);
    _activeVehicleId = importedValidVehicle;
    _activeSafehouseId = importedValidSafehouse;
    _routePinIds = List.unmodifiable(routeList);
    _refreshSelection();
    _persist();
    notifyListeners();
  }

  void _refreshSelection() {
    if (_categoryFilter != null &&
        !availableCategories.contains(_categoryFilter)) {
      _categoryFilter = null;
    }
    if (_districtFilter != null &&
        !availableDistricts.contains(_districtFilter)) {
      _districtFilter = null;
    }
    if (_selectedPin != null &&
        (_selectedPin!.chapterMin > _activeChapter ||
            !_pins.any((pin) => pin.id == _selectedPin!.id))) {
      _selectedPin = null;
    }
    _activeVehicleId = _validVehicleId(_activeVehicleId, _activeChapter);
    _activeSafehouseId = _validSafehouseId(
      _activeSafehouseId,
      _activeChapter,
    );
    _routePinIds = _validRoute(_routePinIds, chapter: _activeChapter);
  }

  List<String> _validRoute(List<String> requested, {int? chapter}) {
    final maxChapter = chapter ?? _activeChapter;
    final validIds = _pins
        .where((pin) => pin.chapterMin <= maxChapter)
        .map((pin) => pin.id)
        .toSet();
    final unique = <String>[];
    for (final id in requested) {
      if (validIds.contains(id) && !unique.contains(id)) unique.add(id);
      if (unique.length == AppConfig.maxRouteStops) break;
    }
    return List.unmodifiable(unique);
  }

  String? _validVehicleId(String? id, int chapter) {
    if (id == null) return null;
    final vehicle = _findById(_vehicles, id);
    return vehicle != null && vehicle.chapterMin <= chapter ? id : null;
  }

  String? _validSafehouseId(String? id, int chapter) {
    if (id == null) return null;
    final safehouse = _findById(_safehouses, id);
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
          await preferences.setStringList(
            AppConfig.completedPinIdsPreferenceKey,
            completedPins,
          );
          await preferences.setStringList(
            AppConfig.completedContractIdsPreferenceKey,
            completedContracts,
          );
          await preferences.setStringList(
            AppConfig.routePinIdsPreferenceKey,
            route,
          );
          await preferences.setInt(
            AppConfig.storageSchemaVersionPreferenceKey,
            AppConfig.storageSchemaVersion,
          );
        })
        .catchError((Object _) {});
    unawaited(_saveQueue);
  }

  Future<void> flushPendingSaves() => _saveQueue;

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
