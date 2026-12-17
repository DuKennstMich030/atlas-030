import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../companion_data.dart';
import 'trophy_models.dart';

class TrophyEvaluator {
  const TrophyEvaluator();

  static const catalog = [
    TrophyDefinition(
      id: 'first_pin',
      titleDe: 'Land in Sicht',
      descriptionDe: 'Entdecke deinen ersten Ort.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.pins,
    ),
    TrophyDefinition(
      id: 'first_district',
      titleDe: 'Heimathafen',
      descriptionDe: 'Entdecke alle Orte eines Bezirks.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.districts,
    ),
    TrophyDefinition(
      id: 'first_safe',
      titleDe: 'Der erste Klick',
      descriptionDe: 'Öffne deinen ersten Tresor.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.safes,
    ),
    TrophyDefinition(
      id: 'first_route',
      titleDe: 'Leinen los',
      descriptionDe: 'Schließe deine erste Route ab.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.routes,
    ),
    TrophyDefinition(
      id: 'pins_10',
      titleDe: 'Mit offenen Augen',
      descriptionDe: 'Entdecke zehn Orte.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.pins,
      threshold: 10,
    ),
    TrophyDefinition(
      id: 'first_hunt',
      titleDe: 'Tagwerk',
      descriptionDe: 'Erfülle alle drei Aufgaben einer Tagesjagd.',
      rarity: TrophyRarity.bronze,
      metric: TrophyMetric.huntStreak,
    ),
    TrophyDefinition(
      id: 'safes_5',
      titleDe: 'Zahlengespür',
      descriptionDe: 'Öffne fünf Tresore.',
      rarity: TrophyRarity.silver,
      metric: TrophyMetric.safes,
      threshold: 5,
    ),
    TrophyDefinition(
      id: 'districts_3',
      titleDe: 'Drei am Meer',
      descriptionDe: 'Entdecke alle Orte in drei Bezirken.',
      rarity: TrophyRarity.silver,
      metric: TrophyMetric.districts,
      threshold: 3,
    ),
    TrophyDefinition(
      id: 'routes_5',
      titleDe: 'Im Fahrwasser',
      descriptionDe: 'Schließe fünf Routen ab.',
      rarity: TrophyRarity.silver,
      metric: TrophyMetric.routes,
      threshold: 5,
    ),
    TrophyDefinition(
      id: 'pins_45',
      titleDe: 'Bis zum Horizont',
      descriptionDe: 'Entdecke 45 Orte.',
      rarity: TrophyRarity.silver,
      metric: TrophyMetric.pins,
      threshold: 45,
    ),
    TrophyDefinition(
      id: 'hunt_3',
      titleDe: 'Dreimal bei Flut',
      descriptionDe: 'Meistere die Tagesjagd an drei Tagen in Folge.',
      rarity: TrophyRarity.silver,
      metric: TrophyMetric.huntStreak,
      threshold: 3,
    ),
    TrophyDefinition(
      id: 'safes_10',
      titleDe: 'Kein Schloss hält',
      descriptionDe: 'Öffne zehn Tresore.',
      rarity: TrophyRarity.gold,
      metric: TrophyMetric.safes,
      threshold: 10,
      secret: true,
    ),
    TrophyDefinition(
      id: 'districts_6',
      titleDe: 'Von Vice City bis Mount Kalaga',
      descriptionDe: 'Entdecke alle Orte in sechs Bezirken.',
      rarity: TrophyRarity.gold,
      metric: TrophyMetric.districts,
      threshold: 6,
    ),
    TrophyDefinition(
      id: 'routes_20',
      titleDe: 'Küstenlotse',
      descriptionDe: 'Schließe 20 Routen ab.',
      rarity: TrophyRarity.gold,
      metric: TrophyMetric.routes,
      threshold: 20,
    ),
    TrophyDefinition(
      id: 'hunt_7',
      titleDe: 'Eine Woche auf See',
      descriptionDe: 'Meistere die Tagesjagd an sieben Tagen in Folge.',
      rarity: TrophyRarity.gold,
      metric: TrophyMetric.huntStreak,
      threshold: 7,
    ),
    TrophyDefinition(
      id: 'full_clear',
      titleDe: 'Die ganze Küste',
      descriptionDe: 'Erreiche 100 % Gesamtfortschritt.',
      rarity: TrophyRarity.platinum,
      metric: TrophyMetric.fullClear,
      secret: true,
    ),
  ];

  List<TrophyUnlockEvent> evaluate({
    required TrophyProgress progress,
    required Set<String> alreadyUnlockedIds,
    required Object? nowEpochMs,
  }) {
    final timestamp = validEpochMs(nowEpochMs);
    if (timestamp == null) {
      debugPrint('ATLAS 030: invalid trophy timestamp');
      return const [];
    }
    return List.unmodifiable([
      for (final trophy in catalog)
        if (!alreadyUnlockedIds.contains(trophy.id) &&
            progress.count(trophy.metric) >= trophy.threshold)
          TrophyUnlockEvent(trophy: trophy, unlockedAtEpochMs: timestamp),
    ]);
  }
}

class TrophyNotificationQueue extends ChangeNotifier {
  final _events = Queue<TrophyUnlockEvent>();

  TrophyUnlockEvent? get currentEvent => _events.isEmpty ? null : _events.first;
  bool get isPresenting => _events.isNotEmpty;

  void enqueue(TrophyUnlockEvent event) => enqueueAll([event]);

  void enqueueAll(Iterable<TrophyUnlockEvent> events) {
    final wasEmpty = _events.isEmpty;
    _events.addAll(events);
    if (wasEmpty && isPresenting) notifyListeners();
  }

  void completeCurrent() {
    if (_events.isEmpty) return;
    _events.removeFirst();
    notifyListeners();
  }

  void clear() {
    if (_events.isEmpty) return;
    _events.clear();
    notifyListeners();
  }
}
