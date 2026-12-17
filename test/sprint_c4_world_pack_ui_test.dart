import 'dart:convert';

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/companion_data.dart';
import 'package:atlas_030/core/companion/world_pack/world_pack_validator.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/providers/streamer_mode_provider.dart';
import 'package:atlas_030/screens/atlas_map_screen.dart';
import 'package:atlas_030/screens/home_launcher_screen.dart';
import 'package:atlas_030/screens/world_pack_manager_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/services/map_image_store.dart';
import 'package:atlas_030/services/platform_bridge_service.dart';
import 'package:atlas_030/theme/atlas_theme.dart';
import 'package:atlas_030/widgets/common/atlas_artwork_view.dart';
import 'package:atlas_030/widgets/onboarding/atlas_onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = 'lagoon_030';
const _importLabel = 'JSON-Weltpaket importieren';
const _pin = {
  'id': 'p01',
  'title': 'Lagunensteg',
  'district': 'Lagunen-Insel',
  'category': 'landmark',
  'x': 0.35,
  'y': 0.62,
};

String _pack({List<Object> pins = const [_pin]}) => jsonEncode({
      'schemaVersion': 'world_pack_v1',
      'packId': _id,
      'title': 'Lagunen-Insel',
      'author': 'DuKennstMich030',
      'version': '1.2',
      'districts': ['Lagunen-Insel', 'Südkap'],
      'pins': pins,
      'safeCodes': [
        {'id': 'c01', 'title': 'Lagunenfach', 'district': 'Lagunen-Insel', 'code': '030'},
      ],
    });

Future<AtlasState> _load() async {
  final state = AtlasState(
    mapImages: MapImageStore.memory(),
    repository: AtlasRepository(
      loadAsset: (path) => rootBundle.loadString(path, cache: false),
    ),
  );
  await state.load();
  expect(state.error, isNull);
  return state;
}

