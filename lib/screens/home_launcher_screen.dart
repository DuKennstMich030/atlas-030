import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../services/atlas_search_engine.dart';
import '../theme/atlas_theme.dart';
import '../widgets/common/atlas_district_banner.dart';
import '../widgets/creator/share_card_sheet.dart';
import '../widgets/creator/streamer_hud_toggle.dart';
import '../widgets/daily_hunt/daily_hunt_hud_card.dart';
import '../widgets/launcher_app_icon.dart';
import '../widgets/onboarding/atlas_onboarding_screen.dart';
import '../widgets/world_scene_backdrop.dart';
import 'world_pack_manager_screen.dart';

class HomeLauncherScreen extends StatefulWidget {
  const HomeLauncherScreen({
    super.key,
    required this.isVisible,
    required this.onOpen,
  });

  final bool isVisible;
  final void Function(int screen, {int? arsenalSection, String? targetId}) onOpen;

  @override
  State<HomeLauncherScreen> createState() => _HomeLauncherScreenState();
}

class _HomeLauncherScreenState extends State<HomeLauncherScreen> {
  var _page = 0;
  final _pages = PageController();
  final _tilt = ValueNotifier(Offset.zero);
  Offset? _dragStart;

  @override
  void dispose() {
    _pages.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final rank = state.explorerRank;
    final streamer = StreamerModeProvider.maybeOf(context);
    final streaming = streamer?.isStreamerMode ?? false;
    Color panel(Color regular) => streamer?.hudPanelColor(regular) ?? regular;
    return Scaffold(
      backgroundColor: AtlasColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          TickerMode(
            enabled: widget.isVisible && state.movingScenes,
            child: WorldSceneBackdrop(
              theme: state.worldTheme,
              weather: state.weatherEffect,
              isVisible: widget.isVisible,
              movingScenes: state.movingScenes,
              pages: _pages,
              tilt: _tilt,
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
              const dockHeight = 176.0;
              final compact = constraints.maxHeight < 800;
              final sectionGap = compact ? 4.0 : 8.0;
              // The hunt HUD starts below the upper 55 % so the hero sky and
              // skyline stay unobstructed; smaller screens scroll the dock.
              final openHeight = (constraints.maxHeight * .55 - 84)
                  .clamp(12.0, double.infinity).toDouble();
              final dockGap = (constraints.maxHeight * .45 - 390)
                  .clamp(sectionGap, double.infinity).toDouble();
              return SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              atlasWorldThemeAccent(state.worldTheme),
                              const Color(0xFF9D4EDD),
                              Colors.white.withValues(alpha: .75),
                            ],
                          ),
                        ),
                        padding: const EdgeInsets.all(2),
                        child: CircleAvatar(
                          backgroundColor: const Color(0xFF08111D),
                          foregroundColor: Colors.white,
                          child: Icon(_avatarIcon(state.avatarEmblem), size: 23),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _PlayerName(
                              name: StreamerModeProvider.resolvePlayerName(
                                state.playerName,
                                masked: streaming,
                              ),
                              masked: streaming,
                            ),
                            Text(
                              '${state.activeCompanionName}\n${state.activeSafehouse?.district ?? 'Kein Unterschlupf gewählt'}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AtlasColors.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _StatusPill(
                            chapter: state.activeChapter,
                            color: panel(_hudPanel),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _QuickButton(
                                icon: Icons.palette_outlined,
                                label: 'Profil & Themen',
                                color: panel(_hudPanel),
                                onTap: () => widget.onOpen(6),
                              ),
                              _QuickButton(
                                icon: Icons.timer_outlined,
                                label: 'Sitzung',
                                color: panel(_hudPanel),
                                onTap: () => widget.onOpen(5),
                              ),
                              _QuickButton(
                                icon: Icons.tune,
                                label: 'Einstellungen',
                                color: panel(_hudPanel),
                                onTap: () => _showSettings(context),
                              ),
                              const StreamerHudToggleButton(panelColor: _hudPanel),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (event) => _dragStart = event.localPosition,
                    onPointerMove: (event) {
                      final start = _dragStart;
                      if (start == null || !state.movingScenes) return;
                      final delta = (event.localPosition - start) / 12;
                      _tilt.value = Offset(
                        delta.dx.clamp(-12.0, 12.0).toDouble(),
                        delta.dy.clamp(-8.0, 8.0).toDouble(),
                      );
                    },
                    onPointerUp: (_) => _resetTilt(),
                    onPointerCancel: (_) => _resetTilt(),
                    child: SizedBox(height: openHeight, width: double.infinity),
                  ),
                  DailyHuntHudCard(
                    hunt: state.dailyHuntState,
                    explorerLevel: rank.level,
                    rankTitleDe: rank.titleDe,
                    explorerXp: rank.xp,
                    levelFraction: rank.levelFraction,
                    xpToNextLevel: rank.xpToNextLevel,
                    accent: atlasWorldThemeAccent(state.worldTheme),
                    panelColor: panel(DailyHuntHudCard.defaultPanelColor),
                    onTaskTap: (task) {
                      final targetId = state.focusDailyHuntTask(task);
                      widget.onOpen(1, targetId: targetId);
                    },
                  ),
                  SizedBox(height: sectionGap),
                  Material(
                    color: panel(_hudPanel),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _showSearch(context, state),
                      child: Container(
                        height: compact ? 44 : 49,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .16),
                          ),
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: .08),
                              panel(_hudPanel),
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
                  SizedBox(height: dockGap),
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
                      Container(
                        key: const ValueKey('launcher-page-badge'),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: panel(const Color(0xD9070D1A)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withValues(alpha: .16)),
                        ),
                        child: Text(
                          'SEITE ${_page + 1} / 2',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? sectionGap : 9),
                  SizedBox(
                    height: dockHeight,
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [
                        _TilePage(
                          tiles: [
                            _TileData('Karte', LauncherGlyph.map, 1, atlasWorldThemeAccent(state.worldTheme)),
                            const _TileData('Codex', LauncherGlyph.book, 3, Color(0xFFFFB74D)),
                            const _TileData('Fortschritt', LauncherGlyph.progress, 2, Color(0xFF69F0AE)),
                            const _TileData('Tresor-Codes', LauncherGlyph.key, 3, Color(0xFFFF8A65), section: 8),
                            const _TileData('Führer', LauncherGlyph.compass, -1, Color(0xFF80D8FF)),
                            const _TileData('Sitzung', LauncherGlyph.clock, 5, Color(0xFFEA80FC), isNew: true),
                            const _TileData('Themen', LauncherGlyph.palette, 6, Color(0xFFFFD54F)),
                            const _TileData('Impressum', LauncherGlyph.document, -5, Color(0xFF90A4AE)),
                          ],
                          onTap: (tile) => _activateTile(context, state, tile),
                        ),
                        _TilePage(
                          tiles: [
                            const _TileData('Profil', LauncherGlyph.profile, 6, Color(0xFFFFD54F)),
                            const _TileData('Story-Shield', LauncherGlyph.shield, -3, Color(0xFF80CBC4)),
                            const _TileData('Bezirke', LauncherGlyph.districts, -4, Color(0xFF80D8FF)),
                            const _TileData('Über App', LauncherGlyph.info, -6, Color(0xFFFFAB91)),
                            const _TileData('Share-Card', LauncherGlyph.share, -7, Color(0xFF00E5FF)),
                            const _TileData('Weltpakete', LauncherGlyph.packs, -8, Color(0xFF42D3C5)),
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
                                ? atlasWorldThemeAccent(state.worldTheme)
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
              );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _resetTilt() {
    _dragStart = null;
    _tilt.value = Offset.zero;
  }

  void _activateTile(
    BuildContext context,
    AtlasState state,
    _TileData tile,
  ) {
    switch (tile.route) {
      case -1:
        widget.onOpen(7);
        break;
      case -3:
        _showStoryShield(context, state);
        break;
      case -4:
        _showDistricts(context, state);
        break;
      case -5:
        _showImprint(context);
        break;
      case -6:
        _showOverview(context, state);
        break;
      case -7:
        unawaited(ShareCardGeneratorSheet.show(context));
        break;
      case -8:
        WorldPackManagerScreen.open(context);
        break;
      default:
        if (tile.route == 1) state.setQuery('');
        widget.onOpen(tile.route, arsenalSection: tile.section);
    }
  }

  Future<void> _showSearch(BuildContext context, AtlasState state) async {
    state.setQuery('');
    final selectedEntry = await showModalBottomSheet<AtlasSearchEntry>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AtlasColors.background,
        builder: (sheetContext) => _UnifiedSearchSheet(
          onOpenEntry: (entry) => Navigator.pop(sheetContext, entry),
          onUnlock: () => state.setActiveChapter(5),
        ),
    );
    if (mounted && selectedEntry != null) {
      _openSearchEntry(state, selectedEntry);
    }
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
        widget.onOpen(3, arsenalSection: 2, targetId: entry.id);
        break;
      case 'gear':
        widget.onOpen(3, arsenalSection: 3, targetId: entry.id);
        break;
      case 'code':
        widget.onOpen(3, arsenalSection: 8, targetId: entry.id);
        break;
      case 'safehouse':
        widget.onOpen(3, arsenalSection: 6, targetId: entry.id);
        break;
      case 'character':
        widget.onOpen(3, arsenalSection: 0, targetId: entry.id);
        break;
      case 'faction':
        widget.onOpen(3, arsenalSection: 4, targetId: entry.id);
        break;
      case 'business':
        widget.onOpen(3, arsenalSection: 5, targetId: entry.id);
        break;
      case 'property':
        widget.onOpen(3, arsenalSection: 6, targetId: entry.id);
        break;
      case 'radio':
        widget.onOpen(3, arsenalSection: 7, targetId: entry.id);
        break;
      case 'secret':
      case 'district_guide':
      case 'story_ending':
        widget.onOpen(7);
        break;
      case 'trophy':
      case 'collectible':
      case 'wildlife':
        widget.onOpen(2);
        break;
    }
  }

  Future<void> _showSettings(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AtlasColors.background,
        builder: (sheetContext) {
          final streamer = StreamerModeProvider.maybeOf(sheetContext);
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(20),
              children: [
                Text('EINSTELLUNGEN', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const ListTile(
                  leading: Icon(Icons.offline_bolt_outlined, color: AtlasColors.accent),
                  title: Text('Offline-Modus'),
                  subtitle: Text('Deine Daten bleiben auf diesem Gerät.'),
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined, color: AtlasColors.accent),
                  title: const Text('Weltstudio öffnen'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onOpen(6);
                  },
                ),
                if (streamer != null) ...[
                  SwitchListTile(
                    key: const ValueKey('settings-streamer-hud'),
                    secondary: Icon(
                      streamer.isStreamerMode
                          ? Icons.videocam_rounded
                          : Icons.videocam_outlined,
                      color: streamer.isStreamerMode
                          ? StreamerHudToggleButton.activeColor
                          : AtlasColors.accent,
                    ),
                    title: const Text(StreamerModeProvider.toggleTooltipDe),
                    subtitle: const Text(
                      'Blendet Namen, Datensicherung, Paketimport und -export sowie Versionsangaben aus. Erhöht den Kontrast für Aufnahmen.',
                    ),
                    value: streamer.isStreamerMode,
                    onChanged: (_) => unawaited(streamer.toggleStreamerMode()),
                  ),
                  SwitchListTile(
                    key: const ValueKey('settings-crop-guides'),
                    secondary: const Icon(Icons.crop_portrait, color: AtlasColors.accent),
                    title: const Text('9:16-Bildrahmen'),
                    subtitle: const Text(
                      'Eckmarken für Hochformat-Aufnahmen – nur mit aktivem Streamer-Clean-HUD.',
                    ),
                    value: streamer.showNineSixteenGuides,
                    onChanged: streamer.isStreamerMode
                        ? (_) => unawaited(streamer.toggleNineSixteenGuides())
                        : null,
                  ),
                ],
                ListTile(
                  leading: const Icon(Icons.layers_outlined, color: AtlasColors.accent),
                  title: const Text('Weltpakete'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    WorldPackManagerScreen.open(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.explore_outlined, color: AtlasColors.accent),
                  title: const Text('Willkommen & Hinweise'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute(builder: (_) => const AtlasOnboardingScreen(review: true)),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline, color: AtlasColors.accent),
                  title: const Text('Rechtliches & Impressum'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showImprint(context);
                  },
                ),
              ],
            ),
          );
        },
      );

  Future<void> _showStoryShield(BuildContext context, AtlasState state) =>
      showModalBottomSheet<void>(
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
                    title: Text(chapter.id == 5
                        ? 'Alle Kapitel · Vollständige Karte'
                        : 'Kap. ${chapter.id} · ${chapter.title}'),
                    trailing: chapter.id == state.activeChapter
                        ? const Icon(Icons.check_circle, color: AtlasColors.accent)
                        : null,
                    onTap: () {
                      state.setActiveChapter(chapter.id);
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
          ),
      );

  Future<void> _showDistricts(BuildContext context, AtlasState state) =>
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: AtlasColors.background,
          builder: (context) {
            final chapter = state.activeChapter;
            final groups = <String, List<AtlasPin>>{
              for (final district in state.availableDistricts) district: [],
            };
            for (final pin in state.pins) {
              (groups[pin.district] ??= []).add(pin);
            }
            return SafeArea(
              minimum: const EdgeInsets.only(bottom: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .8,
                ),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                  children: [
                    Text('BEZIRKE', style: Theme.of(context).textTheme.titleLarge),
                    for (final district in groups.keys.toList()..sort())
                      Builder(builder: (context) {
                        final available = groups[district]!
                            .where((pin) => pin.chapterMin <= chapter)
                            .toList(growable: false);
                        final found = available
                            .where((pin) => state.completedPinIds.contains(pin.id))
                            .length;
                        final landmarks = groups[district]!
                            .where((pin) => pin.category == 'landmark')
                            .toList(growable: false);
                        return ListTile(
                          key: ValueKey('district-$district'),
                          leading: SizedBox(
                            width: 56,
                            height: 40,
                            child: state.activePackId ==
                                        AppConfig.defaultWorldPackId &&
                                    landmarks.isNotEmpty
                                ? _DistrictMapThumbnail(pins: landmarks)
                                : AtlasDistrictBanner(
                                    district: district,
                                    height: 40,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                          ),
                          title: Text(district),
                          subtitle: Text(
                            '$found / ${available.length} im Kap. $chapter · ${available.length - found} offen',
                          ),
                        );
                      }),
                  ],
                ),
              ),
            );
          },
      );

  Future<void> _showOverview(BuildContext context, AtlasState state) =>
      showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            key: const ValueKey('about-overview'),
            title: const Text('Über ATLAS 030'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isStreaming(context)
                        ? '${AppConfig.appSubtitle} · Version: ${StreamerModeProvider.hiddenNoticeDe}'
                        : '${AppConfig.appSubtitle} · Version ${AppConfig.appVersion}',
                  ),
                  const SizedBox(height: 12),
                  const _OverviewRow(
                    icon: Icons.offline_bolt_outlined,
                    title: 'Offline nutzbar',
                    detail: 'Fortschritt, Route und Profil werden nur lokal auf diesem Gerät gespeichert. Keine Analyse- oder Nutzungsdaten.',
                  ),
                  const _OverviewRow(
                    icon: Icons.speed,
                    title: '185-Hz-Vektor-Engine',
                    detail: 'Karte, Cluster und Beschriftungen werden als skalierbare Vektorgrafik gezeichnet.',
                  ),
                  _OverviewRow(
                    icon: Icons.inventory_2_outlined,
                    title: 'Katalog',
                    detail: '${state.pins.length} Orte · ${state.characters.length} Charaktere · '
                        '${state.vehicles.length} Fahrzeuge · ${state.codes.length} Tresor-Codes',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schließen'),
              ),
            ],
          ),
      );

  Future<void> _showImprint(BuildContext context) =>
      showDialog<void>(
          context: context,
          builder: (context) {
            // The Streamer-Clean-HUD hides the publisher handle and contact.
            final streaming = _isStreaming(context);
            final publisher = streaming ? 'ATLAS 030' : 'ATLAS 030 von DuKennstMich030';
            final contact = streaming
                ? 'Impressum und Kontakt: ${StreamerModeProvider.hiddenNoticeDe}.'
                : 'Impressum und Kontakt: ${AppConfig.legalImprint}.';
            return AlertDialog(
              title: const Text('Impressum'),
              content: SingleChildScrollView(
                child: Text(
                  '$publisher ist ein unabhängiges, lokal gespeichertes Begleitprojekt mit einer eigens gestalteten Küstenwelt. Es ist nicht mit einem Spielehersteller verbunden.\n\n'
                  '$contact Die App überträgt keine Analyse- oder Nutzungsdaten.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Schließen'),
                ),
              ],
            );
          },
      );
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AtlasColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(detail, style: const TextStyle(color: AtlasColors.muted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TilePage extends StatelessWidget {
  const _TilePage({required this.tiles, required this.onTap});

  final List<_TileData> tiles;
  final ValueChanged<_TileData> onTap;

  @override
  Widget build(BuildContext context) => GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 6,
              mainAxisExtent: 84,
            ),
            itemBuilder: (context, index) {
              final tile = tiles[index];
              return LauncherAppIcon(
                label: tile.title,
                glyph: tile.glyph,
                accent: tile.accent,
                isNew: tile.isNew,
                onTap: () => onTap(tile),
              );
        },
      );
}

