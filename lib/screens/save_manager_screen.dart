import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/companion/companion_widgets.dart';

/// Structured 15-slot save plan: chapter anchors, story choices, rotating
/// free-roam saves, reserves and a clean pre-cheat anchor.
class SaveManagerScreen extends StatelessWidget {
  const SaveManagerScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const SaveManagerScreen()),
      );

  static const _groups = [
    (AtlasSaveSlotRole.chapterAnchor, 'Slots 1–6'),
    (AtlasSaveSlotRole.storyChoice, 'Slots 7–9'),
    (AtlasSaveSlotRole.freeRoam, 'Slots 10–12'),
    (AtlasSaveSlotRole.reserve, 'Slots 13–14'),
    (AtlasSaveSlotRole.preCheat, 'Slot 15'),
  ];

  @override
  Widget build(BuildContext context) {
    final plan = context.select<AtlasState, AtlasSavePlan>((s) => s.savePlan);
    final next = plan.nextRotationSlot;
    return Scaffold(
      appBar: AppBar(title: const Text('Speicherstand-Planer')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          const Text(
            'Lege deine Spielstände nach diesem Plan an. So bleibt vor jeder '
            'Kapitel-Sperre und jeder großen Entscheidung ein sicherer Stand übrig.',
            style: TextStyle(color: AtlasColors.muted),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('save-rotation'),
            onPressed: next == null
                ? null
                : () {
                    atlasSelectionHaptic();
                    context.read<AtlasState>().recordSaveSlot(next);
                  },
            icon: const Icon(Icons.save_outlined),
            label: Text(next == null
                ? 'Alle Rotations-Slots gesperrt'
                : 'Speicherstand anlegen · Slot $next'),
          ),
          for (final (role, range) in _groups) ...[
            const SizedBox(height: 18),
            Text('${role.labelDe.toUpperCase()} · $range',
                style: const TextStyle(
                  color: AtlasColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                )),
            Text(role.descriptionDe, style: const TextStyle(color: AtlasColors.muted, fontSize: 12)),
            const SizedBox(height: 6),
            for (final slot in plan.slots)
              if (slot.role == role) _SaveSlotTile(slot: slot, isNextRotation: slot.number == next),
          ],
        ],
      ),
    );
  }
}

class _SaveSlotTile extends StatelessWidget {
  const _SaveSlotTile({required this.slot, required this.isNextRotation});

  final AtlasSaveSlot slot;
  final bool isNextRotation;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AtlasState>();
    final saved = slot.savedAtMs;
    final status = [
      if (saved == null) 'Noch leer' else 'Angelegt am ${_formatDate(saved)}',
      if (slot.readOnly && saved != null) 'Nur lesen',
      if (isNextRotation) 'Als Nächstes dran',
    ].join(' · ');
    return Card(
      key: ValueKey('save-slot-${slot.number}'),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: AtlasObsidian.obsidianRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isNextRotation ? AtlasObsidian.gold : AtlasColors.border,
        ),
      ),
      child: ListTile(
        title: Text(slot.titleDe),
        subtitle: Text(slot.note.isEmpty ? status : '$status\n${slot.note}'),
        isThreeLine: slot.note.isNotEmpty,
        onLongPress: () => _editNote(context, state),
        leading: IconButton(
          key: ValueKey('save-slot-lock-${slot.number}'),
          tooltip: slot.readOnly
              ? 'Kapitel-Anker sind schreibgeschützt'
              : slot.locked
                  ? 'Slot entsperren'
                  : 'Slot sperren',
          onPressed: slot.readOnly
              ? null
              : () {
                  atlasSelectionHaptic();
                  state.toggleSaveSlotLock(slot.number);
                },
          icon: Icon(
            slot.isLocked ? Icons.lock : Icons.lock_open,
            color: slot.isLocked ? AtlasObsidian.gold : AtlasColors.muted,
          ),
        ),
        trailing: IconButton(
          key: ValueKey('save-slot-record-${slot.number}'),
          tooltip: 'Speicherstand anlegen',
          onPressed: slot.canSave
              ? () {
                  atlasSelectionHaptic();
                  state.recordSaveSlot(slot.number);
                }
              : null,
          icon: const Icon(Icons.save_alt),
        ),
      ),
    );
  }

  Future<void> _editNote(BuildContext context, AtlasState state) async {
    final controller = TextEditingController(text: slot.note);
    try {
      final note = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Notiz · Slot ${slot.number}'),
          content: TextField(
            controller: controller,
            maxLength: AtlasSavePlan.maxNoteLength,
            decoration: const InputDecoration(hintText: 'z. B. vor der Entscheidung'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Speichern'),
            ),
          ],
        ),
      );
      if (note != null) await state.setSaveSlotNote(slot.number, note);
    } finally {
      controller.dispose();
    }
  }

  static String _formatDate(int epochMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} · '
        '${two(date.hour)}:${two(date.minute)}';
  }
}
