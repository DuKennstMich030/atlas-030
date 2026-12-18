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
import 'package:atlas_030/widgets/creator/share_card_canvas.dart';
import 'package:atlas_030/widgets/creator/share_card_sheet.dart';
import 'package:atlas_030/widgets/creator/streamer_crop_overlay.dart';
import 'package:atlas_030/widgets/creator/streamer_hud_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AtlasState> _load() async {
  final state = AtlasState(
    repository: AtlasRepository(
      loadAsset: (path) => rootBundle.loadString(path, cache: false),
    ),
    mapImages: MapImageStore.memory(),
  );
  await state.load();
  expect(state.error, isNull);
  return state;
}

Future<void> _mount(WidgetTester tester, AtlasState state,
    {StreamerModeProvider? streamer}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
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
    expect(state.pins, hasLength(107));
    expect(fnv1a32(projection), 0x1715ad67);
    expect(state.codes, hasLength(59));
    expect(state.sections.toSet(), containsAll([
      'Charaktere', 'Fahrzeuge & Waffen', 'Wildtiere', 'Easter Eggs', 'Radio',
    ]));
    expect(state.sections, isNot(contains('Fremde & Freaks')));
    expect(state.searchCatalog('Figuren Lucia').visibleEntries, isNotEmpty);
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
      home: CodexHero(asset: 'assets/images/heroes/missing.jpg'),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hero-fallback')), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    await tester.pumpAndSettle();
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
    expect(state.sections, ['Läden & Immobilien']);
    expect(state.mapSafehouses, isEmpty);
    expect(state.mapVehicles, isEmpty);
    expect(state.notes, isEmpty);
    await state.switchWorldPack(id);
    expect(state.notes, 'Notiz');
  });
}
