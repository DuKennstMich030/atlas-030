import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../../config/app_config.dart';
import '../../../models/atlas_pin.dart';
import '../../../services/schema_migration_service.dart';
import '../companion_data.dart';
import 'clock_guard.dart';
import 'daily_hunt_models.dart';

class DailyHuntEngine {
  DailyHuntEngine({
    required this.packId,
    required Iterable<AtlasPin> pins,
    Iterable<String> completedPinIds = const [],
    ClockGuard? clock,
    DailyHuntState? previous,
  })  : _pins = {for (final pin in pins) pin.id: pin},
        _completed = {...completedPinIds, ...?previous?.creditedPinIds},
        _clock = clock ?? ClockGuard(),
        _state = previous ?? DailyHuntState(dateKey: '', tasks: const []) {
    _clock.restoreWatermark(_state.dayStartMs);
  }

  factory DailyHuntEngine.restore({
    required SharedPreferences preferences,
    required String packId,
    required Iterable<AtlasPin> pins,
    Iterable<String> completedPinIds = const [],
  }) {
    final storage = SchemaMigrationService(preferences);
    final states = storage.readJson<Map<String, Object?>>(
      AppConfig.dailyHuntPreferenceKey,
    );
    return DailyHuntEngine(
      packId: packId,
      pins: pins,
      completedPinIds: completedPinIds,
      previous: DailyHuntState.tryParse(states?[packId]),
      clock: ClockGuard(
        lastObservedEpochMs: preferences.get(AppConfig.clockWatermarkPreferenceKey),
      ),
    );
  }

  static const fullClearBonus = 250;
  final String packId;
  final Map<String, AtlasPin> _pins;
  final Set<String> _completed;
  final ClockGuard _clock;
  DailyHuntState _state;
  DailyHuntState get state => _state;

  Future<bool> save(SharedPreferences preferences) async {
    final storage = SchemaMigrationService(preferences);
    if (!storage.canWrite || !isPackId(packId) || _state.tasks.length != 3) {
      return false;
    }
    const clockKey = AppConfig.clockWatermarkPreferenceKey;
    final watermark = validEpochMs(preferences.get(clockKey)) ?? 0;
    if (_clock.lastObservedEpochMs < watermark) return false;
    if (!await preferences.setInt(clockKey, _clock.lastObservedEpochMs)) {
      return false;
    }
    const huntKey = AppConfig.dailyHuntPreferenceKey;
    final stored = storage.readJson<Map<String, Object?>>(huntKey) ?? const {};
    final states = <String, DailyHuntState>{};
    for (final entry in stored.entries) {
      final previous = DailyHuntState.tryParse(entry.value);
      if (previous != null) states[entry.key] = previous;
    }
    states[packId] = _state;
    return preferences.setString(huntKey, jsonEncode(states));
  }

  DailyHuntState refresh({required Object? nowEpochMs}) {
    if (!_clock.observe(nowEpochMs) || _state.dateKey == _clock.dateKey) {
      if (_state.clockAnomalyDetected != _clock.clockAnomalyDetected) {
        _state = DailyHuntState(
          dateKey: _state.dateKey,
          tasks: _state.tasks,
          bonusClaimed: _state.bonusClaimed,
          streakDays: _state.streakDays,
          totalHuntXp: _state.totalHuntXp,
          creditedPinIds: _state.creditedPinIds,
          clockAnomalyDetected: _clock.clockAnomalyDetected,
        );
      }
      return _state;
    }
    final previousDay = _state.dayStartMs;
    final consecutive = previousDay != null &&
        _state.bonusClaimed &&
        previousDay ~/ Duration.millisecondsPerDay + 1 == _clock.highestDayOrdinal;
    _state = DailyHuntState(
      dateKey: _clock.dateKey,
      tasks: _generate(_clock.dateKey),
      streakDays: consecutive ? _state.streakDays : 0,
      totalHuntXp: _state.totalHuntXp,
    );
    return _state;
  }