void _handheld(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

Future<void> _dismissNotice(WidgetTester tester) async {
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
      .removeCurrentSnackBar();
  await tester.pump();
}

void _mockMissingPicker(WidgetTester tester) {
  // Engine replies to unmocked channels are not driven by pump().
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    PlatformBridgeService.defaultChannel,
    (_) async => throw MissingPluginException(),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'atlas_onboarding_completed': true,
      AppConfig.movingScenesPreferenceKey: false,
      AppConfig.activePackPreferenceKey: AppConfig.builtinPackId,
    });
  });

  testWidgets('Leonida starts as default with GTA map focus, shield and filters',
      (tester) async {
    _handheld(tester);
    SharedPreferences.setMockInitialValues({
      'atlas_onboarding_completed': true,
      AppConfig.movingScenesPreferenceKey: false,
    });
    final state = await _load();
    addTearDown(state.dispose);
    expect(state.activePackId, AppConfig.defaultWorldPackId);
    expect(state.availableDistricts, [
      'Ambrosia', 'Grassrivers', 'Leonida Keys',
      'Mount Kalaga', 'Port Gellhorn', 'Vice City',
    ]);
    for (final name in ['Lucia', 'Declasse', 'Kalinga', 'Final Chapter', 'Vault', 'Alligator']) {
      state.setQuery(name);
      expect(state.allSearchResults.where((entry) => entry.kind == 'pin'),
          isNotEmpty, reason: name);
    }
    state.setQuery('Hafenroller');
    expect(state.allSearchResults, isEmpty);
    state.setQuery('');
    expect(state.mapVehicles.map((vehicle) => vehicle.name),
        contains('Declasse Tulip'));
    expect(state.mapVehicles.every((vehicle) => vehicle.topSpeedKmh == 0),
        isTrue);
    state.setActiveVehicle('vh_declasse_tulip');
    expect(state.activeVehicle?.name, 'Declasse Tulip');
    expect(state.mapSafehouses.map((house) => house.id),
        contains('sf_iaa_black_site'));
    state.setActiveSafehouse('sf_iaa_black_site');
    expect(state.activeSafehouse?.district, 'Mount Kalaga');
    state.setActiveVehicle(null);
    state.setActiveSafehouse(null);
    const id = 'sf_laperle_garage_vanessa';
    final pin = state.pins.singleWhere((pin) => pin.id == id);
    state.focusPin(id);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        theme: AtlasTheme.dark,
        home: const AtlasMapScreen(isActive: true, targetPinId: id),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('map-focus-label')),
        matching: find.text(pin.title),
      ),
      findsOneWidget,
    );

    await _tap(tester, find.byType(InteractiveViewer));
    expect(find.text('VERPASSBAR · Kap. 3'), findsOneWidget);
    expect(find.textContaining('92665'), findsNothing);
    expect(find.textContaining('Garage: •••••'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('pin-reveal-spoiler')));
    expect(state.mapSpoilerLevel, AtlasSpoilerLevel.exact);
    expect(find.text('SAFE-CODE  92665'), findsOneWidget);
    await _tap(tester, find.byTooltip('Schließen'));

    await _tap(tester, find.byKey(const ValueKey('map-spoiler-toggle')));
    expect(state.mapSpoilerLevel, AtlasSpoilerLevel.searchCircle);
    await state.flushPendingSaves();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(AppConfig.mapSpoilerLevelPreferenceKey), 0);

    await _tap(tester, find.byTooltip('Karte filtern'));
    await _tap(tester, find.byKey(const ValueKey('filter-only-safe')));
    expect(state.categoryFilter, 'safe');
    expect(state.searchResults, isNotEmpty);
    expect(state.searchResults.every((pin) => pin.category == 'safe'), isTrue);
    await _tap(
      tester,
      find.descendant(
        of: find.byKey(const ValueKey('filter-category-stash')),
        matching: find.byType(FilterChip),
      ),
    );
    expect(state.isCategoryVisible('stash'), isTrue);
    await _tap(tester, find.byKey(const ValueKey('filter-missable')));
    expect(state.missableOnly, isTrue);
    expect(state.searchResults.map((pin) => pin.id), [id]);
    await _tap(tester, find.text('Zurücksetzen'));
    expect(state.hiddenCategories, isEmpty);
    expect(state.missableOnly, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('welcome persists once and can be reviewed from settings', (tester) async {
    _handheld(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('atlas_onboarding_completed', false);
    final state = await _load();
    await tester.pumpWidget(AtlasApp(state: state));
    expect(find.byType(AtlasOnboardingScreen), findsOneWidget);
    expect(find.textContaining('inoffizielle Begleit-App'), findsOneWidget);
    expect(find.byType(HomeLauncherScreen), findsNothing);
    await _tap(tester, find.text('Verstanden & ATLAS 030 starten'));
    expect(prefs.getBool('atlas_onboarding_completed'), isTrue);
    expect(find.byType(HomeLauncherScreen), findsOneWidget);
    await state.flushPendingSaves();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(AtlasApp(state: await _load()));
    expect(find.byType(AtlasOnboardingScreen), findsNothing);
    await _tap(tester, find.byTooltip('Einstellungen'));
    final review = find.text('Willkommen & Hinweise');
    await tester.scrollUntilVisible(
      review,
      200,
      scrollable: find.ancestor(
        of: find.text('EINSTELLUNGEN'),
        matching: find.byType(Scrollable),
      ),
    );
    await _tap(tester, review);
    expect(find.byType(AtlasOnboardingScreen), findsOneWidget);
    await _tap(tester, find.text('Zurück'));
    expect(find.byType(HomeLauncherScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manager validates pasted JSON, switches, exports and deletes', (tester) async {
    _handheld(tester);
    _mockMissingPicker(tester);
    var clipboard = _pack();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return {'text': clipboard};
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final state = await _load();
    addTearDown(state.dispose);
    state.togglePinCompleted('p01');
    state.addRoutePin('p02');
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(theme: AtlasTheme.dark, home: const WorldPackManagerScreen()),
    ));
    expect(find.byKey(const ValueKey('builtin_atlas_030')), findsOneWidget);
    expect(find.text('Standard-Atlas'), findsOneWidget);
    final bundled = find.byKey(const ValueKey(AppConfig.defaultWorldPackId));
    expect(
      find.descendant(of: bundled, matching: find.text('Mitgeliefert')),
      findsOneWidget,
    );
    expect(find.text('Löschen'), findsNothing);
    expect(await state.deleteWorldPack(AppConfig.defaultWorldPackId), isFalse);
    expect(await state.deleteWorldPack(AppConfig.builtinPackId), isFalse);
    const validator = WorldPackValidator();
    expect(validator.validate(state.exportWorldPackJson(AppConfig.builtinPackId)).isValid, isTrue);

    await _tap(tester, find.text(_importLabel));
    await _tap(tester, find.text('JSON-Datei wählen'));
    expect(find.textContaining('Nutze die Zwischenablage'), findsOneWidget);
    final field = find.byType(TextField);
    await tester.enterText(field, '{');
    await _tap(tester, find.text('Importieren'));
    expect(find.textContaining('ungültiges JSON'), findsOneWidget);
    final outside = {..._pin, 'id': 'p02', 'x': 1.01};
    await tester.enterText(field, _pack(pins: [outside]));
    await _tap(tester, find.text('Importieren'));
    expect(find.textContaining('keinen gültigen Ort'), findsOneWidget);
    expect(find.textContaining('Übersprungene Orte: 1'), findsOneWidget);
    expect(state.installedWorldPacks, hasLength(2));

    clipboard = _pack(pins: [_pin, outside]);
    await _tap(tester, find.text('Aus Zwischenablage einfügen'));
    await _tap(tester, find.text('Importieren'));
    expect(find.textContaining('Übersprungene Orte: 1'), findsOneWidget);
    await _dismissNotice(tester);
    await tester.scrollUntilVisible(
      find.text('Lagunen-Insel'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Lagunen-Insel'), findsOneWidget);
    Finder activate(String id) => find.descendant(
          of: find.byKey(ValueKey(id)),
          matching: find.text('Aktivieren'),
        );
    await _tap(tester, activate(_id));
    expect(state.activePackId, _id);
    expect(state.completedPinIds, isEmpty);
    expect(state.routePinIds, isEmpty);
    expect(state.pins.single.title, 'Lagunensteg');
    expect(state.availableDistricts, ['Lagunen-Insel', 'Südkap']);
    expect(state.codes.single.code, '030');
    expect(state.dailyHuntState.tasks.first.id, startsWith('$_id::'));
    state.setQuery('Lagunenfach');
    expect(state.allSearchResults.single.kind, 'code');
    state.togglePinCompleted('p01');
    await _tap(tester, activate(AppConfig.builtinPackId));
    expect(state.activePackId, AppConfig.builtinPackId);
    expect(state.query, isEmpty);
    expect(state.completedPinIds, {'p01'});
    expect(state.routePinIds, ['p02']);
    expect(state.pins.first.title, 'Laternenpier');
    state.togglePinCompleted('p01');
    await _tap(tester, activate(_id));
    expect(state.completedPinIds, {'p01'});

    // The active pack moves to the top of the list.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pump();
    final custom = find.byKey(const ValueKey(_id));
    await _tap(tester, find.descendant(of: custom, matching: find.text('Exportieren')));
    expect(clipboard, contains('\n  "checksum":'));
    expect(validator.validate(clipboard).isValid, isTrue);
    final data = jsonDecode(clipboard) as Map<String, Object?>;
    final checksum = data.remove('checksum');
    expect(data['packId'], _id);
    expect(checksum, fnv1a32(jsonEncode(data)).toRadixString(16).padLeft(8, '0'));
    await _dismissNotice(tester);
    await _tap(tester, find.text('Löschen'));
    expect(state.activePackId, _id);
    await _tap(tester, find.widgetWithText(FilledButton, 'Löschen'));
    // Deleting the active pack falls back to the bundled default world.
    expect(state.activePackId, AppConfig.defaultWorldPackId);
    expect(state.completedPinIds, isEmpty);
    expect(custom, findsNothing);
    await state.flushPendingSaves();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('atlas_pack_progress__$_id'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map picker handles missing plugins, size limits and streaming', (tester) async {
    _handheld(tester);
    _mockMissingPicker(tester);
    final state = await _load();
    await state.importWorldPackJson(_pack());
    final streamer = StreamerModeProvider();
    await tester.pumpWidget(AtlasApp(state: state, streamerMode: streamer));
    await tester.drag(find.byType(PageView), const Offset(-350, 0));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Weltpakete'));
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await _tap(tester, find.text('Bild wählen').first);
    expect(find.textContaining('Kein Bild ausgewählt'), findsOneWidget);
    await _dismissNotice(tester);
    const channel = PlatformBridgeService.defaultChannel;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'pickMapImageBytes') return Uint8List(3 * 1024 * 1024 + 1);
      throw PlatformException(code: 'unavailable');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(await const PlatformBridgeService().pickJsonFileText(), isNull);
    await _tap(tester, find.text('Bild wählen').first);
    expect(find.textContaining('höchstens 3 MiB'), findsOneWidget);
    expect(state.activeCustomMapImageBytes, isNull);
    await _dismissNotice(tester);
    await streamer.toggleStreamerMode();
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pump();
    expect(find.text('Import/Export im Streamer-Modus ausgeblendet'), findsOneWidget);
    for (final label in [_importLabel, 'Exportieren', 'Löschen', 'Lagunen-Insel']) {
      expect(find.text(label), findsNothing);
    }
    expect(find.textContaining('DuKennstMich030'), findsNothing);
    await _tap(tester, find.byTooltip('Zurück'));
    expect(find.byType(HomeLauncherScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await state.flushPendingSaves();
  });

  testWidgets('per-pack image survives switching and reset restores artwork', (tester) async {
    _handheld(tester);
    final state = await _load();
    addTearDown(state.dispose);
    await state.importWorldPackJson(_pack());
    await state.switchWorldPack(_id);
    await expectLater(state.setCustomMapImage(_id, Uint8List(0)), throwsFormatException);
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
      '+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    await state.setCustomMapImage(_id, bytes);
    await state.switchWorldPack(AppConfig.builtinPackId);
    expect(state.activeCustomMapImageBytes, isNull);
    await state.switchWorldPack(_id);
    expect(state.activeCustomMapImageBytes, orderedEquals(bytes));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(home: AtlasMapScreen(isActive: true)),
    ));
    final artwork = find.byWidgetPredicate(
      (widget) => widget is AtlasArtworkView && widget.assetPath == AppConfig.worldMapArtworkAsset,
    );
    expect(artwork, findsNothing);
    expect(find.byWidgetPredicate((widget) =>
        widget is Image && widget.gaplessPlayback && widget.fit == BoxFit.fill), findsOneWidget);
    await state.clearCustomMapImage(_id);
    await tester.pump();
    expect(artwork, findsOneWidget);
    expect(tester.takeException(), isNull);
    await state.flushPendingSaves();
  });
}
