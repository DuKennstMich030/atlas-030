import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/companion/trophies/trophy_notification_queue.dart';
import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/companion/companion_widgets.dart';
import '../widgets/creator/share_card_sheet.dart';
import '../widgets/creator/share_card_canvas.dart';
import '../widgets/daily_hunt/daily_hunt_hud_card.dart';
import '../widgets/map/map_geometry.dart';
import 'atlas_map_screen.dart';
import 'atlas_widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, this.onShowMap, this.onMapJump});

  final VoidCallback? onShowMap;
  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final sets = state.collectibleSets.any((item) => item.chapterMin <= state.activeChapter);
    final wildlife = state.wildlife.any((item) => item.chapterMin <= state.activeChapter);
    return DefaultTabController(
      length: 4 + (sets ? 1 : 0) + (wildlife ? 1 : 0),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Checkliste'),
          actions: [
            IconButton(
              key: const ValueKey('progress-share-card'),
              tooltip: ShareCardGeneratorSheet.entryLabelDe,
              onPressed: state.isLoading || state.error != null
                  ? null
                  : () => ShareCardGeneratorSheet.show(context),
              icon: const Icon(Icons.ios_share),
            ),
            IconButton(
              tooltip: state.spoilerShieldEnabled
                  ? 'Spoiler-Schutz ausschalten'
                  : 'Spoiler-Schutz einschalten',
              onPressed: () => state.setSpoilerShieldEnabled(
                !state.spoilerShieldEnabled,
              ),
              icon: Icon(state.spoilerShieldEnabled
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: EdgeInsets.symmetric(horizontal: 8),
            labelPadding: EdgeInsets.symmetric(horizontal: 14),
            dividerColor: Colors.transparent,
            tabs: [
              Tab(text: 'Übersicht'),
              Tab(text: 'Trophäen'),
              Tab(text: 'Story-Kapitel'),
              Tab(text: 'Sammelkarten'),
              if (sets) const Tab(text: 'Sammelsets'),
              if (wildlife) const Tab(text: 'Tierwelt'),
            ],
          ),
        ),
        body: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : state.error != null
                ? Center(
                    child: AtlasCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Die Daten konnten nicht geladen werden.'),
                          TextButton(
                            onPressed: state.load,
                            child: const Text('Erneut versuchen'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SafeArea(top: false, child: Padding(
                  // SafeArea adds the system inset: inset + 84 in total.
                  padding: const EdgeInsets.only(bottom: kBottomNavClearance),
                  child: TabBarView(
                    children: [
                      _OverviewTab(onMapJump: onMapJump, onShowMap: onShowMap),
                      const _TrophiesTab(),
                      const _ChaptersTab(),
                      _TradingCardsTab(onMapJump: onMapJump),
                      if (sets) _CollectibleSetsTab(onMapJump: onMapJump),
                      if (wildlife) const _WildlifeTab(),
                    ],
                  ))),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.onMapJump, required this.onShowMap});

  final ValueChanged<String>? onMapJump;
  final VoidCallback? onShowMap;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final byDistrict = <String, List<AtlasPin>>{};
    final completed = state.completedPinIds;
    final next = state.unlockedPins.where((p) =>
        p.isSpoilerSensitive && !completed.contains(p.id)).take(3);
    for (final pin in state.pins) {
      (byDistrict[pin.district] ??= []).add(pin);
    }
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        AtlasCard(
          child: Row(
            children: [
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: const Size.square(92),
                        painter: ShareProgressRingPainter(
                          fraction: state.weightedCompletionFraction,
                          accent: AtlasColors.accent,
                        ),
                      ),
                    ),
                    Text(
                      '${(state.weightedCompletionFraction * 100).floor()}%',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('GEWICHTETER GESAMTFORTSCHRITT',
                        style: TextStyle(
                            color: AtlasColors.muted,
                            fontSize: 11,
                            letterSpacing: 1.1)),
                    const SizedBox(height: 8),
                    Text(
                      '${state.discoveredPinCount} von ${state.pins.length} Orten',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${state.unlockedTrophyIds.length} Trophäen · '
                      '${state.collectibleCounts.values.fold<int>(0, (a, b) => a + b)} Sammelstücke',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      key: const ValueKey('progress-overview-share-card'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => ShareCardGeneratorSheet.show(context),
                      icon: const Icon(Icons.ios_share, size: 17),
                      label: const Text(ShareCardGeneratorSheet.entryLabelDe),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DailyHuntHudCard(
          hunt: state.dailyHuntState,
          explorerLevel: state.explorerLevel,
          rankTitleDe: state.explorerRankTitleDe,
          explorerXp: state.explorerXp,
          levelFraction: state.explorerRank.levelFraction,
          xpToNextLevel: state.explorerRank.xpToNextLevel,
          onTaskTap: (task) {
            final id = state.focusDailyHuntTask(task);
            if (id != null) {
              onMapJump?.call(id);
            } else {
              onShowMap?.call();
            }
          },
        ),
        if (next.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Nächste unentdeckte Secrets', style: Theme.of(context).textTheme.titleMedium),
          for (final pin in next)
            ListTile(
              title: Text(pin.publicTitle),
              subtitle: Text(pin.district),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => onMapJump?.call(pin.id),
            ),
        ],
        const SizedBox(height: 16),
        _NowOrNeverSection(onMapJump: onMapJump),
        _MissableWarning(onMapJump: onMapJump),
        const SizedBox(height: 20),
        Text('BEZIRKE', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        for (final district in byDistrict.keys.toList()..sort())
          _DistrictBar(
            district: district,
            pins: byDistrict[district]!,
            completed: completed,
          ),
        const SizedBox(height: 20),
        if (state.contracts.isNotEmpty)
          Text('TAGESAUFTRÄGE', style: Theme.of(context).textTheme.labelLarge),
          for (final contract in state.contracts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AtlasCard(
                padding: EdgeInsets.zero,
                child: CheckboxListTile(
                  value: state.completedContractIds.contains(contract.id),
                  onChanged: contract.chapterMin > state.activeChapter
                      ? null
                      : (_) => state.toggleContractCompleted(contract.id),
                  title: Text(contract.title),
                  subtitle: Text(
                      '${contract.district} · ${contract.xp} XP'
                      '${contract.chapterMin > state.activeChapter ? ' · Ab Kapitel ${contract.chapterMin}' : ''}'),
                  secondary: const Icon(Icons.assignment_outlined,
                      color: AtlasColors.accent),
                ),
              ),
            ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _MissableWarning extends StatelessWidget {
  const _MissableWarning({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final pins = state.pins
        .where((pin) =>
            pin.missable &&
            pin.chapterMin <= state.activeChapter &&
            !state.completedPinIds.contains(pin.id))
        .toList();
    final trophies = state.openMissableTrophies;
    final secrets = state.openMissableSecrets;
    if (pins.isEmpty && trophies.isEmpty && secrets.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('missable-warning'),
      color: const Color(0xFF3B2918),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide.none,
      ),
      child: Theme(
        data: theme.copyWith(
          dividerColor: Colors.transparent,
          dividerTheme: const DividerThemeData(
            color: Colors.transparent,
            space: 0,
            thickness: 0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Verpassbares noch offen',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              const Text(
                  'Diese Einträge sind für deinen aktiven Kapitelbereich relevant.'),
              for (final pin in pins)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(pin.publicTitle),
                  subtitle: Text('${pin.district} · Kap. ${pin.chapterMin}'),
                  trailing: IconButton(
                    tooltip: 'Auf der Karte zeigen',
                    onPressed: () => onMapJump?.call(pin.id),
                    icon: const Icon(Icons.map_outlined),
                  ),
                ),
              for (final secret in secrets)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(secret.title),
                  subtitle: Text('${secret.district} · ${secret.timeWindow}'),
                  trailing: IconButton(
                    tooltip: 'Auf der Karte zeigen',
                    onPressed: () => onMapJump?.call(secret.linkedPinId),
                    icon: const Icon(Icons.map_outlined),
                  ),
                ),
              for (final trophy in trophies)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(trophy.title),
                  subtitle: Text('Trophäe · Kap. ${trophy.chapterMin}'),
                  trailing: IconButton(
                    tooltip: 'Als erledigt markieren',
                    onPressed: () => state.toggleTrophyCompleted(trophy.id),
                    icon: const Icon(Icons.check_circle_outline),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DistrictMapThumbnail extends StatelessWidget {
  const DistrictMapThumbnail({super.key, required this.pins});
  final List<AtlasPin> pins;

  @override
  Widget build(BuildContext context) {
    if (pins.isEmpty) return const SizedBox.shrink();
    final center = districtCenter(pins);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 42,
        child: OverflowBox(
          minWidth: 168, maxWidth: 168, minHeight: 168, maxHeight: 168,
          alignment: Alignment(
            ((center.dx - .5) * 8 / 3).clamp(-1.0, 1.0).toDouble(),
            ((center.dy - .5) * 8 / 3).clamp(-1.0, 1.0).toDouble(),
          ),
          child: const RepaintBoundary(child: MapArtwork()),
        ),
      ),
    );
  }
}

class _DistrictBar extends StatelessWidget {
  const _DistrictBar({
    required this.district,
    required this.pins,
    required this.completed,
  });

  final String district;
  final List<AtlasPin> pins;
  final Set<String> completed;

  @override
  Widget build(BuildContext context) {
    final count = pins.where((pin) => completed.contains(pin.id)).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Row(
            children: [
              DistrictMapThumbnail(pins: pins),
              const SizedBox(width: 10),
              Expanded(child: Text(district)),
              Text('$count / ${pins.length}',
                  style: const TextStyle(color: AtlasColors.accent)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: pins.isEmpty ? 0 : count / pins.length,
            color: AtlasColors.accent,
            backgroundColor: AtlasColors.surfaceRaised,
          ),
        ],
      ),
    );
  }
}

class _TrophiesTab extends StatelessWidget {
  const _TrophiesTab();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('PLATIN-ROADMAP', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 10),
        for (final trophy in TrophyEvaluator.catalog)
          ListTile(
            leading: Icon(state.unlockedTrophyIds.contains(trophy.id)
                ? Icons.emoji_events : Icons.lock_outline),
            title: Text(trophy.titleDe),
            subtitle: Text(trophy.secret && !state.unlockedTrophyIds.contains(trophy.id)
                ? 'Geheime Trophäe' : trophy.descriptionDe),
            trailing: _TierBadge(tier: trophy.rarity.labelDe),
          ),
        for (final trophy in state.trophies)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AtlasCard(
              padding: EdgeInsets.zero,
              child: CheckboxListTile(
                value: state.completedTrophyIds.contains(trophy.id),
                onChanged: trophy.chapterMin > state.activeChapter
                    ? null
                    : (_) => state.toggleTrophyCompleted(trophy.id),
                title: Row(
                  children: [
                    _TierBadge(tier: trophy.tier),
                    const SizedBox(width: 8),
                    Expanded(child: Text(trophy.title)),
                  ],
                ),
                subtitle: Text(
                  state.spoilerShieldEnabled &&
                          trophy.chapterMin > state.activeChapter
                      ? 'Beschreibung verborgen · Ab Kap. ${trophy.chapterMin}'
                      : '${trophy.description} · Gewicht ${trophy.weight}'
                          '${trophy.missable ? ' · Verpassbar' : ''}',
                ),
                controlAffinity: ListTileControlAffinity.trailing,
              ),
            ),
          ),
      ],
    );
  }
}

class _TierBadge extends StatelessWidget {
  const _TierBadge({required this.tier});

  final String tier;

  @override
  Widget build(BuildContext context) {
    final color = switch (tier) {
      'Bronze' => const Color(0xFFCD8C59),
      'Silber' => const Color(0xFFC5D4DF),
      'Gold' => const Color(0xFFF0C75E),
      _ => const Color(0xFF78D8E8),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Text(tier, style: TextStyle(color: color, fontSize: 11)),
      ),
    );
  }
}

class _ChaptersTab extends StatelessWidget {
  const _ChaptersTab();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final chapter in state.chapters)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AtlasCard(
              child: ListTile(
                key: ValueKey('chapter-tile-${chapter.id}'),
                contentPadding: const EdgeInsets.only(right: 12),
                leading: CircleAvatar(
                  backgroundColor: chapter.id <= state.activeChapter
                      ? AtlasColors.accent
                      : AtlasColors.surfaceRaised,
                  child: Text('${chapter.id}'),
                ),
                title: Text('Kap. ${chapter.id} · ${chapter.title}'),
                subtitle: Text(
                  state.spoilerShieldEnabled &&
                          chapter.id > state.activeChapter
                      ? 'Inhalt bis zur Freigabe verborgen'
                      : chapter.summary,
                ),
                onTap: () => state.setActiveChapter(chapter.id),
                trailing: chapter.id == state.activeChapter
                    ? const Icon(Icons.flag_outlined,
                        color: AtlasColors.accent)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _CollectibleSetsTab extends StatelessWidget {
  const _CollectibleSetsTab({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final set in state.collectibleSets.where((s) => s.chapterMin <= state.activeChapter))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AtlasCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(set.title, style: Theme.of(context).textTheme.titleMedium),
                  Text('${set.district} · ${state.collectibleCounts[set.id] ?? 0} / ${set.targetCount}'),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (state.collectibleCounts[set.id] ?? 0) /
                        set.targetCount,
                    color: AtlasColors.accent,
                    backgroundColor: AtlasColors.surfaceRaised,
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Sammelstand verringern',
                        onPressed: (state.collectibleCounts[set.id] ?? 0) == 0
                            ? null
                            : () async {
                                await HapticFeedback.selectionClick();
                                state.setCollectibleCount(
                                  set.id,
                                  (state.collectibleCounts[set.id] ?? 0) - 1,
                                );
                              },
                        icon: const Icon(Icons.remove),
                      ),
                      Text('${state.collectibleCounts[set.id] ?? 0}'),
                      IconButton(
                        tooltip: 'Sammelstand erhöhen',
                        onPressed:
                            (state.collectibleCounts[set.id] ?? 0) >=
                                    set.targetCount
                                ? null
                                : () async {
                                    await HapticFeedback.selectionClick();
                                    state.setCollectibleCount(
                                      set.id,
                                      (state.collectibleCounts[set.id] ?? 0) +
                                          1,
                                    );
                                  },
                        icon: const Icon(Icons.add),
                      ),
                      const Spacer(),
                      Text('Ziel ${set.targetCount}'),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => onMapJump?.call(set.linkedPinId),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Auf der Karte zeigen'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _WildlifeTab extends StatelessWidget {
  const _WildlifeTab();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final item in state.wildlife.where((w) => w.chapterMin <= state.activeChapter))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AtlasCard(
              padding: EdgeInsets.zero,
              child: CheckboxListTile(
                value: state.scannedWildlifeIds.contains(item.id),
                onChanged: item.chapterMin > state.activeChapter
                    ? null
                    : (_) => state.toggleWildlifeScanned(item.id),
                title: Text(item.species),
                subtitle: Text(_joinUniqueMetadata([
                  item.district,
                  item.habitat,
                  item.rarity,
                ])),
              ),
            ),
          ),
      ],
    );
  }
}

String _joinUniqueMetadata(Iterable<String> fields) {
  final seen = <String>{};
  return fields
      .expand((field) => field.split('·'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty && seen.add(part.toLowerCase()))
      .join(' · ');
}

/// „Jetzt noch holen“ pill with the open one-way entries of the active
/// chapter. The pill state is a scoped [ValueNotifier].
class _NowOrNeverSection extends StatefulWidget {
  const _NowOrNeverSection({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  State<_NowOrNeverSection> createState() => _NowOrNeverSectionState();
}

class _NowOrNeverSectionState extends State<_NowOrNeverSection> {
  final _expanded = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _expanded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pins = context.select<AtlasState, List<AtlasPin>>((s) => s.nowOrNeverPins);
    return ValueListenableBuilder<bool>(
      valueListenable: _expanded,
      builder: (context, expanded, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NowOrNeverPill(
            selected: expanded,
            count: pins.length,
            onChanged: (value) => _expanded.value = value,
          ),
          if (expanded && pins.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('In diesem Kapitel ist gerade nichts verpassbar offen.'),
            ),
          if (expanded)
            for (final pin in pins)
              _ChecklistToggleTile(
                key: ValueKey('now-or-never-${pin.id}'),
                pin: pin,
                onMapJump: widget.onMapJump,
              ),
        ],
      ),
    );
  }
}

/// Checklist row with a tactile completion toggle.
class _ChecklistToggleTile extends StatelessWidget {
  const _ChecklistToggleTile({super.key, required this.pin, this.onMapJump});

  final AtlasPin pin;
  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final done = context.select<AtlasState, bool>(
      (s) => s.completedPinIds.contains(pin.id),
    );
    final state = context.read<AtlasState>();
    return CheckboxListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done,
      onChanged: (_) {
        atlasSelectionHaptic();
        state.togglePinCompleted(pin.id);
      },
      title: Text(pin.publicTitle),
      subtitle: Text(
        '${pin.district} · ${pin.availabilityType.labelDe}'
        '${pin.interiorGroupId != null ? ' · Vor Verlassen mitnehmen' : ''}',
      ),
      secondary: onMapJump == null
          ? null
          : IconButton(
              tooltip: 'Auf der Karte zeigen',
              onPressed: () => onMapJump!(pin.id),
              icon: const Icon(Icons.map_outlined),
            ),
    );
  }
}

/// 18-set trading card overview plus the cards hidden inside interiors.
class _TradingCardsTab extends StatelessWidget {
  const _TradingCardsTab({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final completed = state.savePlan.completedCardSets;
    final cards = state.packIndex.byCategory('trading_card');
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        AtlasCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('SAMMELKARTEN · 18 SETS',
                        style: TextStyle(color: AtlasColors.muted, fontSize: 11, letterSpacing: 1.1)),
                  ),
                  Text('${completed.length} / ${AtlasSavePlan.cardSetCount}',
                      key: const ValueKey('card-sets-progress'),
                      style: const TextStyle(color: AtlasColors.accent, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var set = 1; set <= AtlasSavePlan.cardSetCount; set++)
                    FilterChip(
                      key: ValueKey('card-set-$set'),
                      showCheckmark: false,
                      selected: completed.contains(set),
                      label: Text('Set ${set.toString().padLeft(2, '0')}'),
                      onSelected: (_) {
                        atlasSelectionHaptic();
                        state.toggleTradingCardSet(set);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 6),
              const Text('Markiere ein Set, sobald alle Karten darin gesammelt sind.',
                  style: TextStyle(color: AtlasColors.muted, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('KARTEN IN INNENRÄUMEN', style: Theme.of(context).textTheme.labelLarge),
        if (cards.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('Noch keine bestätigten Fundorte in diesem Weltpaket.'),
          ),
        for (final pin in cards)
          if (pin.chapterMin <= state.activeChapter)
            _ChecklistToggleTile(
              key: ValueKey('trading-card-${pin.id}'),
              pin: pin,
              onMapJump: onMapJump,
            ),
      ],
    );
  }
}
