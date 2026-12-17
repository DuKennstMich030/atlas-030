import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../services/atlas_search_engine.dart';
import '../theme/atlas_theme.dart';
import 'atlas_widgets.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.onNavigate, this.onBackDeck});

  final void Function(int tab, {int? arsenalSection, String? targetId}) onNavigate;
  final VoidCallback? onBackDeck;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  late final TextEditingController _search;
  String _selectedCategory = 'Alle';
  bool _showAllRecommendations = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    if (_search.text != state.query) {
      _search.value = TextEditingValue(text: state.query, selection: TextSelection.collapsed(offset: state.query.length));
    }
    final progress = state.progress;
    final chapter = state.activeChapter;
    final hiddenByStoryShieldCount = state.allCatalogHiddenCount;
    final results = state.allSearchResults.toList()
      ..sort((first, second) {
        final firstRank = _searchRank(first, state.query);
        final secondRank = _searchRank(second, state.query);
        final rankDifference = firstRank.compareTo(secondRank);
        return rankDifference != 0
            ? rankDifference
            : first.title.compareTo(second.title);
      });
    final visibleResults = results
        .where((entry) => _matchesCategory(entry, _selectedCategory))
        .toList(growable: false);
    final isCuratedHome = state.query.trim().isEmpty &&
        _selectedCategory == 'Alle' &&
        !_showAllRecommendations;
    final recommendations = _curateRecommendations(results);
    final catalogTotal = state.pins.length +
        state.codes.length +
        state.vehicles.length +
        state.gear.length +
        state.safehouses.length;
    final unlockedCatalog = state.pins.where((item) => item.chapterMin <= chapter).length +
        state.codes.where((item) => item.chapterMin <= chapter).length +
        state.vehicles.where((item) => item.chapterMin <= chapter).length +
        state.gear.where((item) => item.chapterMin <= chapter).length +
        state.safehouses.where((item) => item.chapterMin <= chapter).length;
    final completed = state.completedPinIds;
    final openPins = state.pins.where((pin) =>
        pin.chapterMin <= chapter && !completed.contains(pin.id));
    AtlasPin? nextPin;
    for (final id in state.routePinIds) {
      for (final pin in openPins) {
        if (pin.id == id) {
          nextPin = pin;
          break;
        }
      }
      if (nextPin != null) break;
    }
    nextPin ??= openPins.isEmpty ? null : openPins.first;
    final target = nextPin;
    return AtlasPage(
      eyebrow: 'ATLAS 030 / ÜBERSICHT',
      title: 'Entdecken',
      subtitle: 'Dein Begleiter für die Erkundung.',
      onBackDeck: widget.onBackDeck,
      children: [
        AtlasCard(
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: state.chapters.isEmpty ? null : () => _chooseChapter(context, state),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  const Icon(Icons.shield_outlined, color: AtlasColors.accent, size: 36),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('STORY-SHIELD · AKTIVES KAPITEL', style: TextStyle(color: AtlasColors.muted, fontSize: 11, letterSpacing: 1)),
                    const SizedBox(height: 4),
                    Text(
                      'Kap. $chapter · ${chapter > 0 && chapter <= state.chapters.length ? state.chapters[chapter - 1].title : 'Kapitel $chapter'}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ])),
                  const Icon(Icons.chevron_right, color: AtlasColors.accent),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        AtlasCard(child: Row(children: [
          SizedBox(width: 64, height: 64, child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: progress.fraction.clamp(0.0, 1.0).toDouble(), color: AtlasColors.accent, backgroundColor: AtlasColors.surfaceRaised, strokeWidth: 6)),
            Text('${(progress.fraction * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.bold)),
          ])),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('DEIN FORTSCHRITT', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text('${progress.completedCount} / ${progress.totalCount} erledigt', style: const TextStyle(color: AtlasColors.accent)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(
                'Explorer-Rang ${state.explorerProgress.level} · ${state.explorerProgress.rank}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              )),
              Text('${state.explorerProgress.xp} XP', style: const TextStyle(color: AtlasColors.accent, fontSize: 12)),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: state.explorerProgress.rankFraction,
                minHeight: 5,
                backgroundColor: AtlasColors.surfaceRaised,
                color: AtlasColors.accent,
              ),
            ),
          ])),
        ])),
        const SizedBox(height: 12),
        AtlasCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.near_me_outlined, color: AtlasColors.accent),
            title: Text(target == null ? 'Kein offenes Ziel' : 'Nächstes Ziel · ${target.title}'),
            subtitle: Text(target != null
                ? '${target.district} · Auf der Karte öffnen'
                : state.isLoading
                    ? 'Daten werden geladen.'
                    : state.error != null
                        ? 'Orte sind nicht verfügbar.'
                        : 'Alle verfügbaren Orte sind erledigt.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: target == null ? null : () => _openPin(state, target),
          ),
        ),
        const SizedBox(height: 24),
        Text('LIVE-ÜBERSICHT', style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.4)),
        const SizedBox(height: 4),
        const Text('Lokal berechnet · keine Datenübertragung', style: TextStyle(color: AtlasColors.muted, fontSize: 11)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _Metric(label: 'ORTE', value: '${progress.completedPins} / ${progress.totalPins}')),
          const SizedBox(width: 10),
          Expanded(child: _Metric(label: 'AUFTRÄGE', value: '${progress.completedContracts} / ${progress.totalContracts}')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _Metric(label: 'ROUTENZIELE', value: '${state.routePinIds.length} / 5')),
          const SizedBox(width: 10),
          Expanded(child: _Metric(label: 'KAPITEL', value: '$chapter / ${state.chapters.length}')),
        ]),
        const SizedBox(height: 24),
        TextField(
          controller: _search,
          onChanged: (value) => setState(() {
            _showAllRecommendations = false;
            state.setQuery(value);
          }),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Orte, Codes, Fahrzeuge suchen…',
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (final category in ['Alle', 'Orte', 'Codes', 'Fahrzeuge', 'Ausrüstung'])
              ChoiceChip(
                label: Text(category),
                selected: _selectedCategory == category,
                onSelected: (_) => setState(() {
                  _selectedCategory = category;
                  _showAllRecommendations = false;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '$unlockedCatalog von $catalogTotal freigeschaltet',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AtlasColors.muted),
        ),
        if (state.query.trim().isEmpty && hiddenByStoryShieldCount > 0) ...[
          const SizedBox(height: 4),
          Text(
            'Story-Shield: $hiddenByStoryShieldCount passende Einträge warten in späteren Kapiteln.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AtlasColors.accent),
          ),
        ],
        const SizedBox(height: 16),
        if (state.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (state.error != null)
          AtlasCard(child: Column(children: [const Text('Die Daten konnten nicht geladen werden.'), TextButton(onPressed: state.load, child: const Text('Erneut versuchen'))]))
        else if (isCuratedHome && recommendations.isEmpty)
          const AtlasEmptyState(icon: Icons.explore_off, title: 'Noch keine Empfehlungen', message: 'Für dieses Kapitel sind noch keine Einträge verfügbar.')
        else if (isCuratedHome)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('TOP-4 EMPFEHLUNGEN', style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.2)),
              const SizedBox(height: 10),
              for (final entry in recommendations.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AtlasCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      key: ValueKey('atlas-recommendation-${entry.kind}-${entry.id}'),
                      leading: Icon(_resultIcon(entry.kind), color: AtlasColors.accent),
                      title: Text(entry.title),
                      subtitle: Text(_resultLabel(entry.kind)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openResult(state, entry),
                    ),
                  ),
                ),
              if (results.length > 4)
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _showAllRecommendations = true),
                    child: Text('Alle anzeigen (${results.length})'),
                  ),
                ),
            ],
          )
        else ...[
          if (state.query.trim().isNotEmpty &&
              hiddenByStoryShieldCount > 0) ...[
            const SizedBox(height: 8),
            _StoryShieldSearchCard(
              hiddenCount: hiddenByStoryShieldCount,
              onUnlock: () {
                unawaited(HapticFeedback.selectionClick());
                state.setActiveChapter(5);
              },
            ),
            const SizedBox(height: 12),
          ],
          if (visibleResults.isEmpty && hiddenByStoryShieldCount == 0)
            const AtlasEmptyState(icon: Icons.search_off, title: 'Keine Orte gefunden', message: 'Versuche einen anderen Suchbegriff oder ändere das Kapitel.')
          else
            ...visibleResults.map((entry) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AtlasCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  key: ValueKey('atlas-search-result-${entry.kind}-${entry.id}'),
                  leading: Icon(_resultIcon(entry.kind), color: AtlasColors.accent),
                  title: Text(entry.title),
                  subtitle: Text(entry.item is AtlasPin
                      ? '${(entry.item as AtlasPin).district} · ${(entry.item as AtlasPin).categoryLabel}'
                      : _resultLabel(entry.kind)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openResult(state, entry),
                ),
              ),
            )),
        ],
        const SizedBox(height: 20),
        Center(child: TextButton.icon(onPressed: () => _showLegal(context), icon: const Icon(Icons.info_outline), label: const Text('Rechtliches & Impressum'))),
      ],
    );
  }

  bool _matchesCategory(AtlasSearchEntry entry, String category) =>
      switch (category) {
        'Orte' => entry.kind == 'pin',
        'Codes' => entry.kind == 'code',
        'Fahrzeuge' => entry.kind == 'vehicle',
        'Ausrüstung' => entry.kind == 'gear',
        _ => true,
      };

  void _openResult(AtlasState state, AtlasSearchEntry entry) {
    switch (entry.kind) {
      case 'chapter':
        state.setActiveChapter(entry.chapterMin);
        break;
      case 'pin':
        _openPin(state, entry.item as AtlasPin);
        break;
      case 'contract':
        widget.onNavigate(2);
        break;
      case 'vehicle':
        widget.onNavigate(3, arsenalSection: 2, targetId: entry.id);
        break;
      case 'gear':
        widget.onNavigate(3, arsenalSection: 3, targetId: entry.id);
        break;
      case 'code':
        widget.onNavigate(3, arsenalSection: 8, targetId: entry.id);
        break;
      case 'safehouse':
        widget.onNavigate(3, arsenalSection: 6, targetId: entry.id);
        break;
      case 'character':
        widget.onNavigate(3, arsenalSection: 0, targetId: entry.id);
        break;
      case 'faction':
        widget.onNavigate(3, arsenalSection: 4, targetId: entry.id);
        break;
      case 'business':
        widget.onNavigate(3, arsenalSection: 5, targetId: entry.id);
        break;
      case 'property':
        widget.onNavigate(3, arsenalSection: 6, targetId: entry.id);
        break;
      case 'radio':
        widget.onNavigate(3, arsenalSection: 7, targetId: entry.id);
        break;
      case 'secret':
      case 'district_guide':
      case 'story_ending':
        widget.onNavigate(7);
        break;
      case 'trophy':
      case 'collectible':
      case 'wildlife':
        widget.onNavigate(2);
        break;
    }

  }

  void _openPin(AtlasState state, AtlasPin pin) {
    state.setQuery('');
    state.setCategoryFilter(null);
    state.setDistrictFilter(null);
    state.selectPin(pin);
    widget.onNavigate(1);
  }
}

