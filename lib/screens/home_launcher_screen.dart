import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../services/atlas_search_engine.dart';
import '../theme/atlas_theme.dart';
import '../widgets/tactical_deck_tile.dart';
import '../widgets/world_scene_backdrop.dart';

class HomeLauncherScreen extends StatefulWidget {
  const HomeLauncherScreen({
    super.key,
    required this.isVisible,
    required this.onOpen,
  });

  final bool isVisible;
  final void Function(int screen, {int? arsenalSection}) onOpen;

  @override
  State<HomeLauncherScreen> createState() => _HomeLauncherScreenState();
}

class _HomeLauncherScreenState extends State<HomeLauncherScreen> {
  var _page = 0;
  var _modalOpen = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final progress = state.explorerProgress;
    final nextPin = state.nextRoutePin;
    return Scaffold(
      backgroundColor: AtlasColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          WorldSceneBackdrop(
            theme: state.worldTheme,
            weather: state.weatherEffect,
            isVisible: widget.isVisible && !_modalOpen,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              _themeAccent(state.worldTheme),
                              const Color(0xFF9D4EDD),
                              Colors.white.withValues(alpha: .75),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _themeAccent(state.worldTheme)
                                  .withValues(alpha: .35),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Icon(
                          _avatarIcon(state.avatarEmblem),
                          color: const Color(0xFF08111D),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.playerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AtlasColors.text,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            Text(
                              '${nextPin?.district ?? 'Küstenarchipel'} · ${nextPin == null ? 'Alle offenen Ziele erledigt' : nextPin.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AtlasColors.muted,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 4),
                            _RankBadge(
                              label: 'RANG ${progress.level} · ${progress.rank}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusPill(chapter: state.activeChapter),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _QuickButton(
                          icon: Icons.palette_outlined,
                          label: 'Profil & Themen',
                          onTap: () => widget.onOpen(6),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickButton(
                          icon: Icons.timer_outlined,
                          label: 'Sitzung',
                          onTap: () => widget.onOpen(5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickButton(
                          icon: Icons.tune,
                          label: 'Einstellungen',
                          onTap: () => _showSettings(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: const Color(0xE60B1222),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _showSearch(context, state),
                      child: Container(
                        height: 49,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .16),
                          ),
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: .08),
                              const Color(0xE60B1222),
                            ],
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.search, color: AtlasColors.accent),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Orte, Codes, Fahrzeuge, Aufträge suchen…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AtlasColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Icon(Icons.arrow_forward, size: 17),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'TAKTIK-DECK',
                          style: TextStyle(
                            color: AtlasColors.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      Text(
                        'SEITE ${_page + 1} / 2',
                        style: TextStyle(
                          color: _themeAccent(state.worldTheme),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Expanded(
                    child: PageView(
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [
                        _TilePage(
                          tiles: [
                            _TileData('Karte', 'Küstenarchipel', Icons.map_outlined, 1, _themeAccent(state.worldTheme)),
                            _TileData('Codex', 'Arsenal & Katalog', Icons.menu_book_outlined, 3, const Color(0xFFFFB74D)),
                            _TileData('Fortschritt', 'Fortschritt in %', Icons.insights_outlined, 2, const Color(0xFF69F0AE)),
                            _TileData('Tresor-Codes', 'Zugangscodes', Icons.key_outlined, 3, const Color(0xFFFF8A65), section: 2),
                            _TileData('Führer', 'Tipps & Orientierung', Icons.explore_outlined, -1, const Color(0xFF80D8FF)),
                            _TileData('Sitzung', 'Spielzeit im Blick', Icons.timer_outlined, 5, const Color(0xFFEA80FC), isNew: true),
                            _TileData('Themen', 'Profil & Weltstudio', Icons.palette_outlined, 6, const Color(0xFFFFD54F)),
                            _TileData('Einstellungen', 'App & Datenschutz', Icons.settings_outlined, -2, const Color(0xFF90A4AE)),
                          ],
                          onTap: (tile) => _activateTile(context, state, tile),
                        ),
                        _TilePage(
                          tiles: [
                            _TileData('Profil & Backup', 'Name, Abzeichen, Daten', Icons.badge_outlined, 6, const Color(0xFFFFD54F)),
                            _TileData('Story-Shield', 'Kapitel sicher wählen', Icons.shield_outlined, -3, const Color(0xFF80CBC4)),
                            _TileData('Bezirke', 'Sechs Küstenregionen', Icons.grid_view, -4, const Color(0xFF80D8FF)),
                            _TileData('Über ATLAS 030', 'Projekt & Hinweise', Icons.info_outline, -5, const Color(0xFFFFAB91)),
                          ],
                          onTap: (tile) => _activateTile(context, state, tile),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var index = 0; index < 2; index++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _page == index ? 20 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _page == index
                                ? _themeAccent(state.worldTheme)
                                : Colors.white.withValues(alpha: .32),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ATLAS 030  ·  DEIN OFFLINE-KÜSTENBEGLEITER',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .58),
                      fontSize: 9,
                      letterSpacing: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _activateTile(
    BuildContext context,
    AtlasState state,
    _TileData tile,
  ) {
    switch (tile.route) {
      case -1:
        _showGuide(context, state);
        break;
      case -2:
        _showSettings(context);
        break;
      case -3:
        _showStoryShield(context, state);
        break;
      case -4:
        _showDistricts(context, state);
        break;
      case -5:
        _showAbout(context);
        break;
      default:
        widget.onOpen(tile.route, arsenalSection: tile.section);
    }
  }

  Future<void> _showSearch(BuildContext context, AtlasState state) async {
    state.setQuery('');
    AtlasSearchEntry? selectedEntry;
    await _pauseBackdropForModal<void>(
      () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AtlasColors.background,
        builder: (context) => _UnifiedSearchSheet(
          onOpenEntry: (entry) {
            selectedEntry = entry;
            Navigator.pop(context);
          },
          onUnlock: () => state.setActiveChapter(5),
        ),
      ),
    );
    final entry = selectedEntry;
    if (mounted && entry != null) _openSearchEntry(state, entry);
  }

  void _openSearchEntry(AtlasState state, AtlasSearchEntry entry) {
    switch (entry.kind) {
      case 'chapter':
        state.setActiveChapter(entry.chapterMin);
        break;
      case 'pin':
        state.selectPin(entry.item as AtlasPin);
        widget.onOpen(1);
        break;
      case 'contract':
        widget.onOpen(2);
        break;
      case 'vehicle':
        widget.onOpen(3, arsenalSection: 0);
        break;
      case 'gear':
        widget.onOpen(3, arsenalSection: 1);
        break;
      case 'code':
        widget.onOpen(3, arsenalSection: 2);
        break;
      case 'safehouse':
        widget.onOpen(3, arsenalSection: 3);
        break;
    }
  }

  Future<void> _showSettings(BuildContext context) =>
      _pauseBackdropForModal<void>(
        () => showModalBottomSheet<void>(
          context: context,
          backgroundColor: AtlasColors.background,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                runSpacing: 6,
                children: [
                  Text('EINSTELLUNGEN', style: Theme.of(context).textTheme.titleLarge),
                  const ListTile(
                    leading: Icon(Icons.offline_bolt_outlined, color: AtlasColors.accent),
                    title: Text('Offline-Modus'),
                    subtitle: Text('Deine Daten bleiben auf diesem Gerät.'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.palette_outlined, color: AtlasColors.accent),
                    title: const Text('Weltstudio öffnen'),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onOpen(6);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.info_outline, color: AtlasColors.accent),
                    title: const Text('Rechtliches & Impressum'),
                    onTap: () {
                      Navigator.pop(context);
                      _showAbout(context);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Future<void> _showStoryShield(BuildContext context, AtlasState state) =>
      _pauseBackdropForModal<void>(
        () => showModalBottomSheet<void>(
          context: context,
          backgroundColor: AtlasColors.background,
          builder: (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(18),
              children: [
                Text('STORY-SHIELD', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const Text('Wähle, bis zu welchem Kapitel Inhalte angezeigt werden.'),
                for (final chapter in state.chapters)
                  ListTile(
                    title: Text('Kap. ${chapter.id} · ${chapter.title}'),
                    trailing: chapter.id == state.activeChapter
                        ? const Icon(Icons.check_circle, color: AtlasColors.accent)
                        : null,
                    onTap: () {
                      state.setActiveChapter(chapter.id);
                      Navigator.pop(context);
                    },
                  ),
                TextButton(
                  onPressed: () {
                    state.setActiveChapter(5);
                    Navigator.pop(context);
                  },
                  child: const Text('In Kap. 5 anzeigen'),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _showDistricts(BuildContext context, AtlasState state) =>
      _pauseBackdropForModal<void>(
        () => showModalBottomSheet<void>(
          context: context,
          backgroundColor: AtlasColors.background,
          builder: (context) {
            final groups = <String, List<AtlasPin>>{};
            for (final pin in state.pins) {
              (groups[pin.district] ??= []).add(pin);
            }
            return SafeArea(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(18),
                children: [
                  Text('BEZIRKE', style: Theme.of(context).textTheme.titleLarge),
                  for (final district in groups.keys.toList()..sort())
                    ListTile(
                      leading: const Icon(Icons.place_outlined, color: AtlasColors.accent),
                      title: Text(district),
                      subtitle: Text(
                        '${groups[district]!.where((pin) => pin.chapterMin <= state.activeChapter && state.completedPinIds.contains(pin.id)).length} / ${groups[district]!.length} Orte gefunden',
                      ),
                      trailing: Text(
                        '${groups[district]!.where((pin) => pin.chapterMin <= state.activeChapter).length} offen',
                        style: const TextStyle(color: AtlasColors.muted),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );

  Future<void> _showGuide(BuildContext context, AtlasState state) {
    final guidePin = state.nextRoutePin;
    return _pauseBackdropForModal<void>(
      () => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AtlasColors.background,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FÜHRER', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('Orientierung für deine Erkundung an der Küste.'),
                const SizedBox(height: 12),
                Text(
                  guidePin == null
                      ? 'Alle freigeschalteten Orte sind markiert.'
                      : '${guidePin.title} · ${guidePin.tip}',
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onOpen(1);
                  },
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Karte öffnen'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAbout(BuildContext context) =>
      _pauseBackdropForModal<void>(
        () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Über ATLAS 030'),
            content: const SingleChildScrollView(
              child: Text(
                'ATLAS 030 von DuKennstMich030 ist ein unabhängiges, lokal gespeichertes Begleitprojekt mit einer eigens gestalteten Küstenwelt. Es ist nicht mit einem Spielehersteller verbunden.\n\n'
                'Impressum und Kontakt: Angaben werden vom Herausgeber ergänzt. Die App überträgt keine Analyse- oder Nutzungsdaten.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schließen'),
              ),
            ],
          ),
        ),
      );

  Future<void> _pauseBackdropForModal<T>(Future<T?> Function() show) async {
    setState(() => _modalOpen = true);
    try {
      await show();
    } finally {
      if (mounted) setState(() => _modalOpen = false);
    }
  }
}

class _TilePage extends StatelessWidget {
  const _TilePage({required this.tiles, required this.onTap});

  final List<_TileData> tiles;
  final ValueChanged<_TileData> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final tileWidth = (constraints.maxWidth - 10) / 2;
          final tileHeight = (constraints.maxHeight - 30) / 4;
          return GridView.builder(
            padding: const EdgeInsets.only(bottom: 2),
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: tileWidth / tileHeight,
            ),
            itemBuilder: (context, index) {
              final tile = tiles[index];
              return TacticalDeckTile(
                title: tile.title,
                subtitle: tile.subtitle,
                icon: tile.icon,
                accent: tile.accent,
                isNew: tile.isNew,
                onTap: () => onTap(tile),
              );
            },
          );
        },
      );
}

class _TileData {
  const _TileData(
    this.title,
    this.subtitle,
    this.icon,
    this.route,
    this.accent, {
    this.section,
    this.isNew = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final int route;
  final Color accent;
  final int? section;
  final bool isNew;
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.chapter});

  final int chapter;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xE60B1222),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          child: Text(
            'ATLAS 030\nKAP. $chapter–5',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AtlasColors.accent,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
        ),
      );
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: AtlasColors.accent.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AtlasColors.accent.withValues(alpha: .34)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AtlasColors.accent,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: .7,
          ),
        ),
      );
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xE60B1222),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
            child: Column(
              children: [
                Icon(icon, size: 17, color: AtlasColors.accent),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9, color: AtlasColors.text),
                ),
              ],
            ),
          ),
        ),
      );
}

class _UnifiedSearchSheet extends StatelessWidget {
  const _UnifiedSearchSheet({
    required this.onOpenEntry,
    required this.onUnlock,
  });

  final ValueChanged<AtlasSearchEntry> onOpenEntry;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) => Consumer<AtlasState>(
        builder: (context, state, _) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.viewInsetsOf(context).bottom + 16,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TAKTIK-SUCHE', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    onChanged: state.setQuery,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Orte, Codes, Fahrzeuge, Aufträge suchen…',
                    ),
                  ),
                  if (state.allCatalogHiddenCount > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${state.allCatalogHiddenCount} Einträge sind durch das Story-Shield verborgen.',
                            style: const TextStyle(color: AtlasColors.muted, fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: onUnlock,
                          child: const Text('In Kap. 5 anzeigen'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: state.allSearchResults.length,
                      itemBuilder: (context, index) {
                        final entry = state.allSearchResults[index];
                        return ListTile(
                          key: ValueKey(
                            'atlas-search-result-${entry.kind}-${entry.id}',
                          ),
                          leading: const Icon(Icons.place_outlined, color: AtlasColors.accent),
                          title: Text(entry.title),
                          subtitle: Text(_entryKindLabel(entry.kind)),
                          onTap: () => onOpenEntry(entry),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

String _entryKindLabel(String kind) => switch (kind) {
      'chapter' => 'Kapitel',
      'pin' => 'Ort · Karte',
      'code' => 'Tresor-Code',
      'vehicle' => 'Fahrzeug · Codex',
      'gear' => 'Ausrüstung · Codex',
      'contract' => 'Auftrag · Fortschritt',
      'safehouse' => 'Unterschlupf · Codex',
      _ => 'Katalogeintrag',
    };

IconData _avatarIcon(String emblem) => switch (emblem) {
      'Leuchtfeuer' => Icons.lightbulb_outline,
      'Welle' => Icons.waves,
      'Sternkarte' => Icons.auto_awesome,
      _ => Icons.explore_outlined,
    };

Color _themeAccent(String theme) => switch (theme) {
      'Neon-Hafen bei Nacht' => const Color(0xFF00F0FF),
      'Korallenbucht-Lagune' => const Color(0xFF1DE9B6),
      'Südkap-Sturm' => const Color(0xFF40C4FF),
      _ => const Color(0xFFFF9E2C),
    };
