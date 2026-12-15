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