class _StoryShieldSearchCard extends StatelessWidget {
  const _StoryShieldSearchCard({
    required this.hiddenCount,
    required this.onUnlock,
  });

  final int hiddenCount;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) => AtlasCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.shield_outlined, color: AtlasColors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$hiddenCount ${hiddenCount == 1 ? 'passender Eintrag ist' : 'passende Einträge sind'} in späteren Kapiteln verborgen.',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Mit dem Anzeigen wechselst du direkt zu Kap. 5.',
                        style: TextStyle(color: AtlasColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onUnlock,
                icon: const Icon(Icons.lock_open_outlined),
                label: const Text('In Kap. 5 anzeigen'),
              ),
            ),
          ],
        ),
      );
}

List<AtlasSearchEntry> _curateRecommendations(
  List<AtlasSearchEntry> entries,
) {
  final remaining = entries.toList();
  final curated = <AtlasSearchEntry>[];
  for (final kind in ['pin', 'contract', 'vehicle', 'code', 'gear', 'safehouse']) {
    final index = remaining.indexWhere((entry) => entry.kind == kind);
    if (index >= 0) curated.add(remaining.removeAt(index));
    if (curated.length == 4) break;
  }
  curated.addAll(remaining.take(4 - curated.length));
  return List.unmodifiable(curated);
}

