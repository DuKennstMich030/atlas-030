import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import 'atlas_widgets.dart';

class ArsenalScreen extends StatelessWidget {
  const ArsenalScreen({super.key, required this.section, required this.onSectionChanged, this.targetId});

  final int section;
  final ValueChanged<int> onSectionChanged;
  final String? targetId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final cards = <Widget>[];
    switch (section) {
      case 0:
        for (final vehicle in _prioritize(state.vehicles, targetId, (item) => item.id)) {
          final locked = vehicle.chapterMin > state.activeChapter;
          cards.add(_Entry(
            icon: Icons.directions_car_outlined,
            title: vehicle.name,
            subtitle: vehicle.category,
            details: 'Tempo ${vehicle.speed} · Beschleunigung ${vehicle.acceleration}\nHandling ${vehicle.handling} · ${vehicle.topSpeedKmh} km/h',
            lockedChapter: locked ? vehicle.chapterMin : null,
            action: locked ? null : TextButton(onPressed: () => state.setActiveVehicle(vehicle.id), child: Text(state.activeVehicle?.id == vehicle.id ? 'Aktiv' : 'Auswählen')),
          ));
        }
        break;
      case 1:
        for (final item in _prioritize(state.gear, targetId, (item) => item.id)) {
          final locked = item.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.inventory_2_outlined, title: item.name, subtitle: item.category,
            details: '${item.note}\nKraft ${item.power} · Kontrolle ${item.control} · Mobilität ${item.mobility}', lockedChapter: locked ? item.chapterMin : null));
        }
        break;
      case 2:
        for (final code in _prioritize(state.codes, targetId, (item) => item.id)) {
          final locked = code.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.key_outlined, title: code.title, subtitle: code.district,
            details: locked ? '' : '${code.code}\n${code.hint}', lockedChapter: locked ? code.chapterMin : null,
            action: locked ? null : IconButton(tooltip: 'Code kopieren', icon: const Icon(Icons.copy), onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code.code));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code kopiert.')));
            })));
        }
        break;
      case 3:
        for (final house in _prioritize(state.safehouses, targetId, (item) => item.id)) {
          final locked = house.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.home_outlined, title: house.name, subtitle: house.district, details: house.perk,
            lockedChapter: locked ? house.chapterMin : null,
            action: locked ? null : TextButton(onPressed: () => state.setActiveSafehouse(house.id), child: Text(state.activeSafehouse?.id == house.id ? 'Aktiv' : 'Auswählen'))));
        }
        break;
    }
    return AtlasPage(
      key: ValueKey('arsenal-$section-${targetId ?? ''}'),
      eyebrow: 'ATLAS 030 / AUSRÜSTUNG',
      title: 'Arsenal',
      subtitle: 'Fahrzeuge, Ausrüstung und weitere Hilfsmittel.',
      children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final (index, label) in ['Fahrzeuge', 'Ausrüstung', 'Codes', 'Unterschlüpfe'].indexed)
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(label), selected: section == index, onSelected: (_) => onSectionChanged(index))),
        ])),
        const SizedBox(height: 20),
        if (state.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (state.error != null)
          AtlasCard(child: Column(children: [const Text('Die Daten konnten nicht geladen werden.'), TextButton(onPressed: state.load, child: const Text('Erneut versuchen'))]))
        else if (cards.isEmpty)
          const AtlasEmptyState(icon: Icons.inventory_2_outlined, title: 'Noch keine Einträge', message: 'In diesem Bereich sind aktuell keine Einträge verfügbar.')
        else
          ...cards.map((card) => Padding(padding: const EdgeInsets.only(bottom: 10), child: card)),
      ],
    );
  }
}

List<T> _prioritize<T>(List<T> source, String? targetId, String Function(T) id) {
  final items = source.toList();
  final index = items.indexWhere((item) => id(item) == targetId);
  if (index > 0) items.insert(0, items.removeAt(index));
  return items;
}

class _Entry extends StatelessWidget {
  const _Entry({required this.icon, required this.title, required this.subtitle, required this.details, this.lockedChapter, this.action});
  final IconData icon;
  final String title;
  final String subtitle;
  final String details;
  final int? lockedChapter;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final locked = lockedChapter != null;
    return AtlasCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(locked ? Icons.lock_outline : icon, color: locked ? AtlasColors.muted : AtlasColors.accent),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: AtlasColors.accent, fontSize: 12)),
        const SizedBox(height: 6),
        Text(locked ? 'Verfügbar ab Kapitel $lockedChapter' : details, style: Theme.of(context).textTheme.bodyMedium),
        if (action != null) Align(alignment: Alignment.centerLeft, child: action!),
      ])),
    ]));
  }
}
