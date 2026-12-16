import '../companion_data.dart';

class ClockGuard {
  ClockGuard({Object? lastObservedEpochMs})
      : _lastObservedEpochMs = validEpochMs(lastObservedEpochMs) ?? 0;

  int _lastObservedEpochMs;
  bool _clockAnomalyDetected = false;

  int get lastObservedEpochMs => _lastObservedEpochMs;
  int get highestDayOrdinal => _lastObservedEpochMs ~/ Duration.millisecondsPerDay;
  bool get clockAnomalyDetected => _clockAnomalyDetected;

  void restoreWatermark(Object? value) {
    final timestamp = validEpochMs(value);
    if (timestamp != null && timestamp > _lastObservedEpochMs) {
      _lastObservedEpochMs = timestamp;
    }
  }

  bool observe(Object? nowEpochMs) {
    final now = validEpochMs(nowEpochMs);
    _clockAnomalyDetected = now == null ||
        now < _lastObservedEpochMs - 300000 ||
        now ~/ Duration.millisecondsPerDay < highestDayOrdinal;
    if (!_clockAnomalyDetected) restoreWatermark(now);
    return !_clockAnomalyDetected;
  }

  String get dateKey => DateTime.fromMillisecondsSinceEpoch(
        _lastObservedEpochMs,
        isUtc: true,
      ).toIso8601String().substring(0, 10);
}