int _searchRank(AtlasSearchEntry entry, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return 0;
  final title = entry.title.toLowerCase();
  if (title == normalized) return 0;
  if (title.startsWith(normalized)) return 1;
  if (title.contains(normalized)) return 2;
  if (entry.searchableText.toLowerCase().contains(normalized)) return 3;
  return 4;
}

void _chooseChapter(BuildContext context, AtlasState state) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Story-Shield'),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < state.chapters.length; index++)
            ListTile(
              title: Text(state.chapters[index].title),
              subtitle: Text('Kap. ${index + 1}'),
              trailing: index + 1 == state.activeChapter ? const Icon(Icons.check, color: AtlasColors.accent) : null,
              onTap: () {
                state.setActiveChapter(index + 1);
                Navigator.pop(context);
              },
            ),
        ],
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen'))],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => AtlasCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: AtlasColors.muted, fontSize: 11)),
      const SizedBox(height: 6),
      Text(value, style: const TextStyle(color: AtlasColors.accent, fontSize: 18, fontWeight: FontWeight.bold)),
    ]),
  );
}

String _resultLabel(String kind) => switch (kind) {
  'chapter' => 'Kapitel',
  'pin' => 'Ort · Karte',
  'contract' => 'Auftrag · Fortschritt',
  'vehicle' => 'Fahrzeug · Arsenal',
  'gear' => 'Ausrüstung · Arsenal',
  'code' => 'Code · Arsenal',
  'safehouse' => 'Unterschlupf · Arsenal',
  _ => 'Eintrag',
};

