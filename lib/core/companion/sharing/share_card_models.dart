import 'dart:ui' show Color;

import '../../../models/atlas_pin.dart';
import '../daily_hunt/explorer_rank.dart';

/// Layouts of the 9:16 creator share card.
enum ShareCardMode {
  /// Completion ring, explorer rank and the KPI grid.
  progressOverview,

  /// One discovered place or vault code above the KPI grid.
  spotHighlight,
}

/// Discovery count of one district.
class ShareCardDistrictStat {
  const ShareCardDistrictStat({
    required this.nameDe,
    required this.completed,
    required this.total,
  });

  static const fallbackNameDe = 'Noch kein Bezirk';

  final String nameDe;
  final int completed;
  final int total;

  double get percent => total <= 0 ? 0 : completed / total * 100;

  /// The district with the most discovered places. Ties prefer the higher
  /// share, then alphabetical order. Before the first find use alphabetical order.
  static ShareCardDistrictStat favoriteOf(
    Iterable<AtlasPin> pins,
    Set<String> completedPinIds,
  ) {
    final totals = <String, int>{};
    final found = <String, int>{};
    for (final pin in pins) {
      totals[pin.district] = (totals[pin.district] ?? 0) + 1;
      if (completedPinIds.contains(pin.id)) {
        found[pin.district] = (found[pin.district] ?? 0) + 1;
      }
    }
    ShareCardDistrictStat? best;
    for (final entry in found.entries) {
      final candidate = ShareCardDistrictStat(
        nameDe: entry.key,
        completed: entry.value,
        total: totals[entry.key] ?? entry.value,
      );
      if (best == null || candidate._ranksAbove(best)) best = candidate;
    }
    if (best != null) return best;
    final name = totals.isEmpty
        ? fallbackNameDe
        : (totals.keys.toList()..sort()).first;
    return ShareCardDistrictStat(
      nameDe: name,
      completed: 0,
      total: totals[name] ?? 0,
    );
  }

  bool _ranksAbove(ShareCardDistrictStat other) {
    if (completed != other.completed) return completed > other.completed;
    // Cross-multiplied shares compare without rounding.
    final share = completed * other.total;
    final otherShare = other.completed * total;
    if (share != otherShare) return share > otherShare;
    return nameDe.compareTo(other.nameDe) < 0;
  }
}

/// One tile of the 2×2 KPI grid.
class ShareCardKpi {
  const ShareCardKpi({
    required this.labelDe,
    required this.primaryDe,
    this.secondaryDe,
  });

  final String labelDe;
  final String primaryDe;
  final String? secondaryDe;

  String get valueDe =>
      secondaryDe == null ? primaryDe : '$primaryDe · $secondaryDe';
}

/// Immutable snapshot rendered by the 9:16 share card.
class ShareCardData {
  ShareCardData({
    this.mode = ShareCardMode.progressOverview,
    required double completionPercent,
    required this.completedCount,
    required this.totalCount,
    required this.explorerLevel,
    required this.explorerRankTitleDe,
    required this.explorerXp,
    required this.favoriteDistrictNameDe,
    required double favoriteDistrictPercent,
    required this.huntStreakDays,
    required this.displayPlayerName,
    this.masked = false,
    this.themeAccentColor = defaultAccentColor,
    this.spotTitle,
    this.spotCategoryDe,
    this.spotDistrictDe,
    this.formattedCoords,
    this.spotCode,
  })  : completionPercent = _clampPercent(completionPercent),
        favoriteDistrictPercent = _clampPercent(favoriteDistrictPercent);

  /// Progress card for [completedCount] of [totalCount] discovered places.
  factory ShareCardData.progress({
    required int completedCount,
    required int totalCount,
    required ExplorerRank rank,
    required ShareCardDistrictStat favoriteDistrict,
    required int huntStreakDays,
    required String displayPlayerName,
    bool masked = false,
    Color themeAccentColor = defaultAccentColor,
  }) {
    final total = totalCount < 0 ? 0 : totalCount;
    final completed = completedCount.clamp(0, total).toInt();
    return ShareCardData(
      completionPercent: total == 0 ? 0 : completed / total * 100,
      completedCount: completed,
      totalCount: total,
      explorerLevel: rank.level,
      explorerRankTitleDe: rank.titleDe,
      explorerXp: rank.xp,
      favoriteDistrictNameDe: favoriteDistrict.nameDe,
      favoriteDistrictPercent: favoriteDistrict.percent,
      huntStreakDays: huntStreakDays < 0 ? 0 : huntStreakDays,
      displayPlayerName: displayPlayerName,
      masked: masked,
      themeAccentColor: themeAccentColor,
    );
  }

  static const defaultAccentColor = Color(0xFF38BDF8);
  static const hashtag = '#ATLAS030';
  static const progressLabelDe = 'GESAMT-FORTSCHRITT';
  static const rankLabelDe = 'EXPLORER-RANG';
  static const districtLabelDe = 'LIEBLINGSBEZIRK';
  static const streakLabelDe = 'JAGD-STREAK';

  final ShareCardMode mode;

  /// Share of discovered places, `0.0..100.0`.
  final double completionPercent;
  final int completedCount;
  final int totalCount;
  final int explorerLevel;
  final String explorerRankTitleDe;
  final int explorerXp;
  final String favoriteDistrictNameDe;
  final double favoriteDistrictPercent;
  final int huntStreakDays;

  /// Player name as shown on the card; `ATLAS AGENT` in Streamer Mode.
  final String displayPlayerName;
  final bool masked;
  final Color themeAccentColor;
  final String? spotTitle;
  final String? spotCategoryDe;
  final String? spotDistrictDe;
  final String? formattedCoords;