class _TileData {
  const _TileData(
    this.title,
    this.glyph,
    this.route,
    this.accent, {
    this.section,
    this.isNew = false,
  });

  final String title;
  final LauncherGlyph glyph;
  final int route;
  final Color accent;
  final int? section;
  final bool isNew;
}

const _hudPanel = Color(0xE60B1222);

bool _isStreaming(BuildContext context) =>
    StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false;

/// Launcher player name; the short masked label scales instead of
/// ellipsizing so it stays fully readable on 360 dp screens.
class _PlayerName extends StatelessWidget {
  const _PlayerName({required this.name, required this.masked});

  final String name;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      name,
      key: const ValueKey('launcher-player-name'),
      maxLines: 1,
      overflow: masked ? TextOverflow.visible : TextOverflow.ellipsis,
      softWrap: !masked,
      style: TextStyle(
        color: AtlasColors.text,
        fontWeight: FontWeight.w800,
        fontSize: 17,
        letterSpacing: masked ? 1.1 : null,
      ),
    );
    if (!masked) return text;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: text,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.chapter, required this.color});

  final int chapter;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          child: Text(
            'ATLAS 030 · KAP. $chapter / 5',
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

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(13),
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          icon: Icon(icon, size: 18, color: AtlasColors.accent),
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
                          subtitle: Text(_entryLabel(entry)),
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

class _DistrictMapThumbnail extends StatelessWidget {
  const _DistrictMapThumbnail({required this.pins});

  final List<AtlasPin> pins;

  @override
  Widget build(BuildContext context) {
    final x = pins.map((pin) => pin.x).reduce((a, b) => a + b) / pins.length;
    final y = pins.map((pin) => pin.y).reduce((a, b) => a + b) / pins.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: AtlasColors.accent.withValues(alpha: .7)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.maxWidth * 4;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: constraints.maxWidth / 2 - x * size,
                  top: constraints.maxHeight / 2 - y * size,
                  width: size,
                  height: size,
                  child: Image.asset(
                    AppConfig.worldMapArtworkAsset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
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

String _entryLabel(AtlasSearchEntry entry) {
  if (entry.kind != 'pin') return _entryKindLabel(entry.kind);
  final pin = entry.item as AtlasPin;
  final reward = pin.reward.toLowerCase();
  if (reward.startsWith('charakter')) return 'Charakter · Karte';
  if (reward.startsWith('fahrzeug')) return 'Fahrzeug · Karte';
  if (reward.startsWith('waffe')) return 'Waffe · Karte';
  if (reward.startsWith('fraktion')) return 'Fraktion · Karte';
  if (reward.startsWith('radio')) return 'Radio · Karte';
  if (reward.startsWith('tierwelt')) return 'Tierwelt · Karte';
  return _entryKindLabel(entry.kind);
}

IconData _avatarIcon(String emblem) => switch (emblem) {
      'Leuchtfeuer' => Icons.lightbulb_outline,
      'Welle' => Icons.waves,
      'Sternkarte' => Icons.auto_awesome,
      _ => Icons.explore_outlined,
    };
