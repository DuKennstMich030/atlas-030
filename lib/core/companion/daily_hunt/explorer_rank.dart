/// Explorer rank on a linear 500 XP curve, capped at level 50.
class ExplorerRank {
  const ExplorerRank._({required this.xp, required this.level});

  factory ExplorerRank.fromXp(int xp) {
    final safeXp = xp < 0 ? 0 : xp;
    final level = (safeXp ~/ xpPerLevel + 1).clamp(1, maxLevel).toInt();
    return ExplorerRank._(xp: safeXp, level: level);
  }

  static const xpPerLevel = 500;
  static const maxLevel = 50;
  static const levelsPerTitle = 5;
  static const titlesDe = [
    'Strandläufer',
    'Pfadfinder',
    'Kartograf',
    'Wegweiser',
    'Hafenlotse',
    'Riffläufer',
    'Sturmsegler',
    'Navigator',
    'Kapitän',
    'Küstenlegende',
  ];

  final int xp;
  final int level;

  String get titleDe => titlesDe[(level - 1) ~/ levelsPerTitle];
  bool get isMaxLevel => level == maxLevel;
  int get xpIntoLevel =>
      isMaxLevel ? xpPerLevel : xp - (level - 1) * xpPerLevel;
  int get xpToNextLevel => isMaxLevel ? 0 : xpPerLevel - xpIntoLevel;
  double get levelFraction => isMaxLevel ? 1 : xpIntoLevel / xpPerLevel;
}

/// German thousands grouping, e.g. `12.500`.
String formatAtlasXp(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}