  /// Vault combination when the spot is a vault code.
  final String? spotCode;

  bool get showsSpot =>
      mode == ShareCardMode.spotHighlight && spotTitle != null;
  bool get isVaultSpot => spotCode != null;
  bool get isComplete => totalCount > 0 && completedCount >= totalCount;
  double get completionFraction => completionPercent / 100;
  String get completionLabelDe => formatShareCardPercentDe(completionPercent);
  String get rankPillDe => 'RANG $explorerLevel · $explorerRankTitleDe';
  String get streakDe =>
      huntStreakDays == 1 ? '1 Tag Serie' : '$huntStreakDays Tage Serie';

  /// `KOORD. X, Y` for places, `CODE …` for vault codes.
  String? get spotReadoutDe {
    final code = spotCode;
    if (code != null) return 'CODE $code';
    final coords = formattedCoords;
    return coords == null ? null : 'KOORD. $coords';
  }

  List<ShareCardKpi> get kpis => [
        ShareCardKpi(
          labelDe: progressLabelDe,
          primaryDe: completionLabelDe,
          secondaryDe: '$completedCount / $totalCount Orte',
        ),
        ShareCardKpi(
          labelDe: rankLabelDe,
          primaryDe: 'Rang $explorerLevel',
          secondaryDe: '${formatAtlasXp(explorerXp)} XP',
        ),
        ShareCardKpi(
          labelDe: districtLabelDe,
          primaryDe: favoriteDistrictNameDe,
          secondaryDe: '${wholeShareCardPercent(favoriteDistrictPercent)} %',
        ),
        ShareCardKpi(labelDe: streakLabelDe, primaryDe: streakDe),
      ];

  /// Caption handed to the share sheet next to the PNG.
  String get shareTextDe {
    final title = spotTitle;
    if (mode == ShareCardMode.spotHighlight && title != null) {
      final details = [spotCategoryDe, spotDistrictDe, spotReadoutDe]
          .whereType<String>()
          .join(' · ');
      final lead = isVaultSpot ? 'Tresor geknackt' : 'Fundort entdeckt';
      return '$lead: $title${details.isEmpty ? '' : ' · $details'} $hashtag';
    }
    return 'Mein ATLAS 030 Fortschritt: $completionLabelDe entdeckt · '
        'Rang $explorerLevel $explorerRankTitleDe · '
        'Lieblingsbezirk $favoriteDistrictNameDe · $streakDe $hashtag';
  }

  /// Plain-text card copied to the clipboard when no share sheet exists.
  String get fallbackSummaryDe {
    final lines = [
      'ATLAS 030 · 9:16 Share-Card',
      '$displayPlayerName · $rankPillDe',
    ];
    final title = spotTitle;
    if (mode == ShareCardMode.spotHighlight && title != null) {
      lines.add('${isVaultSpot ? 'TRESOR-CODE' : 'FUNDORT'}: $title');
      final details = [spotCategoryDe, spotDistrictDe, spotReadoutDe]
          .whereType<String>()
          .join(' · ');
      if (details.isNotEmpty) lines.add(details);
    }
    for (final kpi in kpis) {
      lines.add('${kpi.labelDe}: ${kpi.valueDe}');
    }
    lines.add(hashtag);
    return lines.join('\n');
  }

  /// Unique PNG name, so share targets never show a cached older card.
  String fileNameFor(int epochMs) =>
      'atlas030_${showsSpot ? 'fundort' : 'fortschritt'}_'
      '${epochMs < 0 ? 0 : epochMs}.png';

  ShareCardData withSpot({
    required String title,
    required String categoryDe,
    required String districtDe,
    String? formattedCoords,
    String? code,
  }) =>
      ShareCardData(
        mode: ShareCardMode.spotHighlight,
        completionPercent: completionPercent,
        completedCount: completedCount,
        totalCount: totalCount,
        explorerLevel: explorerLevel,
        explorerRankTitleDe: explorerRankTitleDe,
        explorerXp: explorerXp,
        favoriteDistrictNameDe: favoriteDistrictNameDe,
        favoriteDistrictPercent: favoriteDistrictPercent,
        huntStreakDays: huntStreakDays,
        displayPlayerName: displayPlayerName,
        masked: masked,
        themeAccentColor: themeAccentColor,
        spotTitle: title,
        spotCategoryDe: categoryDe,
        spotDistrictDe: districtDe,
        formattedCoords: formattedCoords,
        spotCode: code,
      );
}

/// German one-decimal percentage such as `42,5 %`.
String formatShareCardPercentDe(double percent) {
  final value = _clampPercent(percent);
  var tenths = (value * 10).round();
  // Rounding must never claim 100 % before everything is found.
  if (tenths >= 1000 && value < 100) tenths = 999;
  if (tenths >= 1000) return '100 %';
  return '${tenths ~/ 10},${tenths % 10} %';
}

/// Whole percentage that only reaches 100 when complete.
int wholeShareCardPercent(double percent) {
  final value = _clampPercent(percent);
  final rounded = value.round();
  return rounded >= 100 && value < 100 ? 99 : rounded;
}

final _accentHexPattern = RegExp(r'^#([0-9a-fA-F]{6})$');

/// Parses a world-pack accent such as `#42D3C5`.
Color? parseAtlasAccentHex(String? hex) {
  final match = _accentHexPattern.firstMatch(hex?.trim() ?? '');
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

double _clampPercent(double value) =>
    value.isFinite ? value.clamp(0.0, 100.0).toDouble() : 0.0;
