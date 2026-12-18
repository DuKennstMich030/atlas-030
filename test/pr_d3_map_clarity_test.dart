import 'dart:io';

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/atlas_map_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/services/map_image_store.dart';
import 'package:atlas_030/theme/atlas_theme.dart';
import 'package:atlas_030/widgets/common/atlas_bottom_nav.dart';
import 'package:atlas_030/widgets/creator/creator_monogram.dart';
import 'package:atlas_030/widgets/trophies/trophy_banner_overlay.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

late String _worldPackJson;
late List<MethodCall> _platformCalls;

Future<AtlasState> _load() async {
  final state = AtlasState(
    repository: AtlasRepository(loadAsset: (_) async => _worldPackJson),
    mapImages: MapImageStore.memory(),
  );
  await state.load();
  expect(state.error, isNull);
  return state;
}

Future<void> _mount(WidgetTester tester, AtlasState state) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(AtlasApp(state: state));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(tester.takeException(), isNull);
}

AtlasPin _pin(String id, String title, String category, {bool? isSafehouse}) =>
    AtlasPin(
      id: id,
      title: title,
      district: 'Vice City',
      category: category,
      x: .5,
      y: .5,
      chapterMin: 1,
      missable: false,
      tip: 'Hinweis',
      isSafehouse: isSafehouse,
    );

