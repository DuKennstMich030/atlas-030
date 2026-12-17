import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/character_portrait_painter.dart';
import '../widgets/common/atlas_artwork_view.dart';
import '../widgets/creator/share_card_sheet.dart';
import '../widgets/vehicle_silhouette_painter.dart';
import 'atlas_widgets.dart';

class ArsenalScreen extends StatelessWidget {
  const ArsenalScreen({
    super.key,
    required this.section,
    required this.onSectionChanged,
    this.targetId,
    this.onBackDeck,
    this.onMapJump,
  });

  final int section;
  final ValueChanged<int> onSectionChanged;
  final String? targetId;
  final VoidCallback? onBackDeck;
  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    const categories = [
      'Charaktere',
      'Orte',
      'Fahrzeuge',
      'Ausrüstung',
      'Fraktionen',
      'Geschäfte',
      'Immobilien',
      'Radio',
      'Tresor-Codes',
    ];
    final category = section >= 0 && section < categories.length
        ? categories[section]
        : categories.first;
    final cards = <Widget>[];
    Widget mapAction(String pinId, int chapterMin) =>
        chapterMin > state.activeChapter
            ? _LockedChapterBadge(chapter: chapterMin)
            : TextButton.icon(
                onPressed: () {
                  state.focusPin(pinId);
                  onMapJump?.call(pinId);
                },
                icon: const Icon(Icons.map_outlined),
                label: const Text('Auf der Karte zeigen'),
              );
    switch (section) {
      case 0:
        for (final character in _prioritize(
            state.characters, targetId, (item) => item.id)) {
          final locked = character.chapterMin > state.activeChapter;
          cards.add(RepaintBoundary(
            child: _CharacterCard(
              character: character,
              lockedChapter: locked ? character.chapterMin : null,
              isActive: state.activeCompanionId == character.id,
              onSelect: locked
                  ? null
                  : () {
                      state.setActiveCompanion(character.id);
                      HapticFeedback.selectionClick();
                    },
              mapAction: mapAction(character.linkedPinId, character.chapterMin),
            ),
          ));
        }
        break;
      case 1:
        for (final pin in _prioritize(state.pins, targetId, (item) => item.id)) {
          final locked = pin.chapterMin > state.activeChapter;
          cards.add(_Entry(
            icon: Icons.place_outlined,
            title: pin.title,
            subtitle: '${pin.district} · ${atlasPinCategoryLabel(pin.category)}',
            details: locked ? '' : pin.tip,
            lockedChapter: locked ? pin.chapterMin : null,
            action: mapAction(pin.id, pin.chapterMin),
          ));
        }
        break;
      case 2:
        for (final vehicle in _prioritize(
            state.vehicles, targetId, (item) => item.id)) {
          final locked = vehicle.chapterMin > state.activeChapter;
          cards.add(_Entry(
            icon: Icons.directions_car_outlined,
            title: vehicle.name,
            subtitle: locked
                ? vehicle.category
                : vehicle.topSpeedKmh > 0
                    ? '${vehicle.category} · ${formatAtlasStat(vehicle.topSpeedKmh)} km/h'
                    : '${vehicle.category} · Geschwindigkeit unbekannt',
            details: '',
            stats: vehicle.topSpeedKmh <= 0 ? const [] : [
              ('Tempo', vehicle.speed),
              ('Beschleunigung', vehicle.acceleration),
              ('Handling', vehicle.handling),
            ],
            isVehicle: true,
            artworkId: vehicle.id,
            silhouetteKind: _vehicleSilhouetteKind(vehicle.category),
            lockedChapter: locked ? vehicle.chapterMin : null,
            action: locked
                ? null
                : TextButton(
                    onPressed: () => state.setActiveVehicle(vehicle.id),
                    child: Text(state.activeVehicle?.id == vehicle.id
                        ? 'Aktiv'
                        : 'Auswählen'),
                  ),
          ));
        }
        break;
      case 3:
        for (final item in _prioritize(state.gear, targetId, (item) => item.id)) {
          final locked = item.chapterMin > state.activeChapter;
          cards.add(_Entry(
            icon: Icons.inventory_2_outlined,
            title: item.name,
            subtitle: item.category,
            details: item.note,
            stats: [
              ('Kraft', item.power),
              ('Kontrolle', item.control),
              ('Mobilität', item.mobility),
            ],
            isGear: true,
            artworkId: item.id,
            lockedChapter: locked ? item.chapterMin : null,
          ));
        }
        break;
      case 8:
        for (final code in _prioritize(state.codes, targetId, (item) => item.id)) {
          final locked = code.chapterMin > state.activeChapter;
          cards.add(_Entry(icon: Icons.key_outlined, title: code.title, subtitle: code.district,
            details: locked ? '' : code.hint,
            vaultCode: locked ? null : code.code,
            lockedChapter: locked ? code.chapterMin : null,
            action: locked ? null : Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _copyCode(context, code.code),
                  icon: const Icon(Icons.copy),
                  label: const Text('Code kopieren'),
                ),
                TextButton.icon(
                  key: ValueKey('vault-share-card-${code.id}'),
                  onPressed: () =>
                      ShareCardGeneratorSheet.show(context, code: code),
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: const Text(ShareCardGeneratorSheet.spotEntryLabelDe),
                ),
              ],
            )));
        }
        break;
      case 4:
      case 5:
      case 6:
      case 7:
        final domain = switch (section) {
          4 => 'faction',
          5 => 'business',
          6 => 'property',
          _ => 'radio',
        };
        for (final entry in _prioritize(
          state.worldEntries.where((item) => item.domain == domain).toList(),
          targetId,
          (item) => item.id,
        )) {
          cards.add(_Entry(
            icon: _domainIcon(domain),
            title: entry.name,
            subtitle: '${entry.district} · ${entry.category}',
            details: '${entry.summary}\n${entry.statA} · ${entry.statB}',
            lockedChapter:
                entry.chapterMin > state.activeChapter ? entry.chapterMin : null,
            stats: const [],
            action: mapAction(entry.linkedPinId, entry.chapterMin),
          ));
        }
        if (section == 6) {
          for (final house
              in _prioritize(state.safehouses, targetId, (item) => item.id)) {
            final locked = house.chapterMin > state.activeChapter;
            cards.add(_Entry(
              icon: Icons.home_outlined,
              title: house.name,
              subtitle: house.district,
              details: house.perk,
              lockedChapter: locked ? house.chapterMin : null,
              action: locked
                  ? null
                  : TextButton(
                      onPressed: () => state.setActiveSafehouse(house.id),
                      child: Text(state.activeSafehouse?.id == house.id
                          ? 'Aktiv'
                          : 'Auswählen'),
                    ),
            ));
          }
        }
        break;
    }
    return AtlasPage(
      key: ValueKey('arsenal-$section-${targetId ?? ''}'),
      eyebrow: 'ATLAS 030 / ${category.toUpperCase()}',
      title: section == 8 ? 'Tresor-Codes' : 'Codex',
      subtitle: 'Neun verknüpfte Bereiche der Küstenwelt.',
      onBackDeck: onBackDeck,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, label) in categories.indexed)
                ChoiceChip(
                  label: Text(label),
                  selected: section == index,
                  onSelected: (_) => onSectionChanged(index),
                ),
            ],
          ),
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

