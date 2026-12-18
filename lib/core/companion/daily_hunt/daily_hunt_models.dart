import '../../../models/atlas_pin.dart';
import '../companion_data.dart';

enum DailyHuntType {
  exploreDistrict,
  categoryStreak,
  completeRoute,
  speedrunTarget,
}

class DailyHuntTask {
  const DailyHuntTask({
    required this.id,
    required this.type,
    required this.targetValue,
    this.currentValue = 0,
    this.targetDistrictId,
    this.targetCategory,
  });

  final String id;
  final DailyHuntType type;
  final int targetValue;
  final int currentValue;
  final String? targetDistrictId;
  final String? targetCategory;
  bool get isComplete => currentValue >= targetValue;

  int get xpReward => switch (type) {
        DailyHuntType.exploreDistrict => 100,
        DailyHuntType.categoryStreak => 125,
        DailyHuntType.completeRoute => 150,
        DailyHuntType.speedrunTarget => 175,
      };

  String get titleDe => switch (type) {
        DailyHuntType.exploreDistrict => 'Streifzug: $targetDistrictId',
        DailyHuntType.categoryStreak => 'Auf einer Spur',
        DailyHuntType.completeRoute => 'Auf Kurs',
        DailyHuntType.speedrunTarget => 'Wettlauf gegen die Zeit',
      };

  String get descriptionDe {
    final places = targetValue == 1 ? 'einen Ort' : '$targetValue Orte';
    return switch (type) {
      DailyHuntType.exploreDistrict =>
        'Entdecke $places im Bezirk $targetDistrictId.',
      DailyHuntType.categoryStreak =>
        'Finde $places der Kategorie „${atlasPinCategoryLabel(targetCategory ?? '')}“'
            '${targetValue == 1 ? '' : ' in Folge'}.',
      DailyHuntType.completeRoute => targetValue == 1
          ? 'Schließe eine Route ab.'
          : 'Schließe $targetValue Routen ab.',
      DailyHuntType.speedrunTarget => 'Beende eine Route in höchstens 5 Minuten.',
    };
  }

  DailyHuntTask withProgress(int value) => DailyHuntTask(
        id: id,
        type: type,
        targetValue: targetValue,
        currentValue: value.clamp(0, targetValue).toInt(),
        targetDistrictId: targetDistrictId,
        targetCategory: targetCategory,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type.name,
        'targetValue': targetValue,
        'currentValue': currentValue,
        'targetDistrictId': targetDistrictId,
        'targetCategory': targetCategory,
      };

  static DailyHuntTask? tryParse(Object? value) {
    if (value is! Map<String, Object?>) return null;
    final id = value['id'];
    final type = DailyHuntType.values.asNameMap()[value['type']];
    final target = value['targetValue'];
    final current = value['currentValue'];
    final district = value['targetDistrictId'];
    final category = value['targetCategory'];
    if (id is! String ||
        id.isEmpty ||
        id.length > 128 ||
        type == null ||
        target is! int ||
        target < 1 ||
        target > 3 ||
        current is! int ||
        current < 0 ||
        current > target ||
        (type == DailyHuntType.exploreDistrict &&
            (district is! String || district.isEmpty)) ||
        (type == DailyHuntType.categoryStreak &&
            (category is! String || category.isEmpty))) {
      return null;
    }
    return DailyHuntTask(
      id: id,
      type: type,
      targetValue: target,
      currentValue: current,
      targetDistrictId: district is String ? district : null,
      targetCategory: category is String ? category : null,
    );
  }
}

class DailyHuntState {
  DailyHuntState({
    required this.dateKey,
    required Iterable<DailyHuntTask> tasks,
    this.bonusClaimed = false,
    this.streakDays = 0,
    this.totalHuntXp = 0,
    this.clockAnomalyDetected = false,
    Iterable<String> creditedPinIds = const [],
  })  : tasks = List.unmodifiable(tasks),
        creditedPinIds = Set.unmodifiable(creditedPinIds);

  final String dateKey;
  final List<DailyHuntTask> tasks;
  final bool bonusClaimed;
  final int streakDays;
  final int totalHuntXp;
  final bool clockAnomalyDetected;
  final Set<String> creditedPinIds;

  int? get dayStartMs {
    if (dateKey.length != 10) return null;
    final day = DateTime.tryParse('${dateKey}T00:00:00Z');
    if (day == null || !day.toIso8601String().startsWith('${dateKey}T')) {
      return null;
    }
    return validEpochMs(day.millisecondsSinceEpoch);
  }

  Map<String, Object> toJson() => {
        'dateKey': dateKey,
        'tasks': tasks,
        'bonusClaimed': bonusClaimed,
        'streakDays': streakDays,
        'totalHuntXp': totalHuntXp,
        'clockAnomalyDetected': clockAnomalyDetected,
        'creditedPinIds': creditedPinIds.toList(),
      };

  static DailyHuntState? tryParse(Object? value) {
    if (value is! Map<String, Object?>) return null;
    final date = value['dateKey'];
    final rawTasks = value['tasks'];
    final claimed = value['bonusClaimed'];
    final streak = value['streakDays'];
    final xp = value['totalHuntXp'];
    final ids = value['creditedPinIds'];
    if (date is! String ||
        rawTasks is! List ||
        rawTasks.length != 3 ||
        claimed is! bool ||
        streak is! int ||
        streak < 0 ||
        streak > 3000000 ||
        xp is! int ||
        xp < 0 ||
        xp > 3000000000 ||
        ids is! List) {
      return null;
    }
    final tasks = rawTasks
        .map(DailyHuntTask.tryParse)
        .whereType<DailyHuntTask>()
        .toList();
    if (tasks.map((task) => task.id).toSet().length != 3 ||
        claimed != tasks.every((task) => task.isComplete)) {
      return null;
    }
    final state = DailyHuntState(
      dateKey: date,
      tasks: tasks,
      bonusClaimed: claimed,
      streakDays: streak,
      totalHuntXp: xp,
      clockAnomalyDetected: value['clockAnomalyDetected'] == true,
      creditedPinIds: ids.whereType<String>(),
    );
    return state.dayStartMs == null ? null : state;
  }
}