IconData _resultIcon(String kind) => switch (kind) {
  'chapter' => Icons.shield_outlined,
  'pin' => Icons.place_outlined,
  'contract' => Icons.assignment_outlined,
  'vehicle' => Icons.directions_car_outlined,
  'gear' => Icons.inventory_2_outlined,
  'code' => Icons.key_outlined,
  'safehouse' => Icons.home_outlined,
  _ => Icons.search,
};

void _showLegal(BuildContext context) {
  showDialog<void>(context: context, builder: (context) => AlertDialog(
    title: const Text('Rechtliches & Impressum'),
    content: SingleChildScrollView(child: Text(
      'ATLAS 030 ist ein unabhängiges Begleitprojekt. Alle genannten Marken und Namen gehören ihren jeweiligen Rechteinhabern. Es besteht keine Verbindung zu oder Unterstützung durch deren Rechteinhaber.\n\n'
      'Die App funktioniert offline. Fortschritt und Einstellungen werden lokal auf diesem Gerät gespeichert. Es werden keine Telemetrie- oder Analysedaten übertragen.\n\n'
      '${_legalContactLines(context)}\n'
      'Datenschutz: ${AppConfig.legalPrivacyPolicy}',
    )),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen'))],
  ));
}

/// Personal contact fields stay hidden while the Streamer-Clean-HUD is on.
String _legalContactLines(BuildContext context) =>
    StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false
        ? 'Kontakt, E-Mail & Impressum: ${StreamerModeProvider.hiddenNoticeDe}'
        : 'Kontakt: ${AppConfig.legalContactName}\n'
            'E-Mail: ${AppConfig.legalContactEmail}\n'
            'Impressum: ${AppConfig.legalImprint}';
