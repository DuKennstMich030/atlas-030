import 'dart:convert';

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/daily_hunt/daily_hunt_models.dart';
import 'package:atlas_030/core/companion/daily_hunt/explorer_rank.dart';
import 'package:atlas_030/core/companion/trophies/atlas_audio_hook.dart';
import 'package:atlas_030/core/companion/trophies/trophy_models.dart';
import 'package:atlas_030/core/companion/trophies/trophy_notification_queue.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/screens/atlas_map_screen.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/widgets/common/atlas_artwork_view.dart';
import 'package:atlas_030/widgets/common/atlas_district_banner.dart';
import 'package:atlas_030/widgets/daily_hunt/daily_hunt_hud_card.dart';
import 'package:atlas_030/widgets/trophies/trophy_banner_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fallbackKey = ValueKey('artwork-fallback');
final _now = DateTime.utc(2026, 12, 16, 12).millisecondsSinceEpoch;
const _bannerKey = TrophyBannerOverlay.bannerKey;

Widget _fallback(BuildContext context) =>
    const ColoredBox(key: _fallbackKey, color: Color(0xFF123456));

TrophyDefinition _trophyOf(TrophyRarity rarity) =>
    TrophyEvaluator.catalog.firstWhere((trophy) => trophy.rarity == rarity);

