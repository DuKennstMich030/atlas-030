import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/vehicle_silhouette_painter.dart';
import 'atlas_widgets.dart';

class ArsenalScreen extends StatelessWidget {
  const ArsenalScreen({super.key, required this.section, required this.onSectionChanged, this.targetId, this.onBackDeck});

  final int section;
  final ValueChanged<int> onSectionChanged;
  final String? targetId;
  final VoidCallback? onBackDeck;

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
            subtitle: locked
                ? vehicle.category
                : '${vehicle.category} · ${formatAtlasStat(vehicle.topSpeedKmh)} km/h',
            details: '',
            stats: [
              ('Tempo', vehicle.speed),
              ('Beschleunigung', vehicle.acceleration),
              ('Handling', vehicle.handling),
            ],
            isVehicle: true,
            silhouetteKind: _vehicleSilhouetteKind(vehicle.category),
            lockedChapter: locked ? vehicle.chapterMin : null,
            action: locked ? null : TextButton(onPressed: () => state.setActiveVehicle(vehicle.id), child: Text(state.activeVehicle?.id == vehicle.id ? 'Aktiv' : 'Auswählen')),
          ));
        }
        break;
      case 1:
        for (final item in _prioritize(state.gear, targetId, (item) => item.id)) {
          final locked = item.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.inventory_2_outlined, title: item.name, subtitle: item.category,
            details: item.note,
            stats: [
              ('Kraft', item.power),
              ('Kontrolle', item.control),
              ('Mobilität', item.mobility),
            ],
            isGear: true,
            lockedChapter: locked ? item.chapterMin : null));
        }
        break;
      case 2:
        for (final code in _prioritize(state.codes, targetId, (item) => item.id)) {
          final locked = code.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.key_outlined, title: code.title, subtitle: code.district,
            details: locked ? '' : code.hint,
            vaultCode: locked ? null : code.code,
            lockedChapter: locked ? code.chapterMin : null,
            action: locked ? null : TextButton.icon(
              onPressed: () => _copyCode(context, code.code),
              icon: const Icon(Icons.copy),
              label: const Text('Code kopieren'),
            )));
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
      title: section == 2 ? 'Tresor-Codes' : 'Codex',
      subtitle: 'Fahrzeuge, Ausrüstung und weitere Hilfsmittel.',
      onBackDeck: onBackDeck,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (index, label) in [
              'Fahrzeuge',
              'Ausrüstung',
              'Codes',
              'Unterschlüpfe',
            ].indexed)
              ChoiceChip(
                label: Text(label),
                selected: section == index,
                onSelected: (_) => onSectionChanged(index),
              ),
          ],
        ),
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

  Future<void> _copyCode(BuildContext context, String code) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
      await HapticFeedback.lightImpact();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Code kopiert.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Code konnte nicht kopiert werden.')),
        );
      }
    }
  }
}

List<T> _prioritize<T>(List<T> source, String? targetId, String Function(T) id) {
  final items = source.toList();
  final index = items.indexWhere((item) => id(item) == targetId);
  if (index > 0) items.insert(0, items.removeAt(index));
  return items;
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.details,
    this.lockedChapter,
    this.action,
    this.stats = const [],
    this.vaultCode,
    this.isVehicle = false,
    this.isGear = false,
    this.silhouetteKind,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String details;
  final int? lockedChapter;
  final Widget? action;
  final List<(String, double)> stats;
  final String? vaultCode;
  final bool isVehicle;
  final bool isGear;
  final String? silhouetteKind;

  @override
  Widget build(BuildContext context) {
    final locked = lockedChapter != null;
    return AtlasCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!locked && (isVehicle || isGear))
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 12),
          child: _ItemSilhouette(
            kind: silhouetteKind ?? 'tactical_gear',
          ),
        )
      else
        Icon(locked ? Icons.lock_outline : icon, color: locked ? AtlasColors.muted : AtlasColors.accent),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: AtlasColors.accent, fontSize: 12)),
        const SizedBox(height: 6),
        if (locked)
          Text('Verfügbar ab Kapitel $lockedChapter', style: Theme.of(context).textTheme.bodyMedium)
        else ...[
          if (vaultCode != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AtlasColors.surfaceRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AtlasColors.border),
              ),
              child: SelectableText(
                vaultCode!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 17,
                  letterSpacing: 1.4,
                  color: AtlasColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (details.isNotEmpty)
            Text(details, style: Theme.of(context).textTheme.bodyMedium),
          for (final stat in stats)
            _StatBar(label: stat.$1, value: stat.$2),
        ],
        if (action != null) Align(alignment: Alignment.centerLeft, child: action!),
      ])),
    ]));
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label ${formatAtlasStat(value)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                height: 5,
                color: AtlasColors.surfaceRaised,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (value / 100).clamp(0.0, 1.0).toDouble(),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFB8F2FF),
                            AtlasColors.accent,
                            Color(0xFF147FC1),
                          ],
                        ),
                      ),
                    ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _ItemSilhouette extends StatelessWidget {
  const _ItemSilhouette({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: const Size(52, 42),
          painter: VehicleSilhouettePainter(
            kind: kind,
            color: AtlasColors.accent,
          ),
        ),
      );
}

String _vehicleSilhouetteKind(String category) => switch (category) {
      'Motorrad' => 'motorcycle',
      'Gelände' => 'offroader',
      'Boot' => 'boat',
      _ => 'sports_car',
    };
