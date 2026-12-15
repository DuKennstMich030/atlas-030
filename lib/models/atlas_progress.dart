class AtlasProgress {
  AtlasProgress({
    required Set<String> completedPinIds,
    required this.totalPins,
    required Set<String> completedContractIds,
    required this.totalContracts,
  })  : completedPinIds = Set.unmodifiable(completedPinIds),
        completedContractIds = Set.unmodifiable(completedContractIds) {
    if (totalPins < 0 || totalContracts < 0) {
      throw ArgumentError('Progress totals cannot be negative.');
    }
  }

  final Set<String> completedPinIds;
  final int totalPins;
  final Set<String> completedContractIds;
  final int totalContracts;

  int get completedPins => completedPinIds.length.clamp(0, totalPins).toInt();
  int get completedContracts =>
      completedContractIds.length.clamp(0, totalContracts).toInt();
  int get completedCount => completedPins + completedContracts;
  int get totalCount => totalPins + totalContracts;
  double get fraction => totalCount == 0 ? 0 : completedCount / totalCount;
}

class AtlasExplorerProgress {
  const AtlasExplorerProgress({
    required this.xp,
    required this.dailyContractsCompleted,
  });

  static const int xpPerPin = 100;
  static const int xpPerDailyContract = 250;
  static const int xpPerRank = 500;
  static const List<String> rankNames = [
    'Küsten-Neuling',
    'Pfadfinder',
    'Kartograf',
    'Wegweiser',
    'Küstenlegende',
  ];

  factory AtlasExplorerProgress.fromCounts({
    required int completedPins,
    required int dailyContractsCompleted,
  }) {
    if (completedPins < 0 || dailyContractsCompleted < 0) {
      throw ArgumentError('Explorer progress counts cannot be negative.');
    }
    return AtlasExplorerProgress(
      xp: completedPins * xpPerPin +
          dailyContractsCompleted * xpPerDailyContract,
      dailyContractsCompleted: dailyContractsCompleted,
    );
  }

  final int xp;
  final int dailyContractsCompleted;

  int get level => xp ~/ xpPerRank + 1;
  String get rank =>
      rankNames[(level - 1).clamp(0, rankNames.length - 1).toInt()];
  int get xpIntoRank => xp % xpPerRank;
  double get rankFraction => xpIntoRank / xpPerRank;
  int get xpToNextRank => xpPerRank - xpIntoRank;
}

String formatAtlasDistance(double distanceKm) {
  if (!distanceKm.isFinite || distanceKm <= 0) return '0 m';
  if (distanceKm < 1) return '${(distanceKm * 1000).round()} m';
  final rounded = (distanceKm * 10).round() / 10;
  return '${rounded.toStringAsFixed(1).replaceAll('.', ',')} km';
}

int atlasTravelTimeMinutes(double distanceKm, double topSpeedKmh) {
  if (!distanceKm.isFinite ||
      !topSpeedKmh.isFinite ||
      distanceKm <= 0 ||
      topSpeedKmh <= 0) {
    return 0;
  }
  return (distanceKm / topSpeedKmh * 60).ceil().clamp(1, 1000000).toInt();
}

String formatAtlasStat(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();
