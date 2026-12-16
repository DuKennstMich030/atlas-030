enum TrophyRarity {
  bronze('Bronze', 'light'),
  silver('Silber', 'medium'),
  gold('Gold', 'heavy'),
  platinum('Platin', 'doubleHeavy');

  const TrophyRarity(this.labelDe, this.hapticPattern);
  final String labelDe;
  final String hapticPattern;
}

enum TrophyMetric { pins, districts, safes, routes, huntStreak, fullClear }

class TrophyProgress {
  const TrophyProgress({
    this.completedPins = 0,
    this.clearedDistricts = 0,
    this.crackedSafes = 0,
    this.completedRoutes = 0,
    this.huntStreakDays = 0,
    this.completionFraction = 0,
  });

  final int completedPins;
  final int clearedDistricts;
  final int crackedSafes;
  final int completedRoutes;
  final int huntStreakDays;
  final double completionFraction;

  int count(TrophyMetric metric) => switch (metric) {
        TrophyMetric.pins => completedPins,
        TrophyMetric.districts => clearedDistricts,
        TrophyMetric.safes => crackedSafes,
        TrophyMetric.routes => completedRoutes,
        TrophyMetric.huntStreak => huntStreakDays,
        TrophyMetric.fullClear => completionFraction == 1.0 ? 1 : 0,
      };
}

class TrophyDefinition {
  const TrophyDefinition({
    required this.id,
    required this.titleDe,
    required this.descriptionDe,
    required this.rarity,
    required this.metric,
    this.threshold = 1,
    this.secret = false,
  });

  final String id;
  final String titleDe;
  final String descriptionDe;
  final TrophyRarity rarity;
  final TrophyMetric metric;
  final int threshold;
  final bool secret;
}

class TrophyUnlockEvent {
  const TrophyUnlockEvent({required this.trophy, required this.unlockedAtEpochMs});

  final TrophyDefinition trophy;
  final int unlockedAtEpochMs;
}
