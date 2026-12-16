import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import 'atlas_widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, this.onBackDeck});

  final VoidCallback? onBackDeck;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final completed = state.completedPinIds;
    final progress = state.progress;
    final categories = <String, List<String>>{};
    final districts = <String, List<String>>{};
    for (final pin in state.pins) {
      (categories[pin.category] ??= []).add(pin.id);
      (districts[pin.district] ??= []).add(pin.id);
    }
    return AtlasPage(
      eyebrow: 'ATLAS 030 / DEIN STATUS',
      title: 'Fortschritt',
      subtitle: 'Deine Erkundungen und Aufträge auf einen Blick.',
      onBackDeck: onBackDeck,
      children: [
        if (state.isLoading)
          const Padding(padding: EdgeInsets.only(bottom: 16), child: Center(child: CircularProgressIndicator()))
        else if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: AtlasCard(child: Column(children: [
              const Text('Die Daten konnten nicht geladen werden.'),
              TextButton(onPressed: state.load, child: const Text('Erneut versuchen')),
            ])),
          ),
        AtlasCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('GESAMTFORTSCHRITT', style: TextStyle(color: AtlasColors.muted, fontSize: 11, letterSpacing: 1.3)),
          const SizedBox(height: 12),
          Text('${(100 * progress.fraction).round()} %', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AtlasColors.accent)),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: progress.fraction.clamp(0.0, 1.0).toDouble(), color: AtlasColors.accent, backgroundColor: AtlasColors.surfaceRaised),
          const SizedBox(height: 12), Text('${progress.completedPins} von ${progress.totalPins} Orten · ${progress.completedContracts} von ${progress.totalContracts} Aufträgen erledigt'),
        ])),
        const SizedBox(height: 24),
        _Breakdown(title: 'NACH KATEGORIE', groups: categories, completed: completed, labelFor: atlasPinCategoryLabel),
        const SizedBox(height: 24),
        _Breakdown(title: 'NACH BEZIRK', groups: districts, completed: completed),
        const SizedBox(height: 24),
        Text('AUFTRÄGE', style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.4)),
        const SizedBox(height: 12),
        if (state.contracts.isEmpty)
          const AtlasEmptyState(icon: Icons.assignment_outlined, title: 'Keine Aufträge', message: 'Aktuell sind keine Aufträge verfügbar.')
        else
          ...state.contracts.map((contract) {
            final locked = contract.chapterMin > state.activeChapter;
            return Padding(padding: const EdgeInsets.only(bottom: 10), child: AtlasCard(padding: EdgeInsets.zero, child: CheckboxListTile(
              value: state.completedContractIds.contains(contract.id),
              onChanged: locked ? null : (_) => state.toggleContractCompleted(contract.id),
              title: Text(contract.title),
              subtitle: Text('${contract.district} · ${contract.xp} XP${locked ? ' · Ab Kapitel ${contract.chapterMin}' : ''}'),
              secondary: Icon(locked ? Icons.lock_outline : Icons.assignment_outlined, color: AtlasColors.accent),
              controlAffinity: ListTileControlAffinity.trailing,
            )));
          }),
        const SizedBox(height: 24),
        Text('DATENSICHERUNG', style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.4)),
        const SizedBox(height: 8),
        const Text('Fortschritt über die Zwischenablage sichern oder wiederherstellen.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: () async {
            try {
              final backup = await state.exportBackup();
              await Clipboard.setData(ClipboardData(text: backup));
              if (context.mounted) _message(context, 'Sicherung in die Zwischenablage kopiert.');
            } catch (_) {
              if (context.mounted) _message(context, 'Sicherung konnte nicht kopiert werden.');
            }
          }, icon: const Icon(Icons.copy), label: const Text('Exportieren')),
          OutlinedButton.icon(onPressed: () async {
            try {
              final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
              if (!context.mounted) return;
              final data = clipboard?.text;
              if (data == null || data.trim().isEmpty) {
                _message(context, 'Die Zwischenablage ist leer.');
                return;
              }
              final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
                title: const Text('Sicherung importieren?'),
                content: const Text('Der aktuelle Fortschritt wird durch die Sicherung aus der Zwischenablage ersetzt.'),
                actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Importieren'))],
              ));
              if (confirmed != true) return;
              await state.importBackup(data);
              if (context.mounted) _message(context, 'Sicherung wiederhergestellt.');
            } catch (_) {
              if (context.mounted) _message(context, 'Sicherung ungültig oder nicht verfügbar.');
            }
          }, icon: const Icon(Icons.paste), label: const Text('Importieren')),
        ]),
      ],
    );
  }
}

void _message(BuildContext context, String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.groups, required this.completed, this.labelFor});
  final String title;
  final Map<String, List<String>> groups;
  final Set<String> completed;
  final String Function(String)? labelFor;

  @override
  Widget build(BuildContext context) {
    final names = groups.keys.toList()..sort();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.4)),
      const SizedBox(height: 12),
      if (names.isEmpty) const Text('Noch keine Daten verfügbar.')
      else AtlasCard(child: Column(children: [for (final name in names) Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(labelFor?.call(name) ?? name)), Text('${groups[name]!.where(completed.contains).length} / ${groups[name]!.length}', style: const TextStyle(color: AtlasColors.accent))]),
      )])),
    ]);
  }
}
