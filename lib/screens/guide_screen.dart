import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../theme/atlas_theme.dart';
import '../widgets/common/atlas_district_banner.dart';
import 'atlas_widgets.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key, this.onBackDeck, this.onMapJump});

  final VoidCallback? onBackDeck;
  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: onBackDeck == null
              ? null
              : IconButton(
                  tooltip: 'Zum Taktik-Deck',
                  onPressed: onBackDeck,
                  icon: const Icon(Icons.arrow_back),
                ),
          title: const Text('Taktischer Führer'),
          actions: [
            IconButton(
              tooltip: state.spoilerShieldEnabled
                  ? 'Spoiler-Schutz ausschalten'
                  : 'Spoiler-Schutz einschalten',
              onPressed: () => state.setSpoilerShieldEnabled(
                !state.spoilerShieldEnabled,
              ),
              icon: Icon(state.spoilerShieldEnabled
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
            ),
          ],
          bottom: const TabBar(
            tabAlignment: TabAlignment.fill,
            labelPadding: EdgeInsets.symmetric(horizontal: 6),
            labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            unselectedLabelStyle: TextStyle(fontSize: 13),
            tabs: [
              _GuideTab('Geheimnisse'),
              _GuideTab('Bezirks-Guides'),
              _GuideTab('Story-Enden'),
            ],
          ),
        ),
        body: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : state.error != null
                ? Center(
                    child: AtlasCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Der Führer konnte nicht geladen werden.'),
                          TextButton(
                            onPressed: state.load,
                            child: const Text('Erneut versuchen'),
                          ),
                        ],
                      ),
                    ),
                  )
                : TabBarView(
                    children: [
                      _SecretsTab(onMapJump: onMapJump),
                      _DistrictGuidesTab(onMapJump: onMapJump),
                      const _EndingsTab(),
                    ],
                  ),
      ),
    );
  }
}

class _GuideTab extends StatelessWidget {
  const _GuideTab(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Tab(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, softWrap: false),
        ),
      );
}

class _SecretsTab extends StatelessWidget {
  const _SecretsTab({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final secret in state.guide.secrets)
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AtlasCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(secret.title,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('${secret.district} · ${secret.timeWindow}',
                        style: const TextStyle(
                            color: AtlasColors.accent, fontSize: 12)),
                    const SizedBox(height: 8),
                    Text(
                      state.spoilerShieldEnabled &&
                              secret.chapterMin > state.activeChapter
                          ? 'Hinweis verborgen · Ab Kapitel ${secret.chapterMin}'
                          : secret.walkthrough,
                    ),
                    if (secret.missable)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('Verpassbar',
                            style: TextStyle(color: Color(0xFFFFB36B))),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => onMapJump?.call(secret.linkedPinId),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Auf der Karte zeigen'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DistrictGuidesTab extends StatelessWidget {
  const _DistrictGuidesTab({required this.onMapJump});

  final ValueChanged<String>? onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final guide in state.guide.districtGuides)
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AtlasCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AtlasDistrictBanner(
                      key: ValueKey('district-banner-${guide.district}'),
                      district: guide.district,
                    ),
                    const SizedBox(height: 10),
                    Text(guide.district,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(guide.tagline),
                    const SizedBox(height: 8),
                    Text('Markante Orte: ${guide.highlights.join(' · ')}'),
                    const SizedBox(height: 6),
                    Text('Taktischer Hinweis: ${guide.tacticalTip}'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => onMapJump?.call(guide.linkedPinId),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Auf der Karte zeigen'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EndingsTab extends StatelessWidget {
  const _EndingsTab();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final ending in state.guide.storyEndings)
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AtlasCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${ending.code} · ${ending.title}',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text('Freischaltung: ${ending.unlockCondition}'),
                    const SizedBox(height: 8),
                    Text(
                      state.spoilerShieldEnabled &&
                              ending.spoilerLevel > state.activeChapter
                          ? 'Zusammenfassung verborgen · Ab Kapitel ${ending.spoilerLevel}'
                          : ending.summary,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