  List<DailyHuntTask> _generate(String date) {
    final seed = fnv1a32('atlas030::daily::$packId::$date');
    final random = math.Random(seed);
    final districts = <String, int>{};
    final categories = <String, int>{};
    for (final pin in _pins.values) {
      if (_completed.contains(pin.id)) continue;
      districts[pin.district] = (districts[pin.district] ?? 0) + 1;
      categories[pin.category] = (categories[pin.category] ?? 0) + 1;
    }
    final tasks = <DailyHuntTask>[];
    void add(
      DailyHuntType type, {
      int target = 1,
      String? district,
      String? category,
    }) {
      tasks.add(DailyHuntTask(
        id: '$packId::$date::${tasks.length}',
        type: type,
        targetValue: target,
        targetDistrictId: district,
        targetCategory: category,
      ));
    }

    MapEntry<String, int> pick(Map<String, int> counts) {
      final entries = counts.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      return entries[random.nextInt(entries.length)];
    }

    if (districts.isNotEmpty) {
      final district = pick(districts);
      final category = pick(categories);
      add(
        DailyHuntType.exploreDistrict,
        target: math.min(3, district.value),
        district: district.key,
      );
      add(
        DailyHuntType.categoryStreak,
        target: math.min(2, category.value),
        category: category.key,
      );
      add(random.nextBool()
          ? DailyHuntType.completeRoute
          : DailyHuntType.speedrunTarget);
    } else {
      // A cleared map still offers three achievable route challenges.
      add(DailyHuntType.completeRoute);
      add(DailyHuntType.speedrunTarget);
      add(DailyHuntType.completeRoute, target: 2 + random.nextInt(2));
    }
    return tasks;
  }

  DailyHuntState recordPinCompleted(String pinId, {required Object? nowEpochMs}) {
    refresh(nowEpochMs: nowEpochMs);
    final pin = _pins[pinId];
    if (_state.clockAnomalyDetected || pin == null || !_completed.add(pinId)) {
      return _state;
    }
    return _record((task) => switch (task.type) {
          DailyHuntType.exploreDistrict when pin.district == task.targetDistrictId =>
            task.currentValue + 1,
          DailyHuntType.categoryStreak =>
            pin.category == task.targetCategory ? task.currentValue + 1 : 0,
          _ => task.currentValue,
        }, pinId: pinId);
  }

  DailyHuntState recordRouteCompleted({required Object? nowEpochMs}) {
    refresh(nowEpochMs: nowEpochMs);
    return _record((task) => task.type == DailyHuntType.completeRoute
        ? task.currentValue + 1
        : task.currentValue);
  }

  DailyHuntState recordSpeedrunCheck({
    required Object? nowEpochMs,
    required Object? elapsedSeconds,
  }) {
    refresh(nowEpochMs: nowEpochMs);
    if (elapsedSeconds is! int || elapsedSeconds <= 0 || elapsedSeconds > 300) {
      return _state;
    }
    return _record((task) => task.type == DailyHuntType.speedrunTarget
        ? task.currentValue + 1
        : task.currentValue);
  }

  DailyHuntState _record(int Function(DailyHuntTask) progress, {String? pinId}) {
    if (_state.clockAnomalyDetected || _state.bonusClaimed) return _state;
    var xp = _state.totalHuntXp;
    final tasks = _state.tasks.map((task) {
      if (task.isComplete) return task;
      final next = task.withProgress(progress(task));
      if (next.isComplete) xp += next.xpReward;
      return next;
    }).toList();
    final cleared = tasks.length == 3 && tasks.every((task) => task.isComplete);
    _state = DailyHuntState(
      dateKey: _state.dateKey,
      tasks: tasks,
      bonusClaimed: cleared,
      streakDays: _state.streakDays + (cleared ? 1 : 0),
      totalHuntXp: xp + (cleared ? fullClearBonus : 0),
      creditedPinIds: {..._state.creditedPinIds, if (pinId != null) pinId},
    );
    return _state;
  }
}
