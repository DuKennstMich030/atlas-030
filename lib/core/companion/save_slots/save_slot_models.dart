import 'dart:convert';

import '../companion_data.dart';

/// Purpose of one of the 15 structured save slots.
enum AtlasSaveSlotRole {
  chapterAnchor('Kapitel-Anker', 'Nur lesen – nie überschreiben'),
  storyChoice('Story-Entscheidung', 'Vor großen Entscheidungen'),
  freeRoam('Freies Spiel', 'Rotiert automatisch'),
  reserve('Reserve', 'Manuelle Sicherung'),
  preCheat('Vor Cheats', 'Sauberer Stand ohne Cheats');

  const AtlasSaveSlotRole(this.labelDe, this.descriptionDe);

  final String labelDe;
  final String descriptionDe;

  static AtlasSaveSlotRole forSlot(int number) => switch (number) {
        <= 6 => chapterAnchor,
        <= 9 => storyChoice,
        <= 12 => freeRoam,
        <= 14 => reserve,
        _ => preCheat,
      };
}

class AtlasSaveSlot {
  const AtlasSaveSlot({
    required this.number,
    this.locked = false,
    this.note = '',
    this.savedAtMs,
  });

  final int number;
  final bool locked;
  final String note;
  final int? savedAtMs;

  AtlasSaveSlotRole get role => AtlasSaveSlotRole.forSlot(number);

  /// Chapter anchors are read-only once created and can never be unlocked.
  bool get readOnly => role == AtlasSaveSlotRole.chapterAnchor;

  bool get isLocked => readOnly || locked;

  /// A slot accepts a new save unless it is locked or an existing anchor.
  bool get canSave => readOnly ? savedAtMs == null : !locked;

  String get titleDe => switch (role) {
        AtlasSaveSlotRole.chapterAnchor => 'Slot $number · Kapitel-Anker $number',
        _ => 'Slot $number · ${role.labelDe}',
      };

  AtlasSaveSlot copyWith({bool? locked, String? note, int? savedAtMs}) =>
      AtlasSaveSlot(
        number: number,
        locked: locked ?? this.locked,
        note: note ?? this.note,
        savedAtMs: savedAtMs ?? this.savedAtMs,
      );

  Map<String, Object> toJson() => {
        'slot': number,
        if (locked) 'locked': true,
        if (note.isNotEmpty) 'note': note,
        if (savedAtMs case final saved?) 'savedAtMs': saved,
      };
}

/// The 15-slot plan plus the 18 trading card sets of one world pack.
class AtlasSavePlan {
  AtlasSavePlan._(List<AtlasSaveSlot> slots, Set<int> cardSets)
      : slots = List.unmodifiable(slots),
        completedCardSets = Set.unmodifiable(cardSets);

  factory AtlasSavePlan.empty() => AtlasSavePlan._(
        [for (var i = 1; i <= slotCount; i++) AtlasSaveSlot(number: i)],
        const {},
      );

  static const slotCount = 15;
  static const cardSetCount = 18;
  static const maxNoteLength = 80;
  static const freeRoamSlots = [10, 11, 12];

  final List<AtlasSaveSlot> slots;
  final Set<int> completedCardSets;

  AtlasSaveSlot slot(int number) => slots[number - 1];

  /// The free-roam slot that receives the next rotating save: the first
  /// empty one, otherwise the oldest unlocked one.
  int? get nextRotationSlot {
    AtlasSaveSlot? best;
    for (final number in freeRoamSlots) {
      final candidate = slot(number);
      if (!candidate.canSave) continue;
      final saved = candidate.savedAtMs;
      if (saved == null) return number;
      if (best == null || saved < best.savedAtMs!) best = candidate;
    }
    return best?.number;
  }

  AtlasSavePlan _replace(AtlasSaveSlot next) => AtlasSavePlan._(
        [for (final slot in slots) slot.number == next.number ? next : slot],
        completedCardSets,
      );

  /// Records a save; returns `null` when the slot does not accept one.
  AtlasSavePlan? record(int number, int nowMs) {
    if (!_valid(number)) return null;
    final current = slot(number);
    if (!current.canSave) return null;
    return _replace(current.copyWith(
      savedAtMs: nowMs,
      // The clean pre-cheat anchor protects itself after saving.
      locked: current.role == AtlasSaveSlotRole.preCheat ? true : null,
    ));
  }

  AtlasSavePlan? toggleLock(int number) {
    if (!_valid(number) || slot(number).readOnly) return null;
    final current = slot(number);
    return _replace(current.copyWith(locked: !current.locked));
  }

  AtlasSavePlan? setNote(int number, String note) {
    if (!_valid(number)) return null;
    final clean = note.trim();
    if (clean.length > maxNoteLength) return null;
    return _replace(slot(number).copyWith(note: clean));
  }

  AtlasSavePlan? toggleCardSet(int set) {
    if (set < 1 || set > cardSetCount) return null;
    final next = {...completedCardSets};
    if (!next.remove(set)) next.add(set);
    return AtlasSavePlan._(slots, next);
  }

  static bool _valid(int number) => number >= 1 && number <= slotCount;

  String encode() => jsonEncode({
        'v': 1,
        'slots': [
          for (final slot in slots)
            if (slot.toJson().length > 1) slot.toJson(),
        ],
        'cardSets': completedCardSets.toList()..sort(),
      });

  /// Tolerant decoder: invalid entries fall back to empty slots.
  static AtlasSavePlan decode(String? source) {
    if (source == null) return AtlasSavePlan.empty();
    Object? data;
    try {
      data = jsonDecode(source);
    } on FormatException {
      return AtlasSavePlan.empty();
    }
    if (data is! Map<String, Object?>) return AtlasSavePlan.empty();
    final slots = {
      for (var i = 1; i <= slotCount; i++) i: AtlasSaveSlot(number: i),
    };
    final rawSlots = data['slots'];
    if (rawSlots is List) {
      for (final raw in rawSlots) {
        if (raw is! Map<String, Object?>) continue;
        final number = raw['slot'];
        if (number is! int || !_valid(number)) continue;
        final note = raw['note'];
        slots[number] = AtlasSaveSlot(
          number: number,
          locked: raw['locked'] == true,
          note: note is String && note.length <= maxNoteLength ? note : '',
          savedAtMs: validEpochMs(raw['savedAtMs']),
        );
      }
    }
    final rawSets = data['cardSets'];
    return AtlasSavePlan._(
      [for (var i = 1; i <= slotCount; i++) slots[i]!],
      {
        if (rawSets is List)
          for (final set in rawSets)
            if (set is int && set >= 1 && set <= cardSetCount) set,
      },
    );
  }
}
