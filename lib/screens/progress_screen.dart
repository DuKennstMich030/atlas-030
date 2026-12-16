import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/creator/share_card_sheet.dart';
import 'atlas_widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, this.onBackDeck, this.onMapJump});

  final VoidCallback? onBackDeck;
  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          leading: onBackDeck == null
              ? null
              : IconButton(
                  tooltip: 'Zum Taktik-Deck',
                  onPressed: onBackDeck,
                  icon: const Icon(Icons.arrow_back),
                ),
          title: const Text('Fortschritt'),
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
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: EdgeInsets.symmetric(horizontal: 8),
            labelPadding: EdgeInsets.symmetric(horizontal: 14),
            dividerColor: Colors.transparent,
            tabs: [
              Tab(text: 'Übersicht'),
              Tab(text: 'Trophäen'),
              Tab(text: 'Story-Kapitel'),
              Tab(text: 'Sammelsets'),
              Tab(text: 'Tierwelt'),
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
                : TabBarView(
                    children: [
                      _OverviewTab(onMapJump: onMapJump),
                      const _TrophiesTab(),
                      const _ChaptersTab(),
                      _CollectibleSetsTab(onMapJump: onMapJump),
                      const _WildlifeTab(),
                    ],
                  ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final byDistrict = <String, List<AtlasPin>>{};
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
                    CircularProgressIndicator(
                      value: state.weightedCompletionFraction,
                      strokeWidth: 8,
                      backgroundColor: AtlasColors.surfaceRaised,
                      color: AtlasColors.accent,
                    ),
                    Text(
                      '${(state.weightedCompletionFraction * 100).round()}%',
                      style: Theme.of(context).textTheme.titleLarge,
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
                      '${state.completedPinIds.length} von ${state.pins.length} Orten · '
                      '${state.completedContractIds.length} von ${state.contracts.length} Aufträgen',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${state.completedTrophyIds.length} Trophäen · '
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
        _MissableWarning(onMapJump: onMapJump),
        const SizedBox(height: 20),
        Text('BEZIRKE', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        for (final district in byDistrict.keys.toList()..sort())
          _DistrictBar(
            district: district,
            pins: byDistrict[district]!,
            completed: state.completedPinIds,
          ),
        const SizedBox(height: 20),
        Text('TAGESAUFTRÄGE', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        if (state.contracts.isEmpty)
          const AtlasEmptyState(
            icon: Icons.assignment_outlined,
            title: 'Keine Aufträge',
            message: 'Aktuell sind keine Aufträge verfügbar.',
          )
        else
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
        _BackupActions(state: state),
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
                  title: Text(pin.title),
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
        for (final set in state.collectibleSets)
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
        for (final item in state.wildlife)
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
                subtitle: Text(
                    '${item.district} · ${item.habitat} · ${item.rarity}'),
              ),
            ),
          ),
      ],
    );
  }
}

class _BackupActions extends StatelessWidget {
  const _BackupActions({required this.state});

  final AtlasState state;

  @override
  Widget build(BuildContext context) {
    if (StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DATENSICHERUNG', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          const Text(
            'Export & Import: ${StreamerModeProvider.hiddenNoticeDe}',
            key: ValueKey('progress-backup-hidden'),
          ),
        ],
      );
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DATENSICHERUNG', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          const Text('Fortschritt als JSON sichern oder wiederherstellen.'),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await Clipboard.setData(
                        ClipboardData(text: await state.exportBackup()));
                    if (context.mounted) _message(context, 'Sicherung kopiert.');
                  } catch (_) {
                    if (context.mounted) {
                      _message(context, 'Sicherung konnte nicht kopiert werden.');
                    }
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Exportieren'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final data = (await Clipboard.getData(Clipboard.kTextPlain))
                        ?.text;
                    if (!context.mounted) return;
                    if (data == null || data.trim().isEmpty) {
                      _message(context, 'Die Zwischenablage ist leer.');
                      return;
                    }
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Sicherung importieren?'),
                        content: const Text(
                            'Der aktuelle Fortschritt wird durch die Sicherung ersetzt.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Abbrechen'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Importieren'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true) return;
                    await state.importBackup(data);
                    if (context.mounted) {
                      _message(context, 'Sicherung wiederhergestellt.');
                    }
                  } catch (_) {
                    if (context.mounted) {
                      _message(context, 'Sicherung ungültig oder nicht verfügbar.');
                    }
                  }
                },
                icon: const Icon(Icons.paste),
                label: const Text('Importieren'),
              ),
            ],
          ),
        ],
      );
  }
}

void _message(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
