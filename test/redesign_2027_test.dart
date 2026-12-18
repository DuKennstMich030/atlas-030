import 'dart:convert';
import 'dart:io';

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/companion_data.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/providers/streamer_mode_provider.dart';
import 'package:atlas_030/screens/atlas_map_screen.dart';
import 'package:atlas_030/screens/codex_screen.dart';
import 'package:atlas_030/screens/profile_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/services/map_image_store.dart';
import 'package:atlas_030/theme/atlas_theme.dart';
import 'package:atlas_030/widgets/creator/share_card_canvas.dart';
import 'package:atlas_030/widgets/creator/share_card_sheet.dart';
import 'package:atlas_030/widgets/creator/streamer_crop_overlay.dart';
import 'package:atlas_030/widgets/creator/streamer_hud_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

late String _worldPackJson;

Future<AtlasState> _load() async {
  final state = AtlasState(
    repository: AtlasRepository(loadAsset: (_) async => _worldPackJson),
    mapImages: MapImageStore.memory(),
  );
  await state.load();
  expect(state.error, isNull);
  return state;
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _mount(WidgetTester tester, AtlasState state,
    {StreamerModeProvider? streamer, Size size = const Size(360, 780)}) async {
  _setViewport(tester, size);
  await tester.pumpWidget(AtlasApp(state: state, streamerMode: streamer));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pump();
  // A Codex jump opens the pin sheet in a post-frame callback.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 550));
  await tester.pump();
  expect(tester.takeException(), isNull);
}

Finder _listIn(Finder screen) => find.descendant(
      of: screen,
      matching: find.byType(ListView),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _worldPackJson = await rootBundle.loadString(AppConfig.bundledWorldPackAssets.single);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConfig.onboardingCompletedKey: true,
      AppConfig.movingScenesPreferenceKey: false,
    });
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  test('the default world retains the complete ordered pin projection', () async {
    final state = await _load();
    addTearDown(state.dispose);
    final projection = state.pins.map((p) => '${p.id}:${p.x}:${p.y}').join('|');
    expect(state.pins, hasLength(112));
    expect(fnv1a32(projection), 0xa63a3018);
    expect(state.codes, hasLength(59));
    expect(state.sections.toSet(), containsAll([
      'Charaktere', 'Fahrzeuge', 'Waffen', 'Wildtiere', 'Geheimnisse', 'Radio',
    ]));
    expect(state.sections, isNot(contains('Fremde & Freaks')));
    expect(state.searchCatalog('Charaktere Lucia').visibleEntries, isNotEmpty);
    expect(state.searchCatalog('Waffen Kalinga').visibleEntries, isNotEmpty);
    expect(state.searchCatalog('031462').visibleEntries, isEmpty);
  });

  test('no retired prototype text ships in app or data', () {
    final retired = RegExp(
      'Küstenwelt|Lina Brandt|Wegkompass|Krämerhof|Bei Ebbe|Nordkai-Rundruf|Felskrabbe',
      caseSensitive: false,
    );
    for (final folder in ['lib', 'assets/data']) {
      for (final file in Directory(folder).listSync(recursive: true).whereType<File>()) {
        expect(retired.hasMatch(file.readAsStringSync()), isFalse, reason: file.path);
      }
    }
  });

  test('shield masks labelled credentials and rotating pools, not prose', () {
    const text = 'Code: 80085 (Code 80085) Safe 031462 Tür 010317 Garage: 92665';
    expect(atlasMaskSecretCodes(text),
        'Code: ••••• (Code •••••) Safe •••••• Tür •••••• Garage: •••••');
    expect(atlasMaskSecretCodes('3652, 1641, 2155 oder 0541; 1886 oder 1887'),
        '••••, ••••, •••• oder ••••; •••• oder ••••');
    expect(atlasMaskSecretCodes("Laptop: Alpha 42; Laptop ('Muffins Queen15')"),
        isNot(anyOf(contains('Alpha'), contains('Queen'))));
    const prose = 'Kapitel: 1234 am 01.04.2027 um 02:00 Uhr. Preis: 2.286 \$';
    expect(atlasMaskSecretCodes(prose), prose);
  });

  testWidgets('all tabs fit at 360 px and the hero tolerates a missing asset',
      (tester) async {
    final state = await _load();
    await _mount(tester, state);
    for (final tab in ['CODEX', 'CHECKLISTE', 'STUDIO', 'ATLAS']) {
      await _tap(tester, find.text(tab));
      final label = tester.widget<Text>(find.text(tab));
      expect(label.softWrap, isFalse);
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
    }
    await tester.pumpWidget(const MaterialApp(
      home: CodexHero(assets: ['assets/images/heroes/missing.jpg']),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('hero-fallback')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Studio retains current sections without prototype controls',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.activeCompanionNamePreferenceKey, 'Küstenscout Lina');
    final state = await _load();
    await _mount(tester, state, size: const Size(360, 2000));
    await _tap(tester, find.text('STUDIO'));

    final studio = find.byType(ProfileScreen);
    Finder studioText(Finder text) => find.descendant(of: studio, matching: text);
    for (final label in [
      'Name der Begleitperson', 'Küstenscout Lina', 'DEIN EMBLEM', 'DEIN EMBLEN',
      'Kompass', 'Leuchtfeuer', 'Welle', 'Sternkarte', 'WELTTHEMA', 'Abendrot',
      'Neonnacht', 'Lagune', 'Gewitter', 'WETTEREFFEKT', 'Glühwürmchen',
      'Neon-Staub', 'Parallax',
    ]) {
      expect(studioText(find.textContaining(label)), findsNothing, reason: label);
    }
    for (final label in [
      'Spielername', '9:16-Hilfslinien im Streamer-Modus', 'Weltpakete',
      'Willkommen & Hinweise', 'Sitzungstimer', 'Impressum, Datenschutz & DMCA',
      'Meine Notizen', 'Gespeicherte Codes', 'STORY-SHIELD', 'DATENSICHERUNG',
      AppConfig.creator, 'Linktree',
    ]) {
      expect(studioText(find.text(label)), findsOneWidget, reason: label);
    }
  });

  testWidgets('Codex and Studio clear the navbar and Studio avoids the keyboard',
      (tester) async {
    const bottomInset = 24.0;
    tester.view.padding = const FakeViewPadding(bottom: bottomInset);
    addTearDown(tester.view.resetPadding);
    final state = await _load();
    await _mount(tester, state);
    await _tap(tester, find.text('CODEX'));
    final codex = find.descendant(
      of: find.byType(CodexScreen),
      matching: find.byType(CustomScrollView),
    );
    final nav = find.ancestor(
      of: find.widgetWithText(InkWell, 'CODEX'),
      matching: find.byWidgetPredicate(
        (widget) => widget is Container && widget.constraints?.maxHeight == 66,
      ),
    );
    final navRect = tester.getRect(nav);
    expect(navRect.height, 66);
    expect(navRect.bottom, 780 - bottomInset - 10);
    expect(tester.getRect(codex).bottom, 780);
    final codexClearance = tester.widget<CustomScrollView>(codex).slivers.last;
    expect(codexClearance, isA<SliverPadding>());
    final codexPadding = (codexClearance as SliverPadding).padding;

    await _tap(tester, find.text('STUDIO'));
    final studio = _listIn(find.byType(ProfileScreen));
    expect(tester.getRect(studio).bottom, 780);
    final studioPadding = tester.widget<ListView>(studio).padding!;
    for (final padding in [codexPadding, studioPadding]) {
      final bottom = padding.resolve(TextDirection.ltr).bottom;
      expect(bottom, kFloatingNavClearance + bottomInset);
      expect(bottom - bottomInset, greaterThanOrEqualTo(104));
    }

    final notes = find.widgetWithText(TextField, 'Meine Notizen');
    await _tap(tester, notes);
    tester.view.padding = const FakeViewPadding();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(tester.getRect(studio).bottom, 780 - 320);
    expect(notes.hitTestable(), findsOneWidget);
    final name = find.widgetWithText(TextField, 'Spielername');
    await tester.scrollUntilVisible(
      name,
      100,
      scrollable: find.descendant(
        of: studio,
        matching: find.byType(Scrollable),
      ).first,
    );
    await _tap(tester, name);
    final editor = find.descendant(of: name, matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(editor).focusNode.hasFocus, isTrue);
  });

  testWidgets('Wildlife subtitles keep unique metadata in order',
      (tester) async {
    final state = await _load();
    await _mount(tester, state);
    await _tap(tester, find.text('CHECKLISTE'));
    await _tap(tester, find.text('Tierwelt'));
    final alligator = find.widgetWithText(CheckboxListTile, 'Alligator (Tierwelt)');
    expect(find.descendant(
      of: alligator,
      matching: find.text('Grassrivers · Tierwelt · Fauna-Eintrag'),
    ), findsOneWidget);

    final result = await state.importWorldPackJson(jsonEncode({
      'schemaVersion': 'world_pack_v1',
      'packId': 'wildlife_test',
      'title': 'Testwelt',
      'author': 'Test',
      'version': '1',
      'districts': ['Nordufer'],
      'pins': [
        {
          'id': 'wl_otter',
          'title': 'Fischotter',
          'district': 'Nordufer',
          'category': 'collectible',
          'x': .2,
          'y': .4,
          'reward': 'Tierwelt ·   NORDUFER ·  · tierwelt · Fauna-Eintrag',
        },
      ],
    }));
    expect(result.isValid, isTrue);
    expect(await state.switchWorldPack('wildlife_test'), isTrue);
    await tester.pump();
    await _tap(tester, find.text('Tierwelt'));
    final otter = find.widgetWithText(CheckboxListTile, 'Fischotter');
    expect(find.descendant(
      of: otter,
      matching: find.text('Nordufer · Tierwelt · Fauna-Eintrag'),
    ), findsOneWidget);
  });

  testWidgets('pin discovery stays single-line at 360 px and 1.3x text scale',
      (tester) async {
    final state = await _load();
    addTearDown(state.dispose);
    final pin = state.pins.singleWhere((pin) => pin.id == 'wl_alligator');
    _setViewport(tester, const Size(360, 780));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(MaterialApp(theme: AtlasTheme.dark, home: const Scaffold()));
      showPinDetails(tester.element(find.byType(Scaffold)), state, pin);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final label = find.text('Entdeckt');
      expect(MediaQuery.textScalerOf(tester.element(label)).scale(10), 13);
      for (final discovered in [false, true]) {
        final text = tester.widget<Text>(label);
        expect(text.maxLines, 1);
        expect(text.softWrap, isFalse);
        expect(text.overflow, TextOverflow.ellipsis);
        final semanticLabel = discovered
            ? 'Entdeckt – tippen zum Aufheben'
            : 'Als entdeckt markieren';
        expect(find.bySemanticsLabel(semanticLabel), findsOneWidget);
        final toggle = tester.widgetList<Semantics>(
          find.ancestor(of: label, matching: find.byType(Semantics)),
        ).firstWhere((widget) => widget.properties.label == semanticLabel);
        expect(toggle.properties.button, isTrue);
        expect(toggle.properties.toggled, discovered);
        expect(tester.takeException(), isNull);
        await _tap(tester, label);
        expect(state.completedPinIds.contains(pin.id), !discovered);
      }
      await state.flushPendingSaves();
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Codex jump clears filters, selects the pin and syncs a solved safe',
      (tester) async {
    final state = await _load();
    final pin = state.pins.singleWhere((p) => p.id == 'sf_black_eagle_warehouse');
    await _mount(tester, state);
    final map = find.byType(AtlasMapScreen);
    final codex = find.byType(CodexScreen);
    final safes = find.text('Tresore');
    await tester.dragUntilVisible(safes, _listIn(map), const Offset(-150, 0));
    await _tap(tester, safes);
    expect(state.section, 'Tresore');
    state.setQuery('nicht vorhanden');
    state.setMissableOnly(true);
    state.setDistrictFilter(state.availableDistricts.first);
    await _tap(tester, find.text('CODEX'));
    await tester.dragUntilVisible(safes, _listIn(codex), const Offset(-150, 0));
    await _tap(tester, safes);
    await _tap(tester, find.byKey(ValueKey('jump-${pin.id}')));
    expect(find.byType(AtlasMapScreen), findsOneWidget);
    expect(state.selectedPin, pin);
    expect(state.section, isNull);
    expect(state.districtFilter, isNull);
    expect(state.missableOnly, isFalse);
    expect(state.query, isEmpty);
    expect(state.visiblePins, contains(pin));
    expect(find.textContaining('031462'), findsNothing);
    await _tap(tester, find.text('Tresor knacken'));
    final field = find.byKey(const ValueKey('safe-input'));
    await tester.enterText(field, '000000');
    await _tap(tester, find.text('Öffnen'));
    expect(state.completedPinIds, isEmpty);
    await tester.enterText(field, '031462');
    await _tap(tester, find.text('Öffnen'));
    expect(state.completedPinIds, {pin.id});
    expect(find.text('Geknackt'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await _tap(tester, find.byTooltip('Schließen'));
    await _tap(tester, find.text('CODEX'));
    expect(find.textContaining('· Entdeckt'), findsOneWidget);
    await _tap(tester, find.text('CHECKLISTE'));
    expect(find.text('1 von ${state.pins.length} Orten'), findsOneWidget);
    await state.flushPendingSaves();
  });

  testWidgets('clean recording hides private fields, controls and share footer',
      (tester) async {
    final state = await _load();
    final streamer = StreamerModeProvider();
    await streamer.toggleNineSixteenGuides();
    await _mount(tester, state, streamer: streamer);
    await _tap(tester, find.byKey(StreamerHudToggleButton.toggleKey));
    expect(find.byKey(StreamerCropOverlay.overlayKey), findsOneWidget);
    expect(find.byKey(const ValueKey('atlas-map-search')), findsNothing);
    expect(find.text('STUDIO'), findsNothing);
    await _tap(tester, find.byKey(StreamerHudToggleButton.toggleKey));
    expect(find.byKey(StreamerCropOverlay.overlayKey), findsNothing);
    ScaffoldMessenger.of(tester.element(find.byType(AtlasShell)))
        .clearSnackBars();
    await tester.pump();
    await _tap(tester, find.text('STUDIO'));
    await streamer.toggleStreamerMode();
    await tester.pump();
    expect(find.text('ATLAS AGENT'), findsOneWidget);
    final studioList = _listIn(find.byType(ProfileScreen));
    final backupNotice = find.byKey(const ValueKey('profile-backup-hidden'));
    await tester.dragUntilVisible(backupNotice, studioList, const Offset(0, -200));
    expect(backupNotice, findsOneWidget);
    expect(find.text('JSON kopieren'), findsNothing);
    final legal = find.text('Impressum, Datenschutz & DMCA');
    await tester.dragUntilVisible(legal, studioList, const Offset(0, 200));
    await _tap(tester, legal);
    expect(find.text('IMPRESSUM'), findsOneWidget);
    expect(find.textContaining(AppConfig.legalContactEmail), findsNothing);
    expect(find.textContaining('Schema'), findsNothing);
    await _tap(tester, find.text('Schließen'));
    await _tap(tester, find.text('CHECKLISTE'));
    await _tap(tester, find.byKey(const ValueKey('progress-share-card')));
    expect(find.byType(ShareCardGeneratorSheet), findsOneWidget);
    expect(find.byType(ShareCardCanvas), findsOneWidget);
    expect(find.text(AppConfig.creator), findsNothing);
  });

  test('notes and empty selectors follow pack changes and JSON backups', () async {
    final state = await _load();
    addTearDown(state.dispose);
    final id = state.activePackId;
    expect(await state.saveNotes('Notiz'), isTrue);
    final backup = await state.exportBackup();
    await state.saveNotes('');
    await state.importBackup(backup);
    expect(state.notes, 'Notiz');
    final result = await state.importWorldPackJson(jsonEncode({
      'schemaVersion': 'world_pack_v1', 'packId': 'mini', 'title': 'Mini',
      'author': 'Test', 'version': '1', 'districts': ['A'],
      'pins': [{'id': 'p', 'title': 'P', 'district': 'A', 'category': 'shop',
        'x': .1, 'y': .5}],
    }));
    expect(result.isValid, isTrue);
    await state.switchWorldPack('mini');
    expect(state.sections, [
      'Verdeckte Operationen', 'Zufällige Ereignisse', 'Sammelkarten', 'Läden & Immobilien',
    ]);
    expect(state.mapSafehouses, isEmpty);
    expect(state.mapVehicles, isEmpty);
    expect(state.notes, isEmpty);
    await state.switchWorldPack(id);
    expect(state.notes, 'Notiz');
  });
}
