import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/arsenal_screen.dart';
import 'package:atlas_030/screens/home_launcher_screen.dart';
import 'package:atlas_030/screens/atlas_map_screen.dart';
import 'package:atlas_030/screens/atlas_widgets.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/widgets/launcher_app_icon.dart';
import 'package:atlas_030/widgets/map/atlas_vector_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Fullscreen launcher opens four routes with only a back arrow',
    (tester) async {
      _useHandheldViewport(tester);
      final state = await _loadState();
      await tester.pumpWidget(AtlasApp(state: state));
      expect(
        Provider.of<AtlasState>(
          tester.element(find.byType(AtlasShell)),
          listen: false,
        ),
        same(state),
      );
      expect(state.isLoading, isFalse);
      expect(find.byType(HomeLauncherScreen), findsOneWidget);
      expect(find.text('TAKTIK-DECK'), findsOneWidget);
      expect(find.byType(LauncherAppIcon), findsNWidgets(8));
      expect(tester.getSize(find.byKey(const ValueKey('launcher-icon-map'))),
          const Size.square(64));
      final badge = tester.widget<Container>(
        find.byKey(const ValueKey('launcher-page-badge')),
      );
      final decoration = badge.decoration! as BoxDecoration;
      expect(decoration.color, const Color(0xD9070D1A));
      expect(tester.getTopLeft(find.text('SEITE 1 / 2')).dy, greaterThan(844 * .55));

      for (final (label, heading) in const [
        ('Karte', 'KARTE'),
        ('Codex', 'Codex'),
        ('Fortschritt', 'GEWICHTETER GESAMTFORTSCHRITT'),
        ('Tresor-Codes', 'Tresor-Codes'),
      ]) {
        await tester.tap(find.text(label));
        await _settleRoute(tester);
        if (label == 'Tresor-Codes') {
          expect(find.byKey(const ValueKey('arsenal-8-')), findsOneWidget);
        } else {
          expect(find.text(heading), findsOneWidget);
        }
        expect(find.byIcon(Icons.arrow_back), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(BottomNavigationBar), findsNothing);
        expect(find.byKey(const ValueKey('atlas-tab-0')), findsNothing);
        if (label == 'Codex') {
          for (final category in const [
            'Charaktere',
            'Orte',
            'Fahrzeuge',
            'Ausrüstung',
            'Fraktionen',
            'Geschäfte',
            'Immobilien',
            'Radio',
            'Tresor-Codes',
          ]) {
            expect(find.text(category), findsOneWidget);
          }
        }
        await tester.tap(find.byTooltip('Zum Taktik-Deck'));
        await _settleRoute(tester);
        expect(find.text('SEITE 1 / 2'), findsOneWidget);
      }

      await tester.drag(find.byType(PageView), const Offset(-350, 0));
      await _settleRoute(tester);
      expect(find.text('SEITE 2 / 2'), findsOneWidget);
      expect(find.byType(LauncherAppIcon), findsNWidgets(6));
      for (final label in [
        'Profil',
        'Story-Shield',
        'Bezirke',
        'Über App',
        'Share-Card',
        'Weltpakete',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
    },
  );

  testWidgets('profile edits the companion shown in the launcher HUD',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));
    expect(find.textContaining('Küstenscout Lina'), findsOneWidget);

    await tester.tap(find.byTooltip('Profil & Themen'));
    await _settleRoute(tester);
    final companion = find.widgetWithText(TextField, 'Name der Begleitperson');
    expect(find.descendant(of: find.byType(ListView), matching: companion),
        findsOneWidget);
    await tester.enterText(companion, 'Lotsin Mira');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.byTooltip('Zum Taktik-Deck'));
    await _settleRoute(tester);
    expect(
      find.descendant(
        of: find.byType(HomeLauncherScreen),
        matching: find.textContaining('Lotsin Mira'),
      ),
      findsOneWidget,
    );
    await state.flushPendingSaves();
  });

  testWidgets('Codex companion selection updates the launcher HUD immediately',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Codex'));
    await _settleRoute(tester);
    await tester
        .ensureVisible(find.text('Als Begleiter auf Home wählen').first);
    await tester.tap(find.text('Als Begleiter auf Home wählen').first);
    await tester.pump();

    expect(state.activeCompanionId, 'char_001');
    expect(state.activeCompanionName, 'Lina Brandt');
    await tester.tap(find.byTooltip('Zum Taktik-Deck'));
    await _settleRoute(tester);
    expect(
      find.descendant(
        of: find.byType(HomeLauncherScreen),
        matching: find.textContaining('Lina Brandt'),
      ),
      findsOneWidget,
    );
    await state.flushPendingSaves();
  });

  testWidgets('Codex map action opens the map focused on its linked pin',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Codex'));
    await _settleRoute(tester);
    await tester.tap(find.text('Orte'));
    await _settleRoute(tester);
    final mapAction = find.text('Auf der Karte zeigen').first;
    await tester.ensureVisible(mapAction);
    await tester.tap(mapAction);
    await _settleRoute(tester);

    expect(find.byType(AtlasMapScreen), findsOneWidget);
    expect(state.selectedPin?.id, 'p01');
    await state.flushPendingSaves();
  });

  testWidgets('guide lists five endings and shields locked summaries',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    state.setActiveChapter(1);
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Führer'));
    await _settleRoute(tester);
    final endingsTab = find.text('Story-Enden');
    await tester.ensureVisible(endingsTab);
    await tester.tap(endingsTab);
    await _settleRoute(tester);
    final firstEnding = find.textContaining('Gemeinsamer Kurs');
    expect(firstEnding, findsOneWidget);
    expect(
      find.textContaining('Die Nachbarschaften teilen Karten'),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Spoiler-Schutz ausschalten'));
    await tester.pump();
    expect(
      find.textContaining('Die Nachbarschaften teilen Karten'),
      findsOneWidget,
    );
    final endingsList = tester.widget<ListView>(
      find.ancestor(of: firstEnding, matching: find.byType(ListView)),
    );
    await tester.scrollUntilVisible(
      find.textContaining('Neue Gezeitenkarte'),
      350,
      scrollable: find.descendant(
        of: find.byWidget(endingsList),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.textContaining('Neue Gezeitenkarte'), findsOneWidget);
    await state.flushPendingSaves();
  });

  testWidgets('collectible set counter updates through plus and minus',
      (tester) async {
    _useHandheldViewport(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) => SynchronousFuture<Object?>(null),
    );
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Fortschritt'));
    await _settleRoute(tester);
    expect(find.text('Verpassbares noch offen'), findsOneWidget);
    final setsTab = find.text('Sammelsets');
    await tester.ensureVisible(setsTab);
    await tester.tap(setsTab);
    await _settleRoute(tester);
    expect(find.text('Nordhafen · 0 / 12'), findsOneWidget);
    final northSet = find.widgetWithText(AtlasCard, 'Marken der Nordmole');
    final increase = find.descendant(
      of: northSet,
      matching: find.byTooltip('Sammelstand erhöhen'),
    );
    await tester.ensureVisible(increase);
    await tester.tap(increase);
    await tester.pump();
    expect(state.collectibleCounts['set_nord'], 1);
    expect(find.text('Nordhafen · 1 / 12'), findsOneWidget);
    await tester.tap(find.descendant(
      of: northSet,
      matching: find.byTooltip('Sammelstand verringern'),
    ));
    await tester.pump();
    expect(state.collectibleCounts['set_nord'], 0);
    await state.flushPendingSaves();
  });

  testWidgets(
    'launcher search opens Taktik-Suche with matching results',
    (tester) async {
      _useHandheldViewport(tester);
      final state = await _loadState();
      await tester.pumpWidget(AtlasApp(state: state));

      await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
      await _settleRoute(tester);
      expect(find.text('TAKTIK-SUCHE'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Hafenroller');
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('atlas-search-result-vehicle-v01')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Taktik-Suche stays below the status bar with the keyboard open',
      (tester) async {
    _useHandheldViewport(tester);
    const statusBarHeight = 48.0;
    tester.view.padding = const FakeViewPadding(top: statusBarHeight);
    addTearDown(tester.view.resetPadding);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));

    await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _settleRoute(tester);

    final heading = find.text('TAKTIK-SUCHE');
    expect(tester.getTopLeft(heading).dy, greaterThanOrEqualTo(statusBarHeight));
  });

  testWidgets(
    'Taktik-Suche reveals a hidden location in one tap',
    (tester) async {
      _useHandheldViewport(tester);
      final state = await _loadState();
      state.setActiveChapter(1);
      await tester.pumpWidget(AtlasApp(state: state));

      await tester.tap(find.text('Orte, Codes, Fahrzeuge, Aufträge suchen…'));
      await _settleRoute(tester);
      expect(find.text('TAKTIK-SUCHE'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Fernlaterne');
      await tester.pump(const Duration(milliseconds: 300));
      final pinResult = find.byKey(
        const ValueKey('atlas-search-result-pin-p22'),
      );
      expect(pinResult, findsNothing);
      await tester.tap(find.text('In Kap. 5 anzeigen'));
      await tester.pump();
      expect(state.activeChapter, 5);
      expect(pinResult, findsOneWidget);
    },
  );

  testWidgets('map inspector previews the reward and records a discovery',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));
    await tester.tap(find.text('Karte'));
    await _settleRoute(tester);
    expect(find.text('${state.pins.length} ORTE'), findsOneWidget);
    const pinTitle = 'Laternenpier';
    await tester.enterText(find.byType(TextField), pinTitle);
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await _settleRoute(tester);

    final pin = state.searchResults.singleWhere((pin) => pin.title == pinTitle);
    final paint = tester.getRect(find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is AtlasVectorPainter,
    ));
    await tester.tapAt(paint.topLeft + Offset(pin.x * paint.width, pin.y * paint.height));
    await _settleRoute(tester);
    expect(find.text('Nordhafen'), findsOneWidget);
    expect(find.textContaining(pin.reward), findsOneWidget);
    expect(find.byTooltip('Koordinaten kopieren'), findsOneWidget);
    await tester.tap(find.text('Zur Route'));
    await tester.pump();
    expect(state.routePinIds, [pin.id]);
    await tester.tap(find.text('Als gefunden markieren'));
    await tester.pump();
    expect(state.completedPinIds, contains(pin.id));
    expect(state.explorerProgress.xp, 100);
    expect(state.routePinIds, isEmpty);
    await tester.tap(find.text('Nächstes Unentdecktes'));
    await tester.pump();
    expect(state.selectedPin?.id, isNot(pin.id));
    await state.flushPendingSaves();
  });
  testWidgets('map hides the route cockpit while the keyboard is open',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));
    await tester.tap(find.text('Karte'));
    await _settleRoute(tester);
    expect(find.text('Nächsten abschließen'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _settleRoute(tester);
    expect(find.text('Nächsten abschließen'), findsNothing);

    tester.view.resetViewInsets();
    await _settleRoute(tester);
    expect(find.text('Nächsten abschließen'), findsOneWidget);
  });

  testWidgets('launcher sheets: Bezirke counts, Story-Shield and distinct About',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    state.setActiveChapter(2);
    await tester.pumpWidget(AtlasApp(state: state));
    await tester.drag(find.byType(PageView), const Offset(-350, 0));
    await _settleRoute(tester);

    await tester.tap(find.text('Bezirke'));
    await _settleRoute(tester);
    final northTotal = state.pins
        .where((pin) => pin.district == 'Nordhafen' && pin.chapterMin <= 2)
        .length;
    expect(find.text('0 / $northTotal im Kap. 2 · $northTotal offen'),
        findsOneWidget);
    final south = find.byKey(const ValueKey('district-Südkap'));
    expect(south, findsOneWidget);
    expect(tester.getRect(south).bottom, lessThanOrEqualTo(844));
    await tester.tapAt(const Offset(195, 20));
    await _settleRoute(tester);

    await tester.tap(find.text('Story-Shield'));
    await _settleRoute(tester);
    expect(find.text('Alle Kapitel · Vollständige Karte'), findsOneWidget);
    expect(find.text('In Kap. 5 anzeigen'), findsNothing);
    await tester.tapAt(const Offset(195, 20));
    await _settleRoute(tester);

    await tester.tap(find.text('Über App'));
    await _settleRoute(tester);
    expect(find.byKey(const ValueKey('about-overview')), findsOneWidget);
    expect(find.text('Über ATLAS 030'), findsOneWidget);
    expect(find.textContaining(AppConfig.appVersion), findsOneWidget);
    expect(find.text('185-Hz-Vektor-Engine'), findsOneWidget);
    expect(
      find.textContaining('${state.pins.length} Orte · ${state.characters.length} Charaktere'),
      findsOneWidget,
    );
    expect(find.textContaining('Impressum und Kontakt'), findsNothing);
    await tester.tap(find.text('Schließen'));
    await _settleRoute(tester);

    await tester.drag(find.byType(PageView), const Offset(350, 0));
    await _settleRoute(tester);
    await tester.tap(find.text('Impressum'));
    await _settleRoute(tester);
    expect(find.textContaining('Impressum und Kontakt'), findsOneWidget);
    expect(find.byKey(const ValueKey('about-overview')), findsNothing);
  });

  testWidgets('Codex subtitle, stat bars and locked map actions',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    state.setActiveChapter(1);
    var section = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider<AtlasState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => ArsenalScreen(
                section: section,
                targetId: section == 1 ? 'p07' : null,
                onSectionChanged: (next) => update(() => section = next),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('ATLAS 030 / CHARAKTERE'), findsOneWidget);
    await tester.tap(find.text('Fraktionen'));
    await tester.pump();
    expect(find.text('ATLAS 030 / FRAKTIONEN'), findsOneWidget);
    await tester.tap(find.text('Tresor-Codes'));
    await tester.pump();
    expect(find.text('ATLAS 030 / TRESOR-CODES'), findsOneWidget);

    await tester.tap(find.text('Fahrzeuge'));
    await tester.pump();
    final track = tester.widget<Container>(
      find.byKey(const ValueKey('codex-stat-track')).first,
    );
    expect(track.color, const Color(0xFF1E293B));
    final fill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('codex-stat-fill')).first,
    );
    expect((fill.decoration as BoxDecoration).gradient!.colors,
        const [Color(0xFF38BDF8), Color(0xFF22D3EE)]);

    await tester.tap(find.text('Orte'));
    await tester.pump();
    expect(find.text('Ab Kapitel 2'), findsWidgets);
    final locked = find.widgetWithText(AtlasCard, state.pins
        .singleWhere((pin) => pin.id == 'p07').title);
    expect(
      find.descendant(of: locked, matching: find.text('Auf der Karte zeigen')),
      findsNothing,
    );
  });

  testWidgets('guide tabs fit on a 360 px screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));
    await tester.tap(find.text('Führer'));
    await _settleRoute(tester);
    for (final label in ['Geheimnisse', 'Bezirks-Guides', 'Story-Enden']) {
      final rect = tester.getRect(find.text(label));
      expect(rect.left, greaterThanOrEqualTo(0), reason: label);
      expect(rect.right, lessThanOrEqualTo(360), reason: label);
    }
  });

  testWidgets('progress overview has no stray divider and chapter flag is padded',
      (tester) async {
    _useHandheldViewport(tester);
    final state = await _loadState();
    await tester.pumpWidget(AtlasApp(state: state));
    await tester.tap(find.text('Fortschritt'));
    await _settleRoute(tester);
    final warning = find.byKey(const ValueKey('missable-warning'));
    expect(warning, findsOneWidget);
    expect(find.descendant(of: warning, matching: find.byType(Divider)),
        findsNothing);
    expect(tester.getRect(find.text('Übersicht')).left, greaterThanOrEqualTo(8));

    final chaptersTab = find.text('Story-Kapitel');
    await tester.ensureVisible(chaptersTab);
    await _settleRoute(tester);
    await tester.tap(chaptersTab);
    await _settleRoute(tester);
    final tile = find.byKey(const ValueKey('chapter-tile-5'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('chapter-tile-1')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();
    expect(tester.widget<ListTile>(tile).contentPadding,
        const EdgeInsets.only(right: 12));
    final flag = tester.getRect(
      find.descendant(of: tile, matching: find.byIcon(Icons.flag_outlined)),
    );
    expect(flag.right, lessThanOrEqualTo(tester.getRect(tile).right - 12));
  });
}

Future<AtlasState> _loadState() async {
  SharedPreferences.setMockInitialValues({
    'atlas_onboarding_completed': true,
    AppConfig.movingScenesPreferenceKey: false,
    // These suites exercise the legacy Standard-Atlas world.
    AppConfig.activePackPreferenceKey: AppConfig.builtinPackId,
  });
  final state = AtlasState(
    repository: AtlasRepository(
      // Cached asset futures can belong to a previous test's fake async zone.
      loadAsset: (path) => rootBundle.loadString(path, cache: false),
    ),
  );
  await state.load();
  expect(state.error, isNull);
  return state;
}

Future<void> _settleRoute(WidgetTester tester) async {
  // The selected map pin pulses indefinitely, so not all frames settle.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

void _useHandheldViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
