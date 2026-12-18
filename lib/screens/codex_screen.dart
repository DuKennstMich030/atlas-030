import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/character_portrait_painter.dart';
import '../widgets/common/atlas_artwork_view.dart';
import '../widgets/companion/companion_widgets.dart';
import '../widgets/creator/share_card_canvas.dart';
import '../widgets/map/atlas_vector_painter.dart';
import '../widgets/vehicle_silhouette_painter.dart';
import 'atlas_map_screen.dart';
import 'code_list.dart';

class CodexScreen extends StatefulWidget {
  const CodexScreen({super.key, required this.onMapJump});
  final ValueChanged<String> onMapJump;

  @override
  State<CodexScreen> createState() => _CodexScreenState();
}

class _CodexScreenState extends State<CodexScreen> {
  String? _section;
  String _search = '';

  /// „Jetzt noch holen“ quick filter; only the list below rebuilds.
  final _nowOnly = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _nowOnly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: _nowOnly,
        builder: (context, nowOnly, _) => _build(context, nowOnly),
      );

  Widget _build(BuildContext context, bool nowOnly) {
    final state = context.watch<AtlasState>();
    final streaming = context.watch<StreamerModeProvider>().isStreamerMode;
    final codes = state.codes.where((c) => c.chapterMin <= state.activeChapter);
    final sections = [
      ...state.sections,
      if (codes.isNotEmpty && !streaming) 'Tresor-Codes',
      if (state.unlockedPins.any((p) => p.tip.isNotEmpty)) 'Taktischer Führer',
    ];
    final selected = sections.contains(_section) ? _section : null;
    final results = state.searchCatalog(_search);
    final nowOrNever = state.nowOrNeverPins;
    final nowIds = {for (final pin in nowOrNever) pin.id};
    final pins = results.visibleEntries.map((e) => e.item).whereType<AtlasPin>()
        .where((pin) => (!nowOnly || nowIds.contains(pin.id)) &&
            (selected == null || selected == pin.section ||
            (selected == 'Taktischer Führer' && pin.tip.isNotEmpty)))
        .toList();
    final matchingCodes = results.visibleEntries.map((e) => e.item).whereType<AtlasCode>();
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 174,
            pinned: true,
            title: const Row(
              children: [
                RepaintBoundary(
                  child: CustomPaint(size: Size.square(30),
                    painter: AtlasEmblemPainter(accent: AtlasColors.accent)),
                ),
                SizedBox(width: 10),
                Text(AppConfig.appName, style: TextStyle(
                    fontWeight: FontWeight.w900, letterSpacing: 2)),
              ],
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  const CodexHero(),
                  Positioned(
                    bottom: 12, left: 18, right: 18,
                    child: Text(streaming ? AppConfig.appSubtitle : state.worldSubtitle,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.shield_outlined, color: AtlasColors.accent),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('Story-Shield')),
                      DropdownButton<int>(
                        value: state.activeChapter,
                        items: [
                          for (var i = 1; i <= 5; i++)
                            DropdownMenuItem(value: i, child: Text('Kap. $i')),
                        ],
                        onChanged: (value) {
                          if (value != null) state.setActiveChapter(value);
                        },
                      ),
                      Switch(
                        value: state.spoilerShieldEnabled,
                        onChanged: state.setSpoilerShieldEnabled,
                      ),
                    ],
                  ),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search), hintText: 'Codex durchsuchen',
                      isDense: true,
                    ),
                    onChanged: (text) => setState(() => _search = text),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: NowOrNeverPill(
                        selected: nowOnly,
                        count: nowOrNever.length,
                        onChanged: (value) => _nowOnly.value = value,
                      ),
                    ),
                  ),
                  if (_search.isNotEmpty && results.hiddenCount > 0)
                    TextButton(
                      onPressed: () => state.setActiveChapter(5),
                      child: Text('${results.hiddenCount} weitere Treffer in Kap. 5 anzeigen'),
                    ),
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final item in <String?>[null, ...sections])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              selected: selected == item,
                              label: Text(item ?? 'Alle'),
                              showCheckmark: false,
                              onSelected: (_) {
                                atlasSelectionHaptic();
                                setState(() => _section = item);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList.builder(
            itemCount: pins.length,
            itemBuilder: (context, index) {
              final pin = pins[index];
              final completed = state.completedPinIds.contains(pin.id);
              final guide = selected == 'Taktischer Führer';
              return Card(
                elevation: 0,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: AtlasColors.border),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      key: ValueKey('codex-${pin.id}'),
                      leading: completed
                          ? const Icon(Icons.check_circle, color: AtlasColors.accent)
                          : _illustration(pin, index),
                      title: Text(pin.publicTitle),
                      subtitle: Text('${pin.district} · ${pin.section}'
                          '${pin.missable ? ' · VERPASSBAR' : ''}'
                          '${completed ? ' · Entdeckt' : ''}'),
                      onTap: () => showPinDetails(context, state, pin, onMapJump: widget.onMapJump),
                    ),
                    if (guide)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(pin.tipAt(streaming ? AtlasSpoilerLevel.hint : state.mapSpoilerLevel,
                            completed: !streaming && completed)),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Wrap(
                        children: [
                          TextButton.icon(
                            key: ValueKey('jump-${pin.id}'),
                            onPressed: () => widget.onMapJump(pin.id),
                            icon: const Icon(Icons.map_outlined, size: 16),
                            label: const Text('Auf Karte zeigen'),
                          ),
                          if (pin.subtype == 'character')
                            TextButton(
                              onPressed: () => state.setActiveCompanion(pin.id),
                              child: Text(state.activeCompanionId == pin.id ? 'Aktiv' : 'Als Begleitung'),
                            ),
                          if (pin.subtype == 'vehicle')
                            TextButton(
                              onPressed: () => state.setActiveVehicle(pin.id),
                              child: Text(state.activeVehicle?.id == pin.id ? 'Aktiv' : 'Auswählen'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (!streaming && !nowOnly && (selected == 'Tresor-Codes' || selected == null))
            SliverList.list(children: [
              for (final code in matchingCodes)
                CodeTile(code: code, onMapJump: widget.onMapJump),
            ]),
          if (pins.isEmpty && (matchingCodes.isEmpty || streaming || nowOnly ||
              (selected != null && selected != 'Tresor-Codes')))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Text(
                    nowOnly
                        ? 'In diesem Kapitel ist gerade nichts verpassbar offen.'
                        : selected != null && _isFeatured(selected)
                            ? 'Noch keine bestätigten Einträge in dieser Kategorie.'
                            : 'Keine passenden Einträge.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: kFloatingNavClearance + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: const SliverToBoxAdapter(),
          ),
        ],
      ),
    );
  }

  static bool _isFeatured(String section) =>
      atlasFeaturedCategoryKeys.map(atlasCategoryLabel).contains(section);

  Widget _illustration(AtlasPin pin, int index) {
    final painter = switch (pin.subtype) {
      'character' => CharacterPortraitPainter(
        paletteIndex: index, accentHex: '#E8C15E'),
      'vehicle' => VehicleSilhouettePainter(
        kind: pin.reward.contains('Wasser') ? 'boat' : 'sports_car',
        color: AtlasColors.muted),
      _ => null,
    };
    if (painter == null) return Icon(atlasPinCategoryIcon(pin.taxonomyKey));
    return RepaintBoundary(
      child: AtlasArtworkView(
        assetPath: AppConfig.arsenalArtworkAsset(pin.id),
        cacheWidth: 128,
        fallbackBuilder: (_) => CustomPaint(size: const Size(44, 38), painter: painter),
      ),
    );
  }
}

class CodexHero extends StatelessWidget {
  const CodexHero({super.key, this.assets = AppConfig.heroArtworkChain});

  /// Artwork candidates, newest first. A missing file falls through to the
  /// next one and finally to a gradient, so no asset is ever required.
  final List<String> assets;

  static Widget _gradient(BuildContext context) => const DecoratedBox(
        key: ValueKey('hero-fallback'),
        decoration: BoxDecoration(gradient: LinearGradient(
          colors: [AtlasColors.background, AtlasColors.surfaceRaised],
        )),
      );

  Widget _artwork(int index) {
    if (index >= assets.length) return const Builder(builder: _gradient);
    return AtlasArtworkView(
      assetPath: assets[index],
      cacheWidth: 900,
      fallbackBuilder: (_) => _artwork(index + 1),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(child: _artwork(0)),
      const DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AtlasColors.scrim, Colors.transparent, AtlasColors.background],
        )),
      ),
    ],
  );
}