TrophyUnlockEvent _eventOf(TrophyRarity rarity) =>
    TrophyUnlockEvent(trophy: _trophyOf(rarity), unlockedAtEpochMs: _now);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AtlasArtworkView', () {
    testWidgets('renders the fallback for a missing webp without errors',
        (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 160,
              height: 90,
              child: AtlasArtworkView(
                assetPath: 'assets/images/heroes/fehlt_noch.webp',
                fallbackBuilder: _fallback,
                cacheWidth: 160,
                opacity: .8,
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(_fallbackKey), findsOneWidget);

      // Let the asset bundle reject the missing file, then rebuild.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.byKey(_fallbackKey), findsOneWidget);
      expect(tester.getSize(find.byKey(_fallbackKey)), const Size(160, 90));
      expect(find.byType(ErrorWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('district banners map all six districts to their webp slots',
        (tester) async {
      const districts = {
        'Nordhafen': 'nordhafen',
        'Altstadt-Kai': 'altstadt_kai',
        'Korallenbucht': 'korallenbucht',
        'Industrie-Pier': 'industrie_pier',
        'Lagunen-Insel': 'lagunen_insel',
        'Südkap': 'suedkap',
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                for (final district in districts.keys)
                  AtlasDistrictBanner(district: district, height: 64),
              ],
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      expect(find.byType(AtlasDistrictBanner), findsNWidgets(6));
      expect(
        tester
            .widgetList<AtlasArtworkView>(find.byType(AtlasArtworkView))
            .map((view) => view.assetPath),
        [for (final id in districts.values) 'assets/images/districts/$id.webp'],
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is AtlasDistrictHorizonPainter,
        ),
        findsNWidgets(6),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('TrophyBannerOverlay', () {
    late List<Object?> haptics;
    late List<String> presented;
    late TrophyNotificationQueue queue;

    Future<void> pumpOverlay(WidgetTester tester) async {
      haptics = [];
      presented = [];
      queue = TrophyNotificationQueue();
      addTearDown(queue.dispose);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF000000)),
              TrophyBannerOverlay(
                queue: queue,
                audioHook: CallbackAtlasAudioHook(
                  (event) => presented.add(event.trophy.id),
                ),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('can unmount before presenting a trophy', (tester) async {
      await pumpOverlay(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets('presents Bronze then Silber one at a time and hides when empty',
        (tester) async {
      await pumpOverlay(tester);
      final bronze = _trophyOf(TrophyRarity.bronze);
      final silver = _trophyOf(TrophyRarity.silver);
      expect(find.byKey(_bannerKey), findsNothing);

      queue.enqueueAll([_eventOf(TrophyRarity.bronze), _eventOf(TrophyRarity.silver)]);
      await tester.pump();
      expect(find.byKey(_bannerKey), findsOneWidget);
      expect(find.text(bronze.titleDe), findsOneWidget);
      expect(find.text('Bronze'), findsOneWidget);
      expect(find.text(silver.titleDe), findsNothing);
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      expect(presented, [bronze.id]);

      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.byKey(_bannerKey), findsOneWidget);
      expect(find.text(silver.titleDe), findsNothing);

      queue.completeCurrent();
      await tester.pump();
      expect(find.byKey(_bannerKey), findsOneWidget);
      expect(find.text(bronze.titleDe), findsNothing);
      expect(find.text(silver.titleDe), findsOneWidget);
      expect(find.text('Silber'), findsOneWidget);
      expect(haptics, [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
      ]);
      expect(presented, [bronze.id, silver.id]);

      // Flutter reports completion on the first tick past the duration.
      await tester.pump(
        TrophyBannerOverlay.presentationDuration +
            const Duration(milliseconds: 1),
      );
      expect(queue.currentEvent, isNull);
      expect(find.byKey(_bannerKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap and swipe up dismiss immediately; Platin pulses twice',
        (tester) async {
      await pumpOverlay(tester);
      queue.enqueueAll([
        _eventOf(TrophyRarity.gold),
        _eventOf(TrophyRarity.platinum),
        _eventOf(TrophyRarity.bronze),
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_trophyOf(TrophyRarity.gold).titleDe), findsOneWidget);
      await tester.tap(find.byKey(_bannerKey));
      await tester.pump();

      expect(find.text(_trophyOf(TrophyRarity.platinum).titleDe), findsOneWidget);
      expect(find.text('Platin'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(haptics, [
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.heavyImpact',
      ]);
      await tester.drag(find.byKey(_bannerKey), const Offset(0, -60));
      await tester.pump();

      expect(find.text(_trophyOf(TrophyRarity.bronze).titleDe), findsOneWidget);
      expect(find.byKey(_bannerKey), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(_bannerKey));
      await tester.pump();
      expect(queue.isPresenting, isFalse);
      expect(find.byKey(_bannerKey), findsNothing);
    });

    testWidgets('banner fits a 360 px screen with long German copy',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await pumpOverlay(tester);
      queue.enqueue(_eventOf(TrophyRarity.gold));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final banner = tester.getRect(find.byKey(_bannerKey));
      expect(banner.left, greaterThanOrEqualTo(0));
      expect(banner.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });
  });

  group('DailyHuntHudCard & AtlasState', () {
    test('explorer rank spans levels 1 to 50 with German titles', () {
      expect(ExplorerRank.fromXp(0).level, 1);
      expect(ExplorerRank.fromXp(0).titleDe, 'Strandläufer');
      expect(ExplorerRank.fromXp(ExplorerRank.xpPerLevel).level, 2);
      final max = ExplorerRank.fromXp(1 << 30);
      expect(max.level, 50);
      expect(max.titleDe, 'Küstenlegende');
      expect(max.xpToNextLevel, 0);
    });

    test('pin and route completion feed the hunt, XP and trophy queue',
        () async {
      final state = await _loadState();
      addTearDown(state.dispose);
      final prefs = await SharedPreferences.getInstance();
      expect(AppConfig.storageSchemaVersion, 9);
      expect(prefs.getInt(AppConfig.storageSchemaVersionPreferenceKey), 9);
      expect(state.activeWorldPack, isNull);
      expect(state.activeWorldPackId, AppConfig.builtinPackId);

      final hunt = state.dailyHuntState;
      expect(hunt.dateKey, '2026-12-16');
      expect(hunt.clockAnomalyDetected, isFalse);
      expect(hunt.tasks, hasLength(3));
      final explore = _taskOf(hunt, DailyHuntType.exploreDistrict);
      final streak = _taskOf(hunt, DailyHuntType.categoryStreak);
      final candidates = _explorePins(state, explore, streak);
      expect(candidates.length, greaterThanOrEqualTo(explore.targetValue));
      expect(state.explorerLevel, 1);
      expect(state.explorerRankTitleDe, 'Strandläufer');
      final xpBefore = state.explorerXp;

      state.togglePinCompleted(candidates.first.id);
      final progressed = state.dailyHuntState.tasks
          .singleWhere((task) => task.id == explore.id);
      expect(progressed.currentValue, 1);
      expect(state.explorerXp, greaterThan(xpBefore));
      expect(state.trophyQueue.currentEvent?.trophy.id, 'first_pin');
      expect(state.unlockedTrophyIds, contains('first_pin'));

      for (final pin in candidates.skip(1).take(explore.targetValue - 1)) {
        state.togglePinCompleted(pin.id);
      }
      final cleared = state.dailyHuntState.tasks
          .singleWhere((task) => task.id == explore.id);
      expect(cleared.isComplete, isTrue);
      expect(state.dailyHuntState.totalHuntXp, explore.xpReward);
      expect(
        state.explorerXp,
        state.explorerProgress.xp + explore.xpReward,
      );

      final routePin = state.pins.firstWhere(
        (pin) =>
            pin.chapterMin <= state.activeChapter &&
            !state.completedPinIds.contains(pin.id) &&
            pin.district != explore.targetDistrictId,
      );
      expect(state.addRoutePin(routePin.id), isTrue);
      state.completeNextRoutePin();
      expect(state.completedRouteCount, 1);
      expect(state.unlockedTrophyIds, contains('first_route'));
      final routeTask = state.dailyHuntState.tasks.singleWhere(
        (task) =>
            task.type == DailyHuntType.completeRoute ||
            task.type == DailyHuntType.speedrunTarget,
      );
      expect(routeTask.currentValue, 1);

      await state.flushPendingSaves();
      final stored = jsonDecode(
        prefs.getString(AppConfig.dailyHuntPreferenceKey)!,
      ) as Map<String, Object?>;
      final today = stored[AppConfig.builtinPackId]! as Map<String, Object?>;
      expect(today['dateKey'], '2026-12-16');
      expect(today['totalHuntXp'], state.dailyHuntState.totalHuntXp);
      expect(prefs.getInt(AppConfig.clockWatermarkPreferenceKey), _now);
      expect(prefs.getInt(AppConfig.completedRoutesPreferenceKey), 1);
      final trophies = jsonDecode(
        prefs.getString(AppConfig.unlockedTrophiesPreferenceKey)!,
      ) as List<Object?>;
      expect(
        trophies.map((entry) => (entry! as Map<String, Object?>)['id']),
        containsAll(<String>['first_pin', 'first_route']),
      );

      final restored = _newState();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.dailyHuntState.dateKey, '2026-12-16');
      expect(
        restored.dailyHuntState.tasks.map((task) => task.currentValue),
        state.dailyHuntState.tasks.map((task) => task.currentValue),
      );
      expect(restored.unlockedTrophyIds, state.unlockedTrophyIds);
      expect(restored.completedRouteCount, 1);
      expect(restored.explorerXp, state.explorerXp);
      expect(restored.trophyQueue.isPresenting, isFalse);
    });

    testWidgets('HUD lists three tasks and updates when a pin is found',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final state = await _loadState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AtlasState>.value(
          value: state,
          child: MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Builder(builder: (context) {
                    final watched = context.watch<AtlasState>();
                    return DailyHuntHudCard(
                      hunt: watched.dailyHuntState,
                      explorerLevel: watched.explorerLevel,
                      rankTitleDe: watched.explorerRankTitleDe,
                      explorerXp: watched.explorerXp,
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      );

      final hunt = state.dailyHuntState;
      expect(find.text('TÄGLICHE JAGD'), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);
      expect(find.text('0T Serie'), findsOneWidget);
      expect(find.text('RANG 1 · Strandläufer'), findsOneWidget);
      for (final task in hunt.tasks) {
        final tile = find.byKey(ValueKey('daily-hunt-task-${task.id}'));
        expect(tile, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.text('+${task.xpReward} XP')),
          findsOneWidget,
        );
      }
      expect(find.byKey(const ValueKey('daily-hunt-bonus')), findsNothing);
      expect(find.text(DailyHuntHudCard.clockAnomalyNoticeDe), findsNothing);

      final explore = _taskOf(hunt, DailyHuntType.exploreDistrict);
      final streak = _taskOf(hunt, DailyHuntType.categoryStreak);
      final exploreTile = find.byKey(ValueKey('daily-hunt-task-${explore.id}'));
      expect(
        find.descendant(
          of: exploreTile,
          matching: find.text('0/${explore.targetValue}'),
        ),
        findsOneWidget,
      );
      final xpBefore = state.explorerXp;
      state.togglePinCompleted(_explorePins(state, explore, streak).first.id);
      await tester.pump();

      expect(state.explorerXp, greaterThan(xpBefore));
      expect(
        find.descendant(
          of: exploreTile,
          matching: explore.targetValue == 1
              ? find.byKey(const ValueKey('daily-hunt-task-done'))
              : find.text('1/${explore.targetValue}'),
        ),
        findsOneWidget,
      );
      final hudRect = tester.getRect(find.byKey(const ValueKey('daily-hunt-hud')));
      expect(hudRect.left, greaterThanOrEqualTo(0));
      expect(hudRect.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
      await state.flushPendingSaves();
    });

    testWidgets('HUD shows the clock anomaly notice and keeps the watermark',
        (tester) async {
      final ahead = _now + 2 * Duration.millisecondsPerDay;
      final state = await _loadState(
        preferences: {AppConfig.clockWatermarkPreferenceKey: ahead},
      );
      expect(state.dailyHuntState.clockAnomalyDetected, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyHuntHudCard(
              hunt: state.dailyHuntState,
              explorerLevel: state.explorerLevel,
              rankTitleDe: state.explorerRankTitleDe,
              explorerXp: state.explorerXp,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('daily-hunt-clock-anomaly')), findsOneWidget);
      expect(
        find.text('Systemuhr-Abweichung erkannt – Tageswechsel pausiert'),
        findsOneWidget,
      );

      state.togglePinCompleted(state.pins.first.id);
      expect(state.dailyHuntState.totalHuntXp, 0);
      await state.flushPendingSaves();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(AppConfig.clockWatermarkPreferenceKey), ahead);
      state.dispose();
    });

    testWidgets('HUD shows the Tages-Bonus once all three tasks are done',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final hunt = DailyHuntState(
        dateKey: '2026-12-16',
        bonusClaimed: true,
        streakDays: 4,
        totalHuntXp: 725,
        tasks: const [
          DailyHuntTask(
            id: 'a',
            type: DailyHuntType.exploreDistrict,
            targetValue: 3,
            currentValue: 3,
            targetDistrictId: 'Lagunen-Insel',
          ),
          DailyHuntTask(
            id: 'b',
            type: DailyHuntType.categoryStreak,
            targetValue: 2,
            currentValue: 2,
            targetCategory: 'collectible',
          ),
          DailyHuntTask(
            id: 'c',
            type: DailyHuntType.speedrunTarget,
            targetValue: 1,
            currentValue: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyHuntHudCard(
              hunt: hunt,
              explorerLevel: 50,
              rankTitleDe: 'Küstenlegende',
              explorerXp: 24500,
            ),
          ),
        ),
      );
      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text('4T Serie'), findsOneWidget);
      expect(find.text('RANG 50 · Küstenlegende'), findsOneWidget);
      expect(find.byKey(const ValueKey('daily-hunt-task-done')), findsNWidgets(3));
      expect(find.text('+250 XP Tages-Bonus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('launcher keeps the hero clear and routes a hunt task to the map',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (_) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final state = await _loadState();
      await tester.pumpWidget(AtlasApp(state: state));

      final hud = find.byKey(const ValueKey('daily-hunt-hud'));
      expect(hud, findsOneWidget);
      expect(tester.getTopLeft(hud).dy, greaterThanOrEqualTo(780 * .55));
      expect(tester.getRect(find.text('Führer')).bottom, lessThanOrEqualTo(780));
      expect(find.byType(TrophyBannerOverlay), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is AtlasArtworkView &&
              widget.assetPath ==
                  AppConfig.launcherHeroArtworkAsset(state.worldTheme),
        ),
        findsOneWidget,
      );

      final hunt = state.dailyHuntState;
      final explore = _taskOf(hunt, DailyHuntType.exploreDistrict);
      final streak = _taskOf(hunt, DailyHuntType.categoryStreak);
      state.togglePinCompleted(_explorePins(state, explore, streak).first.id);
      await tester.pump();
      expect(find.byKey(_bannerKey), findsOneWidget);
      expect(find.text('TROPHÄE FREIGESCHALTET'), findsOneWidget);
      for (var frame = 0; frame < 12 && state.trophyQueue.isPresenting; frame++) {
        await tester.pump(const Duration(milliseconds: 3400));
      }
      await tester.pump();
      expect(find.byKey(_bannerKey), findsNothing);

      await tester.tap(find.byKey(ValueKey('daily-hunt-task-${explore.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byType(AtlasMapScreen), findsOneWidget);
      expect(state.districtFilter, explore.targetDistrictId);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is AtlasArtworkView &&
              widget.assetPath == AppConfig.worldMapArtworkAsset,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await state.flushPendingSaves();
    });
  });
}

AtlasState _newState() => AtlasState(
      repository: AtlasRepository(
        loadAsset: (path) => rootBundle.loadString(path, cache: false),
      ),
      clock: () => _now,
    );

Future<AtlasState> _loadState({
  Map<String, Object> preferences = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'atlas_onboarding_completed': true,
    AppConfig.movingScenesPreferenceKey: false,
    // These suites exercise the legacy Standard-Atlas world.
    AppConfig.activePackPreferenceKey: AppConfig.builtinPackId,
    ...preferences,
  });
  final state = _newState();
  await state.load();
  expect(state.error, isNull);
  return state;
}

DailyHuntTask _taskOf(DailyHuntState hunt, DailyHuntType type) =>
    hunt.tasks.singleWhere((task) => task.type == type);

/// Open pins inside the explore district that do not touch the category
/// streak, so XP gains stay attributable to the explore task.
List<AtlasPin> _explorePins(
  AtlasState state,
  DailyHuntTask explore,
  DailyHuntTask streak,
) =>
    state.pins
        .where((pin) =>
            pin.district == explore.targetDistrictId &&
            pin.category != streak.targetCategory &&
            pin.chapterMin <= state.activeChapter &&
            !state.completedPinIds.contains(pin.id))
        .toList();