const codexStatTrackColor = Color(0xFF1E293B);
const codexStatFillColors = [Color(0xFF38BDF8), Color(0xFF22D3EE)];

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
    this.artworkId,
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
  final String? artworkId;
  final String? silhouetteKind;

  @override
  Widget build(BuildContext context) {
    final locked = lockedChapter != null;
    return AtlasCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!locked && (isVehicle || isGear))
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 12),
          child: _ItemArtwork(
            artworkId: artworkId,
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

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({
    required this.character,
    required this.isActive,
    required this.onSelect,
    required this.mapAction,
    this.lockedChapter,
  });

  final AtlasCharacter character;
  final bool isActive;
  final VoidCallback? onSelect;
  final Widget mapAction;
  final int? lockedChapter;

  @override
  Widget build(BuildContext context) {
    final locked = lockedChapter != null;
    return AtlasCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: const Size(82, 102),
              painter: CharacterPortraitPainter(
                paletteIndex: character.paletteIndex,
                accentHex: character.accentHex,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(character.name,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '${character.faction} · ${character.district} · ${character.role}',
                  style: const TextStyle(
                      color: AtlasColors.accent, fontSize: 12),
                ),
                const SizedBox(height: 8),
                if (locked)
                  Text('Verfügbar ab Kapitel $lockedChapter',
                      style: Theme.of(context).textTheme.bodyMedium)
                else
                  Text(character.bio,
                      style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 0,
                  children: [
                    TextButton(
                      onPressed: onSelect,
                      child: Text(isActive
                          ? 'Aktiver Begleiter'
                          : 'Als Begleiter auf Home wählen'),
                    ),
                    mapAction,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
                key: const ValueKey('codex-stat-track'),
                height: 6,
                color: codexStatTrackColor,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (value / 100).clamp(0.0, 1.0).toDouble(),
                  child: const DecoratedBox(
                    key: ValueKey('codex-stat-fill'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: codexStatFillColors),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _LockedChapterBadge extends StatelessWidget {
  const _LockedChapterBadge({required this.chapter});

  final int chapter;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: codexStatTrackColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AtlasColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 14, color: AtlasColors.muted),
                const SizedBox(width: 6),
                Text(
                  'Ab Kapitel $chapter',
                  style: const TextStyle(
                    color: AtlasColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// HD Arsenal art: `arsenal/<item id>.webp`, then `arsenal/<kind>.webp`,
/// then the vector silhouette.
class _ItemArtwork extends StatelessWidget {
  const _ItemArtwork({required this.artworkId, required this.kind});

  final String? artworkId;
  final String kind;

  static const _cacheWidth = 192;

  @override
  Widget build(BuildContext context) {
    Widget silhouette(BuildContext context) => Center(
          child: CustomPaint(
            size: const Size(52, 42),
            painter: VehicleSilhouettePainter(
              kind: kind,
              color: AtlasColors.accent,
            ),
          ),
        );
    Widget categoryArtwork(BuildContext context) => AtlasArtworkView(
          assetPath: AppConfig.arsenalArtworkAsset(kind),
          cacheWidth: _cacheWidth,
          fallbackBuilder: silhouette,
        );
    final id = artworkId;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AtlasColors.surfaceRaised.withValues(alpha: .55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AtlasColors.border),
        ),
        child: SizedBox(
          width: 64,
          height: 52,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: id == null
                ? categoryArtwork(context)
                : AtlasArtworkView(
                    assetPath: AppConfig.arsenalArtworkAsset(id),
                    cacheWidth: _cacheWidth,
                    fallbackBuilder: categoryArtwork,
                  ),
          ),
        ),
      ),
    );
  }
}

String _vehicleSilhouetteKind(String category) => switch (category) {
      'Motorrad' => 'motorcycle',
      'Gelände' => 'offroader',
      'Boot' => 'boat',
      _ => 'sports_car',
    };

IconData _domainIcon(String domain) => switch (domain) {
      'faction' => Icons.groups_outlined,
      'business' => Icons.storefront_outlined,
      'property' => Icons.home_work_outlined,
      _ => Icons.radio_outlined,
    };
