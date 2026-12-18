import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/atlas_pin.dart';
import '../../models/atlas_schema.dart';
import '../../models/atlas_spoiler.dart';
import '../../theme/atlas_theme.dart';

/// Obsidian-gold palette of the interior protection UI.
abstract final class AtlasObsidian {
  static const obsidian = Color(0xFF0B0A0D);
  static const obsidianRaised = Color(0xFF16131A);
  static const gold = AtlasColors.accent;
  static const goldSoft = Color(0x33E8C15E);
  static const warning = Color(0xFFFF5A4E);
}

/// Light tactile tick for toggles, locks and filter chips.
void atlasSelectionHaptic() {
  if (!kIsWeb) unawaited(HapticFeedback.selectionClick());
}

/// „Vor Verlassen mitnehmen“: every item of the same interior with live
/// progress, so nothing stays behind once the door locks.
class InteriorChecklistCard extends StatelessWidget {
  const InteriorChecklistCard({
    super.key,
    required this.siblings,
    required this.completedPinIds,
    required this.currentPinId,
    required this.onToggle,
    this.onOpen,
  });

  final List<AtlasPin> siblings;
  final Set<String> completedPinIds;
  final String currentPinId;
  final ValueChanged<String> onToggle;
  final ValueChanged<AtlasPin>? onOpen;

  @override
  Widget build(BuildContext context) {
    final secured = siblings.where((pin) => completedPinIds.contains(pin.id)).length;
    final oneWay = siblings.any((pin) =>
        pin.availabilityType == AtlasAvailabilityType.oneTimeInterior ||
        pin.lockTrigger == AtlasLockTrigger.onExit);
    return DecoratedBox(
      key: const ValueKey('interior-checklist-card'),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AtlasObsidian.obsidianRaised, AtlasObsidian.obsidian],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AtlasObsidian.gold.withValues(alpha: .55)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.door_back_door_outlined, color: AtlasObsidian.gold, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Vor Verlassen mitnehmen',
                    style: TextStyle(
                      color: AtlasObsidian.gold,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .4,
                    ),
                  ),
                ),
                Text(
                  '$secured / ${siblings.length} gesichert',
                  key: const ValueKey('interior-progress'),
                  style: const TextStyle(color: AtlasColors.text, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 6),
              ],
            ),
            if (oneWay)
              const Padding(
                padding: EdgeInsets.only(top: 4, right: 6),
                child: Text(
                  'Dieser Bereich schließt sich beim Verlassen. Alles hier jetzt einsammeln.',
                  style: TextStyle(color: AtlasColors.muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: siblings.isEmpty ? 0 : secured / siblings.length,
                minHeight: 4,
                color: AtlasObsidian.gold,
                backgroundColor: AtlasObsidian.goldSoft,
              ),
            ),
            for (final pin in siblings)
              _InteriorRow(
                pin: pin,
                secured: completedPinIds.contains(pin.id),
                isCurrent: pin.id == currentPinId,
                onToggle: () {
                  atlasSelectionHaptic();
                  onToggle(pin.id);
                },
                onOpen: onOpen == null || pin.id == currentPinId ? null : () => onOpen!(pin),
              ),
          ],
        ),
      ),
    );
  }
}

class _InteriorRow extends StatelessWidget {
  const _InteriorRow({
    required this.pin,
    required this.secured,
    required this.isCurrent,
    required this.onToggle,
    required this.onOpen,
  });

  final AtlasPin pin;
  final bool secured;
  final bool isCurrent;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
        key: ValueKey('interior-item-${pin.id}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: AtlasObsidian.gold,
        checkColor: AtlasObsidian.obsidian,
        value: secured,
        onChanged: (_) => onToggle(),
        title: Text(
          pin.publicTitle,
          style: TextStyle(
            color: AtlasColors.text,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        subtitle: Text(pin.categoryLabel, style: const TextStyle(color: AtlasColors.muted)),
        secondary: onOpen == null
            ? null
            : IconButton(
                tooltip: 'Eintrag öffnen',
                onPressed: onOpen,
                icon: const Icon(Icons.chevron_right, color: AtlasObsidian.gold),
              ),
      );
}

/// German availability details: type, lock trigger, Story-Shield-safe reopen
/// hint, code type and 100 % relevance. No raw schema keys reach the UI.
class AtlasAvailabilityPanel extends StatelessWidget {
  const AtlasAvailabilityPanel({
    super.key,
    required this.pin,
    required this.activeShieldChapter,
  });

  final AtlasPin pin;
  final int activeShieldChapter;

  @override
  Widget build(BuildContext context) {
    final type = pin.availabilityType;
    final lines = <(IconData, String)>[
      if (type != AtlasAvailabilityType.alwaysOpen)
        (Icons.hourglass_bottom, type.labelDe),
      if (pin.lockTrigger case final trigger?) (Icons.lock_clock_outlined, trigger.labelDe),
      if (atlasReopenLabel(pin.reopensInChapter, activeShieldChapter) case final reopen?)
        (Icons.lock_open_outlined, reopen),
      if (pin.codeType case final codeType?) (Icons.pin_outlined, codeType.labelDe),
      if (pin.trophyBlocker) (Icons.emoji_events_outlined, 'Wichtig für eine Trophäe'),
      if (!pin.countsTowardsCompletion)
        (Icons.donut_large_outlined, 'Zählt nicht für 100 %'),
      if (!pin.verified) (Icons.help_outline, 'Unbestätigter Community-Eintrag'),
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('pin-availability'),
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, text) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: AtlasObsidian.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(text, style: const TextStyle(color: AtlasColors.text, fontSize: 13)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Prominent „Jetzt noch holen“ quick filter pill.
class NowOrNeverPill extends StatelessWidget {
  const NowOrNeverPill({
    super.key,
    required this.selected,
    required this.count,
    required this.onChanged,
  });

  static const labelDe = 'Jetzt noch holen';

  final bool selected;
  final int count;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => FilterChip(
        key: const ValueKey('filter-now-or-never'),
        avatar: Icon(
          Icons.bolt,
          size: 18,
          color: selected ? AtlasObsidian.obsidian : AtlasObsidian.gold,
        ),
        label: Text('$labelDe · $count'),
        labelStyle: TextStyle(
          color: selected ? AtlasObsidian.obsidian : AtlasObsidian.gold,
          fontWeight: FontWeight.w800,
        ),
        showCheckmark: false,
        selected: selected,
        selectedColor: AtlasObsidian.gold,
        backgroundColor: AtlasObsidian.obsidianRaised,
        side: const BorderSide(color: AtlasObsidian.gold),
        onSelected: (value) {
          atlasSelectionHaptic();
          onChanged(value);
        },
      );
}