const _waterTitles = ['Unterwasser-Station', 'Schiffswrack', 'Gekenterte Yacht'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _worldPackJson =
        await rootBundle.loadString(AppConfig.bundledWorldPackAssets.single);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConfig.onboardingCompletedKey: true,
      AppConfig.movingScenesPreferenceKey: false,
    });
    _platformCalls = [];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      _platformCalls.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  group('safehouse allowlist', () {
    test('predicate needs an explicit flag or a safehouse key', () {
      expect(atlasIsSafehousePin(_pin('a', 'Garage', 'stash')), isFalse);
      expect(atlasIsSafehousePin(_pin('b', 'Versteck', 'versteck')), isFalse);
      expect(
          atlasIsSafehousePin(_pin('c', 'Garage', 'stash', isSafehouse: true)),
          isTrue);
      expect(atlasIsSafehousePin(_pin('d', 'Penthouse', 'Safehouse')), isTrue);
      expect(atlasIsSafehousePin(_pin('e', 'Motel', 'Unterschlüpfe')), isTrue);
      for (final title in ['BURG Unterwasser-Station', 'Belpoint Schiffswrack',
          'Gekenterte Yacht', 'Sunken Wreck']) {
        expect(atlasIsSafehousePin(_pin('f', title, 'safehouse')), isFalse,
            reason: title);
      }
      expect(
          atlasIsSafehousePin(
              _pin('g', 'Penthouse', 'safehouse', isSafehouse: false)),
          isFalse);
    });

    test('isSafehouse survives the v2 JSON round trip', () {
      final pin = AtlasPin.fromJson({
        'id': 'x', 'title': 'Garage', 'district': 'Vice City',
        'category': 'stash', 'x': .2, 'y': .3, 'chapterMin': 1,
        'missable': false, 'tip': 'Hinweis', 'isSafehouse': true,
      });
      expect(pin.isSafehouse, isTrue);
      expect(pin.toJson(coordinate: (value) => value)['isSafehouse'], isTrue);
      expect(() => AtlasPin.fromJson({...pin.toJson(coordinate: (v) => v),
          'isSafehouse': 'ja'}), throwsFormatException);
    });

    test('bundled world keeps wrecks, yachts and underwater stations out',
        () async {
      final state = await _load();
      addTearDown(state.dispose);
      final ids = state.mapSafehouses.map((item) => item.id).toSet();
      expect(ids, containsAll(['sf_laperle_garage_vanessa', 'sf_janjaks_garage']));
      expect(ids, isNot(contains('sf_burg_underwater')));
      expect(ids, isNot(contains('sf_belpoint_wreck')));
      expect(ids, isNot(contains('sf_capsized_yacht')));
      // The excluded places stay on the map as regular pins.
      expect(state.pins.map((pin) => pin.id), contains('sf_belpoint_wreck'));
      for (final pin in state.pins.where((pin) => pin.coordLocked)) {
        expect(pin.x, inInclusiveRange(0, 1));
        expect(pin.y, inInclusiveRange(0, 1));
      }
    });
  });

  testWidgets('radar starts collapsed, expands in 180 ms and lists only '
      'safehouses', (tester) async {
    final state = await _load();
    await _mount(tester, state);

    final summary = find.byKey(const ValueKey('map-radar-summary'));
    expect(tester.widget<Text>(summary).data,
        matches(RegExp(r'^RADAR · .+ \(\d+(,\d)? (m|km)\)$')));
    expect(find.text('Route & Filter ▴'), findsOneWidget);
    expect(find.text('UNTERSCHLUPF'), findsNothing);
    expect(find.text('Nächsten abschließen'), findsNothing);

    final drawer = find.byKey(const ValueKey('map-radar-drawer'));
    final collapsed = tester.getSize(drawer).height;
    expect(collapsed, lessThanOrEqualTo(48));
    final animation = tester.widget<AnimatedSize>(
      find.descendant(of: drawer, matching: find.byType(AnimatedSize)),
    );
    expect(animation.duration, const Duration(milliseconds: 180));
    expect(animation.curve, Curves.easeOutCubic);

    // Collapsed, the map owns at least 75 % between toolbar and navigation.
    final map = tester.getRect(find.byType(InteractiveViewer));
    final toolbar = tester.getRect(find.byType(AppBar));
    final nav = tester.getRect(find.byKey(AtlasBottomNav.navKey));
    expect(map.height / (nav.top - toolbar.bottom), greaterThanOrEqualTo(.75));

    await _tap(tester, find.byKey(const ValueKey('map-radar-toggle')));
    expect(find.text('Route & Filter ▾'), findsOneWidget);
    expect(find.text('UNTERSCHLUPF'), findsOneWidget);
    expect(tester.getSize(drawer).height, greaterThan(collapsed));

    final selector = find.ancestor(
      of: find.text('UNTERSCHLUPF'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(selector);
    await tester.pumpAndSettle();
    final options = tester
        .widgetList<Text>(find.descendant(
          of: find.byType(DropdownMenuItem<String>),
          matching: find.byType(Text),
        ))
        .map((text) => text.data ?? '')
        .toSet();
    expect(options.where((label) => label.contains("Janjak's Garage")), isNotEmpty);
    expect(options.where((label) => label.contains('Frampton Bunker')), isNotEmpty);
    for (final title in _waterTitles) {
      expect(options.where((label) => label.contains(title)), isEmpty,
          reason: title);
    }
    await tester.tap(find.text('Kein Unterschlupf').last);
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const ValueKey('map-radar-toggle')));
    expect(find.text('UNTERSCHLUPF'), findsNothing);
    expect(tester.getSize(drawer).height, collapsed);
  });

  testWidgets('Story-Shield pill replaces KOORD and the ENTDECKT pill follows '
      'the checklist', (tester) async {
    final state = await _load();
    await _mount(tester, state);

    expect(find.textContaining('KOORD.'), findsNothing);
    expect(find.text('🛡 Kap. 5'), findsOneWidget);
    expect(find.text('0 / 112 ENTDECKT'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('map-story-shield-pill')));
    await _tap(tester, find.byKey(const ValueKey('story-shield-chapter-2')));
    expect(state.activeChapter, 2);
    expect(find.text('🛡 Kap. 2'), findsOneWidget);

    final pin = state.unlockedPins.first;
    state.togglePinCompleted(pin.id);
    await tester.pump();
    expect(find.text('1 / 112 ENTDECKT'), findsOneWidget);
    await _tap(tester, find.text('CHECKLISTE'));
    expect(find.text('1 von 112 Orten'), findsOneWidget);
    await state.flushPendingSaves();
  });

  testWidgets('discovery is silent and completed places can be hidden',
      (tester) async {
    final state = await _load();
    await _mount(tester, state);
    final pin = state.unlockedPins.first;

    showPinDetails(tester.element(find.byType(AtlasMapScreen)), state, pin);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    _platformCalls.clear();
    await _tap(tester, find.text('Entdeckt'));
    expect(state.completedPinIds, contains(pin.id));
    final haptics = _platformCalls
        .where((call) => call.method == 'HapticFeedback.vibrate')
        .map((call) => call.arguments)
        .toList();
    // Discovery itself only clicks; later entries belong to trophy banners.
    expect(haptics.first, 'HapticFeedbackType.selectionClick');
    expect(haptics, isNot(contains('HapticFeedbackType.mediumImpact')));
    expect(find.byType(SnackBar), findsNothing);
    Navigator.of(tester.element(find.text('Entdeckt'))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    // Let the first-discovery trophy banner leave the toolbar.
    await tester.pump(TrophyBannerOverlay.presentationDuration);
    await tester.pumpAndSettle();
    expect(find.byKey(TrophyBannerOverlay.bannerKey), findsNothing);

    expect(state.searchResults.map((item) => item.id), contains(pin.id));
    await _tap(tester, find.byTooltip('Erledigte ausblenden'));
    expect(state.hideCompleted, isTrue);
    expect(state.searchResults.map((item) => item.id), isNot(contains(pin.id)));
    expect(find.byTooltip('Erledigte einblenden'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('map-hide-completed')));
    expect(state.searchResults.map((item) => item.id), contains(pin.id));
    await state.flushPendingSaves();
  });

  testWidgets('bottom navigation is opaque obsidian with a 1 px border',
      (tester) async {
    final state = await _load();
    await _mount(tester, state);

    final nav = tester.widget<Material>(find.descendant(
      of: find.byKey(AtlasBottomNav.navKey),
      matching: find.byType(Material),
    ).first);
    expect(nav.color, const Color(0xFF070609));
    expect(nav.color!.a, 1.0);
    expect(nav.surfaceTintColor, Colors.transparent);
    expect(nav.elevation, 0);
    expect(nav.shape,
        const Border(top: BorderSide(color: Color(0xFF2A2218), width: 1)));
    for (final label in ['ATLAS', 'CODEX', 'CHECKLISTE', 'STUDIO']) {
      expect(
        find.descendant(
            of: find.byKey(AtlasBottomNav.navKey), matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.byType(BackdropFilter), findsNothing);

    // Docked below the map: no map layer is drawn under the opaque bar.
    final map = tester.getRect(find.byType(InteractiveViewer));
    expect(map.bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(AtlasBottomNav.navKey)).top));
    expect(kBottomNavClearance, 84);
  });

  testWidgets('no PONR strings or raw enum keys reach UI or semantics',
      (tester) async {
    final banned = RegExp('PONR', caseSensitive: false);
    for (final folder in ['lib', 'assets/data']) {
      for (final file
          in Directory(folder).listSync(recursive: true).whereType<File>()) {
        expect(banned.hasMatch(file.readAsStringSync()), isFalse,
            reason: file.path);
      }
    }

    final rawKeys = RegExp([
      for (final value in [
        ...AtlasAvailabilityType.values.map((item) => item.json),
        ...AtlasLockTrigger.values.map((item) => item.json),
        ...AtlasCodeType.values.map((item) => item.json),
      ])
        if (value.contains('_')) value,
    ].join('|'));
    final semantics = tester.ensureSemantics();
    try {
      final state = await _load();
        await _mount(tester, state);
      await _tap(tester, find.byKey(const ValueKey('map-radar-toggle')));
      for (final tab in ['ATLAS', 'CODEX', 'CHECKLISTE', 'STUDIO']) {
        await _tap(tester, find.descendant(
            of: find.byKey(AtlasBottomNav.navKey), matching: find.text(tab)));
        final texts = [
          for (final text in tester.widgetList<Text>(find.byType(Text)))
            text.data ?? text.textSpan?.toPlainText() ?? '',
        ];
        for (final text in texts) {
          expect(banned.hasMatch(text), isFalse, reason: '$tab: $text');
          expect(rawKeys.hasMatch(text), isFalse, reason: '$tab: $text');
        }
        expect(find.bySemanticsLabel(banned), findsNothing, reason: tab);
        expect(find.bySemanticsLabel(rawKeys), findsNothing, reason: tab);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Creator Card shows the monogram with a deterministic fallback',
      (tester) async {
    final state = await _load();
    await _mount(tester, state);
    await _tap(tester, find.text('STUDIO'));
    await tester.scrollUntilVisible(find.byKey(CreatorMonogram.monogramKey), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.byKey(CreatorMonogram.monogramKey), findsOneWidget);

    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: CreatorMonogram(assetPath: 'assets/images/missing.png')),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(CreatorMonogram.fallbackKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('2027 brand assets are real images without .png.jpg duplicates', () {
    const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    const jpeg = [0xFF, 0xD8, 0xFF];
    final expected = {
      AppConfig.appIcon2027: png,
      AppConfig.appIconAdaptiveForeground: png,
      AppConfig.creatorMonogram2027: png,
      AppConfig.heroArtwork2027: jpeg,
    };
    for (final entry in expected.entries) {
      final bytes = File(entry.key).readAsBytesSync();
      expect(bytes.take(entry.value.length), entry.value, reason: entry.key);
    }
    final stale = Directory('assets/images')
        .listSync(recursive: true)
        .where((file) => file.path.endsWith('.png.jpg'));
    expect(stale, isEmpty);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('image_path: ${AppConfig.appIcon2027}'));
    expect(pubspec,
        contains('adaptive_icon_background: "${AppConfig.brandBackgroundHex}"'));
    expect(pubspec, contains('- ${AppConfig.heroArtwork2027}'));
    expect(pubspec, contains('- ${AppConfig.creatorMonogram2027}'));
  });
}
