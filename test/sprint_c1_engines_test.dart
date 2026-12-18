import 'dart:convert';

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/companion_data.dart';
import 'package:atlas_030/core/companion/daily_hunt/clock_guard.dart';
import 'package:atlas_030/core/companion/daily_hunt/daily_hunt_engine.dart';
import 'package:atlas_030/core/companion/daily_hunt/daily_hunt_models.dart';
import 'package:atlas_030/core/companion/trophies/trophy_models.dart';
import 'package:atlas_030/core/companion/trophies/trophy_notification_queue.dart';
import 'package:atlas_030/core/companion/world_pack/world_pack_engine.dart';
import 'package:atlas_030/core/companion/world_pack/world_pack_validator.dart';
import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_schema.dart';
import 'package:atlas_030/services/data_sanitizer.dart';
import 'package:atlas_030/services/schema_migration_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pin = {
  'id': 'p01',
  'title': 'Laternenpier',
  'district': 'Nordhafen',
  'category': 'landmark',
  'x': 0.25,
  'y': 0.75,
  'chapterMin': 1,
  'missable': false,
  'tip': 'Folge der Kaimauer.',
  'reward': 'Skizze',
};

Map<String, Object?> _pack({String id = 'coast_030'}) => {
      'schemaVersion': 'world_pack_v1',
      'packId': id,
      'title': 'Küstenpfade',
      'author': 'DuKennstMich030',
      'version': '1.0',
      'attribution': 'ATLAS 030',
      'themeAccentHex': '#42D3C5',
      'districts': ['Nordhafen'],
      'pins': [_pin],
      'safeCodes': [
        {
          'id': 'c01',
          'title': 'Hafenschließfach',
          'district': 'Nordhafen',
          'code': 'TIDE-041',
          'chapterMin': 1,
          'hint': 'Zähle die Glockenschläge.',
        },
      ],
    };

Future<SharedPreferences> _preferences([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

final _noon = DateTime.utc(2026, 12, 16, 12).millisecondsSinceEpoch;
const _day = Duration.millisecondsPerDay;
final _pins = [
  for (var index = 1; index <= 4; index++)
    AtlasPin.fromJson({..._pin, 'id': 'p0$index'}),
];

DailyHuntEngine _hunt() => DailyHuntEngine(packId: 'coast_030', pins: _pins);

DailyHuntState _finishDay(DailyHuntEngine engine, int now) {
  for (final pin in _pins) {
    engine.recordPinCompleted(pin.id, nowEpochMs: now);
  }
  for (var i = 0; i < 3; i++) {
    engine.recordRouteCompleted(nowEpochMs: now);
  }
  return engine.recordSpeedrunCheck(nowEpochMs: now, elapsedSeconds: 300);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SchemaMigrationService', () {
    const progress = 'atlas_pack_progress__builtin_atlas_030';

    test('v9 retains B3 data and initializes each namespace only once', () async {
      final legacy = <String, Object>{
        AppConfig.completedPinIdsPreferenceKey: ['p01', 'p02', 'p01'],
        AppConfig.completedContractIdsPreferenceKey: ['ct01'],
        AppConfig.activeChapterPreferenceKey: 2,
        AppConfig.movingScenesPreferenceKey: false,
        AppConfig.playerNamePreferenceKey: 'Routenprofi',
        AppConfig.collectibleCountsPreferenceKey: '{"set_nord":2}',
      };
      final prefs = await _preferences({...legacy, 'atlas.schema_version': 1});
      final service = SchemaMigrationService(prefs);
      expect(await service.migrate(), isTrue);
      for (final entry in legacy.entries) {
        expect(prefs.get(entry.key), entry.value);
      }
      expect(prefs.get('atlas.schema_version'), 9);
      expect(prefs.get(progress), ['p01', 'p02']);
      expect(prefs.get('atlas_active_pack_id'), 'builtin_atlas_030');
      expect(prefs.get('atlas_installed_packs_json'), '[]');
      expect(prefs.get('atlas_daily_hunt_state_json'), '{}');
      expect(prefs.get('atlas_unlocked_trophies_json'), '[]');
      expect(prefs.get('atlas_clock_watermark_ms'), 0);
      expect(prefs.get('atlas_streamer_hud_enabled'), isFalse);

      await prefs.setStringList(progress, ['p03']);
      await prefs.setInt(AppConfig.clockWatermarkPreferenceKey, _noon);
      await prefs.setBool(AppConfig.streamerHudPreferenceKey, true);
      final snapshot = {for (final key in prefs.getKeys()) key: prefs.get(key)};
      expect(await service.migrate(), isTrue);
      expect({for (final key in prefs.getKeys()) key: prefs.get(key)}, snapshot);
    });

    test('bad types and damaged JSON do not erase unrelated records', () async {
      final prefs = await _preferences({
        AppConfig.storageSchemaVersionPreferenceKey: 'acht',
        AppConfig.completedPinIdsPreferenceKey: 7,
        AppConfig.routePinIdsPreferenceKey: false,
        AppConfig.playerNamePreferenceKey: true,
        AppConfig.activeChapterPreferenceKey: '3',
        AppConfig.spoilerShieldPreferenceKey: 1,
        AppConfig.completedContractIdsPreferenceKey: ['ct01'],
        AppConfig.activePackPreferenceKey: 0,
        AppConfig.installedPacksPreferenceKey: '{',
        AppConfig.dailyHuntPreferenceKey: '[]',
        AppConfig.unlockedTrophiesPreferenceKey: 9,
        AppConfig.clockWatermarkPreferenceKey: -1,
        AppConfig.streamerHudPreferenceKey: 'false',
      });
      final service = SchemaMigrationService(prefs);
      expect(await service.migrate(), isTrue);
      expect(prefs.get(progress), isEmpty);
      expect(prefs.get(AppConfig.completedPinIdsPreferenceKey), 7);
      expect(service.readIds(AppConfig.routePinIdsPreferenceKey), isEmpty);
      expect(service.readIds(AppConfig.completedContractIdsPreferenceKey), ['ct01']);
      expect(service.read<int>(AppConfig.activeChapterPreferenceKey), isNull);
      expect(service.read<String>(AppConfig.playerNamePreferenceKey), isNull);
      expect(service.read<bool>(AppConfig.spoilerShieldPreferenceKey), isNull);
      expect(prefs.get(AppConfig.activePackPreferenceKey), AppConfig.builtinPackId);
      expect(prefs.get(AppConfig.installedPacksPreferenceKey), '[]');
      expect(prefs.get(AppConfig.dailyHuntPreferenceKey), '{}');
      expect(prefs.get(AppConfig.unlockedTrophiesPreferenceKey), '[]');
      expect(prefs.get(AppConfig.clockWatermarkPreferenceKey), 0);
      expect(prefs.get(AppConfig.streamerHudPreferenceKey), isFalse);
    });

    test('future schemas remain read-only', () async {
      final prefs = await _preferences({'atlas.schema_version': 10});
      expect(await SchemaMigrationService(prefs).migrate(), isFalse);
      expect((await WorldPackEngine(prefs).installPack(jsonEncode(_pack()))).isValid,
          isFalse);
      expect(prefs.getKeys(), {'atlas.schema_version'});
      expect(prefs.get('atlas.schema_version'), 10);
    });
  });

  group('World packs', () {
    const validator = WorldPackValidator();

    test('bundled packs skip the checksum, imports keep it and stay read-only',
        () async {
      final tampered = jsonEncode({
        ..._pack(id: 'bundled_030'),
        'checksum': 'deadbeef',
        'pins': [
          {..._pin, 'spoilerHint': 'Am Kai.', 'safeCode': '4242'},
        ],
      });
      expect(validator.validate(tampered).errors.single, contains('Prüfsumme'));
      final bundled = validator.validate(tampered, trusted: true).pack!;
      expect(bundled.pins.single.spoilerHint, 'Am Kai.');
      expect(bundled.pins.single.safeCode, '4242');
      expect(validator.validate(bundled.exportJson()).pack!.pins.single.safeCode,
          '4242');

      final prefs = await _preferences();
      final engine = WorldPackEngine(prefs, bundledPacks: [bundled]);
      expect(engine.installedPacks.single.packId, 'bundled_030');
      expect(engine.isInstalled('bundled_030'), isFalse);
      expect(await engine.deletePack('bundled_030'), isFalse);
      expect(await engine.switchPack('bundled_030'), isTrue);
      expect(engine.activeCustomPack, same(bundled));
      expect((await engine.installPack(jsonEncode(_pack(id: 'bundled_030')))).isValid,
          isTrue);
      expect(engine.activeCustomPack!.pins.single.safeCode, isEmpty);
      expect(await engine.deletePack('bundled_030'), isTrue);
      expect(engine.activeCustomPack, same(bundled));
    });

    test('sanitizer picks the bundled default once and cleans stale entries',
        () async {
      var prefs = await _preferences();
      await DataSanitizer(prefs).applyBundledDefault('leonida_vice_city_v1');
      expect(prefs.get(AppConfig.activePackPreferenceKey), 'leonida_vice_city_v1');
      await prefs.setString(AppConfig.activePackPreferenceKey, AppConfig.builtinPackId);
      await DataSanitizer(prefs).applyBundledDefault('leonida_vice_city_v1');
      expect(prefs.get(AppConfig.activePackPreferenceKey), AppConfig.builtinPackId);

      prefs = await _preferences({
        AppConfig.activePackPreferenceKey: AppConfig.builtinPackId,
        AppConfig.storageSchemaVersionPreferenceKey: 9,
      });
      await DataSanitizer(prefs).applyBundledDefault('leonida_vice_city_v1');
      expect(prefs.get(AppConfig.activePackPreferenceKey), 'leonida_vice_city_v1');

      prefs = await _preferences({
        AppConfig.activePackPreferenceKey: 'gone_pack',
        AppConfig.installedPacksPreferenceKey: jsonEncode([_pack(), _pack(), 7]),
        AppConfig.packProgressKey('coast_030'): ['p01', 'p01', 'zz'],
        AppConfig.packProgressKey('gone_pack'): ['p01'],
        AppConfig.packRouteKey('gone_pack'): ['p01'],
        AppConfig.completedPinIdsPreferenceKey: ['b2', 'b1', 'b2'],
        AppConfig.dailyHuntPreferenceKey:
            jsonEncode({'coast_030': {}, 'gone_pack': {}}),
        AppConfig.worldThemePreferenceKey: 'Südkap-Sturm',
      });
      final changes = await DataSanitizer(prefs).sanitize(knownPinIds: {
        AppConfig.builtinPackId: {'b1', 'b2'},
        'leonida_vice_city_v1': {'l1'},
      });
      expect(changes, 8);
      expect(jsonDecode(prefs.getString(AppConfig.installedPacksPreferenceKey)!),
          hasLength(1));
      expect(prefs.get(AppConfig.activePackPreferenceKey), 'leonida_vice_city_v1');
      expect(prefs.getStringList(AppConfig.packProgressKey('coast_030')), ['p01']);
      expect(prefs.containsKey(AppConfig.packProgressKey('gone_pack')), isFalse);
      expect(prefs.containsKey(AppConfig.packRouteKey('gone_pack')), isFalse);
      expect(prefs.getStringList(AppConfig.completedPinIdsPreferenceKey), ['b2', 'b1']);
      expect(jsonDecode(prefs.getString(AppConfig.dailyHuntPreferenceKey)!),
          {'coast_030': {}});
      expect(prefs.get(AppConfig.worldThemePreferenceKey), 'Gewitter');
      expect(DataSanitizer.dedupePackItems('a', ['x', 'x', 'y'], {'x'}), ['x']);

      // A configured bundled pack whose asset failed to load keeps its data.
      prefs = await _preferences({
        AppConfig.activePackPreferenceKey: 'leonida_vice_city_v1',
        AppConfig.packProgressKey('leonida_vice_city_v1'): ['l1', 'l1', 'l2'],
      });
      await DataSanitizer(prefs).sanitize(
        knownPinIds: {AppConfig.builtinPackId: {'b1'}},
        protectedPackIds: {'leonida_vice_city_v1'},
      );
      expect(prefs.get(AppConfig.activePackPreferenceKey), 'leonida_vice_city_v1');
      expect(prefs.getStringList(AppConfig.packProgressKey('leonida_vice_city_v1')),
          ['l1', 'l2']);
    });

    test('rejects malformed structures, reserved IDs and duplicate pins', () {
      for (final data in [
        'null',
        '{',
        '[]',
        jsonEncode({..._pack(), 'schemaVersion': 'world_pack_v3'}),
        jsonEncode({..._pack(), 'districts': true}),
        jsonEncode({..._pack(), 'pins': [_pin, _pin]}),
        jsonEncode({..._pack(), 'safeCodes': [null]}),
        for (final id in ['ab', 'Bad Id', 'a' * 49, AppConfig.builtinPackId])
          jsonEncode(_pack(id: id)),
      ]) {
        final result = validator.validate(data);
        expect(result.isValid, isFalse);
        expect(result.errors, isNotEmpty);
        expect(result.pack, isNull);
      }
    });

    test('enforces the UTF-8 byte limit, not the character count', () {
      final source = jsonEncode({..._pack(), 'title': 'ü' * (5 * 1024 * 512)});
      expect(source.length, lessThan(WorldPackValidator.maxBytes));
      expect(validator.validate(source).errors.single, contains('5 MiB'));
    });

    test('migrates v1 pins and preserves leading-zero codes in v2 exports', () {
      final result = validator.validateDecoded({
        ..._pack(),
        'pins': [{..._pin, 'missable': true, 'chapterMin': 3, 'safeCode': '0104'}],
        'safeCodes': [
          {'id': 'c01', 'title': 'Hafenschließfach', 'district': 'Nordhafen', 'code': '0104'},
        ],
      });
      expect(result.errors, isEmpty);
      expect(result.migratedFrom, atlasSchemaV1);
      final pack = result.pack!;
      final pin = pack.pins.single;
      expect(pin.id, _pin['id']);
      expect((pin.x, pin.y), (.25, .75));
      expect(pin.chapterMin, 3);
      expect(pin.availabilityType, AtlasAvailabilityType.chapterLimited);
      expect(pin.lockTrigger, AtlasLockTrigger.onCutoffComplete);
      expect(pin.codeType, AtlasCodeType.static);
      expect(pin.coordLocked, isTrue);

      final exported = pack.exportJson();
      expect(exported, contains('"schemaVersion": "world_pack_v2"'));
      expect(exported, isNot(contains('"safeCode"')));
      final reimported = validator.validate(exported);
      expect(reimported.errors, isEmpty);
      expect(reimported.migratedFrom, isNull);
      expect(reimported.pack!.pins.single.code, '0104');
      expect(reimported.pack!.safeCodes.single.code, '0104');
      expect(reimported.pack!.exportJson(), exported);
    });

    test('v2 preserves locked coordinates at both bounds and drops invalid ones', () {
      const locked = {..._pin, 'coord_locked': true};
      final result = validator.validateDecoded({
        ..._pack(),
        'schemaVersion': atlasSchemaV2,
        'pins': [
          {...locked, 'id': 'min', 'x': 0.0, 'y': 0.0},
          {...locked, 'id': 'max', 'x': 1.0, 'y': 1.0},
          {...locked, 'id': 'low-x', 'x': -0.0001},
          {...locked, 'id': 'high-x', 'x': 1.0001},
          {...locked, 'id': 'low-y', 'y': -0.0001},
          {...locked, 'id': 'high-y', 'y': 1.0001},
        ],
      });
      expect(result.errors, isEmpty);
      expect(result.droppedPinCount, 4);
      expect(
        result.pack!.pins.map((pin) => (pin.id, pin.x, pin.y, pin.coordLocked)),
        [('min', 0.0, 0.0, true), ('max', 1.0, 1.0, true)],
      );
    });

    test('drops non-finite, malformed and out-of-bounds coordinates only', () {
      final invalid = [1.2, -0.01, double.nan, double.infinity, 'NaN', null, true];
      final result = validator.validateDecoded({
        ..._pack(),
        'pins': [
          {..._pin, 'x': 0, 'y': 1},
          for (var i = 0; i < invalid.length; i++)
            {..._pin, 'id': 'x$i', 'x': invalid[i]},
          {..._pin, 'id': 'y', 'y': -0.2},
        ],
      });
      expect(result.isValid, isTrue);
      expect(result.droppedPinCount, invalid.length + 1);
      expect(result.warnings, isNotEmpty);
      expect(result.pack?.pins.single.id, 'p01');
      final empty = validator.validate(jsonEncode({
        ..._pack(),
        'pins': [{..._pin, 'x': 1.2}],
      }));
      expect(empty.isValid, isFalse);
      expect(empty.droppedPinCount, 1);
      expect(empty.warnings, isNotEmpty);
    });

    test('sanitizes text and exposes immutable catalog records', () {
      final result = validator.validate(jsonEncode({
        ..._pack(),
        'title': 'Küsten\u0000pfade',
        'pins': [{..._pin, 'tip': '💡' * 600}],
      }));
      final pack = result.pack!;
      expect(pack.manifest.title, 'Küstenpfade');
      expect(pack.pins.single.tip.runes, hasLength(512));
      expect(pack.safeCodes.single.hint, 'Zähle die Glockenschläge.');
      expect(() => pack.pins.clear(), throwsUnsupportedError);
    });

    test('isolates progress across installs, switches, updates and removal', () async {
      final prefs = await _preferences({
        AppConfig.completedPinIdsPreferenceKey: ['p02'],
      });
      await SchemaMigrationService(prefs).migrate();
      final engine = WorldPackEngine(prefs);
      expect(engine.completedPinIds, {'p02'});
      expect(await engine.switchPack('missing'), isFalse);
      for (final id in ['coast_030', 'lagoon_030']) {
        expect((await engine.installPack(jsonEncode(_pack(id: id)))).isValid, isTrue);
        expect(await engine.switchPack(id), isTrue);
        expect(engine.completedPinIds, isEmpty);
      }
      expect(await engine.saveCompletedPinIds(['missing']), isFalse);
      expect(await engine.saveCompletedPinIds(['p01', 'p01']), isTrue);
      final updated = {..._pack(id: 'lagoon_030'), 'version': '2.0'};
      expect((await engine.installPack(jsonEncode(updated))).isValid, isTrue);
      final restored = WorldPackEngine(prefs);
      expect(restored.installedPacks, hasLength(2));
      expect(restored.installedPacks.last.manifest.version, '2.0');
      expect(restored.activePackId, 'lagoon_030');
      expect(restored.completedPinIds, {'p01'});
      expect(await restored.switchPack('coast_030'), isTrue);
      expect(restored.completedPinIds, isEmpty);
      expect(await restored.switchPack('lagoon_030'), isTrue);
      expect(await restored.deletePack('lagoon_030'), isTrue);
      expect(restored.activePackId, AppConfig.builtinPackId);
      expect(restored.completedPinIds, {'p02'});
      expect(prefs.get('atlas_pack_progress__lagoon_030'), isNull);
      expect(await restored.deletePack(AppConfig.builtinPackId), isFalse);
      expect(prefs.get(AppConfig.completedPinIdsPreferenceKey), ['p02']);
    });

    test('exports deterministic formatted JSON with a UTF-8 FNV-1a checksum', () async {
      final engine = WorldPackEngine(await _preferences());
      final result = await engine.installPack(jsonEncode(_pack()));
      expect(result.pack?.legacyChecksum, '76a024e4');
      final checksum = result.pack!.checksum;
      final exported = engine.exportPack('coast_030')!;
      expect(exported, contains('\n  "checksum": "$checksum"'));
      expect(validator.validate(exported).isValid, isTrue);
      expect(engine.exportPack('coast_030'), exported);
      final changed = exported.replaceFirst('Laternenpier', 'Nordhafen');
      expect((await engine.installPack(changed)).isValid, isFalse);
      expect(engine.exportPack('coast_030'), exported);
    });
  });

  group('Daily hunt', () {
    test('seeds three stable tasks from pack, date and remaining pins', () {
      expect(fnv1a32('atlas030::daily::coast_030::2026-12-16'), 0xe0029ba8);
      final pins = [
        ..._pins,
        AtlasPin.fromJson({
          ..._pin,
          'id': 'p05',
          'district': 'Südkap',
          'category': 'safe',
        }),
      ];
      final engine = DailyHuntEngine(
        packId: 'coast_030',
        pins: pins,
        completedPinIds: ['p05'],
      );
      final first = engine.refresh(nowEpochMs: _noon);
      expect(first.dateKey, '2026-12-16');
      expect(first.tasks, hasLength(3));
      expect(first.tasks.first.targetDistrictId, 'Nordhafen');
      expect(first.tasks[1].targetCategory, 'landmark');
      expect(first.tasks[1].descriptionDe, contains('Sehenswürdigkeit'));
      final same = _hunt().refresh(nowEpochMs: _noon + 1000);
      expect(jsonEncode(first.tasks), jsonEncode(same.tasks));
      final next = engine.refresh(nowEpochMs: _noon + _day);
      expect(next.dateKey, '2026-12-17');
      expect(next.tasks, hasLength(3));
      expect(next.tasks.map((task) => task.id),
          isNot(first.tasks.map((task) => task.id).toList()));
    });

    test('awards each task and full clear once, resetting a broken streak', () {
      final engine = _hunt();
      engine.recordPinCompleted('p01', nowEpochMs: _noon);
      engine.recordPinCompleted('p01', nowEpochMs: _noon);
      expect(engine.state.tasks.first.currentValue, 1);
      expect(engine.state.totalHuntXp, 0);
      engine.recordPinCompleted('p02', nowEpochMs: _noon);
      expect(engine.state.totalHuntXp, engine.state.tasks[1].xpReward);
      final first = _finishDay(engine, _noon);
      final taskXp = first.tasks.fold<int>(0, (sum, task) => sum + task.xpReward);
      expect(first.tasks.every((task) => task.isComplete), isTrue);
      expect(first.totalHuntXp, taskXp + 250);
      expect(first.bonusClaimed, isTrue);
      expect(first.streakDays, 1);
      expect(_finishDay(engine, _noon).totalHuntXp, first.totalHuntXp);
      final next = _finishDay(engine, _noon + _day);
      expect(next.streakDays, 2);
      expect(next.totalHuntXp, greaterThan(first.totalHuntXp));
      expect(_finishDay(engine, _noon + 3 * _day).streakDays, 1);
    });

    test('a different category interrupts only an unfinished sequence', () {
      final pins = [
        ..._pins,
        for (var index = 1; index <= 4; index++)
          AtlasPin.fromJson({..._pin, 'id': 's$index', 'category': 'safe'}),
      ];
      final engine = DailyHuntEngine(packId: 'coast_030', pins: pins);
      final target = engine.refresh(nowEpochMs: _noon).tasks[1].targetCategory;
      final matches = pins.where((pin) => pin.category == target).toList();
      final others = pins.where((pin) => pin.category != target).toList();
      void record(AtlasPin pin) =>
          engine.recordPinCompleted(pin.id, nowEpochMs: _noon);
      record(matches.first);
      record(others.first);
      expect(engine.state.tasks[1].currentValue, 0);
      record(matches[1]);
      record(matches[2]);
      expect(engine.state.tasks[1].isComplete, isTrue);
      final xp = engine.state.totalHuntXp;
      record(others.last);
      expect(engine.state.tasks[1].isComplete, isTrue);
      expect(engine.state.totalHuntXp, xp);
    });

    test('complete maps still have attainable tasks and a strict speed limit', () {
      final engine = DailyHuntEngine(packId: 'coast_030', pins: const []);
      for (final seconds in [null, -1, 0, 301, double.nan, '15']) {
        final state = engine.recordSpeedrunCheck(
          nowEpochMs: _noon,
          elapsedSeconds: seconds,
        );
        expect(state.totalHuntXp, 0);
      }
      expect(_finishDay(engine, _noon).bonusClaimed, isTrue);
    });

    test('clock guard tolerates exactly five minutes but never a prior day', () {
      final clock = ClockGuard(lastObservedEpochMs: _noon);
      expect(clock.observe(_noon - 300000), isTrue);
      expect(clock.lastObservedEpochMs, _noon);
      expect(clock.observe(_noon - 300001), isFalse);
      expect(clock.clockAnomalyDetected, isTrue);
      final midnight = DateTime.utc(2026, 12, 17).millisecondsSinceEpoch;
      expect(clock.observe(midnight), isTrue);
      expect(clock.observe(midnight - 1), isFalse);
      expect(clock.highestDayOrdinal, midnight ~/ _day);
      for (final value in [null, '0', -1, double.infinity, 253402300800000]) {
        expect(clock.observe(value), isFalse);
        expect(clock.lastObservedEpochMs, midnight);
      }
    });

    test('restores progress and freezes seeds, XP and streak on rollback', () async {
      final prefs = await _preferences();
      final original = _hunt();
      final completed = _finishDay(original, _noon);
      final today = original.recordRouteCompleted(nowEpochMs: _noon + _day);
      expect(await original.save(prefs), isTrue);
      final restored = DailyHuntEngine.restore(
        preferences: prefs,
        packId: 'coast_030',
        pins: _pins,
      );
      final frozen = _finishDay(restored, _noon);
      expect(frozen.clockAnomalyDetected, isTrue);
      expect(frozen.dateKey, today.dateKey);
      expect(jsonEncode(frozen.tasks), jsonEncode(today.tasks));
      expect(frozen.totalHuntXp, today.totalHuntXp);
      expect(frozen.streakDays, completed.streakDays);
      expect(frozen.bonusClaimed, isFalse);
      final recovered = _finishDay(restored, _noon + _day);
      expect(recovered.clockAnomalyDetected, isFalse);
      expect(recovered.streakDays, 2);
    });

    test('damaged stored tasks and timestamps are safe to restore', () async {
      final prefs = await _preferences({
        AppConfig.clockWatermarkPreferenceKey: 'gestern',
        AppConfig.dailyHuntPreferenceKey: '{"coast_030":{"tasks":[1,null,{}]}}',
      });
      final engine = DailyHuntEngine.restore(
        preferences: prefs,
        packId: 'coast_030',
        pins: _pins,
      );
      expect(engine.refresh(nowEpochMs: null).clockAnomalyDetected, isTrue);
      expect(engine.state.tasks, isEmpty);
      expect(engine.refresh(nowEpochMs: _noon).tasks, hasLength(3));
    });

    test('packs share the watermark but never share daily rewards', () async {
      final prefs = await _preferences();
      final first = _hunt();
      final earned = _finishDay(first, _noon).totalHuntXp;
      expect(await first.save(prefs), isTrue);
      DailyHuntEngine restore(String id) => DailyHuntEngine.restore(
            preferences: prefs,
            packId: id,
            pins: _pins,
          );
      final other = restore('lagoon_030');
      expect(other.refresh(nowEpochMs: _noon - _day).tasks, isEmpty);
      expect(other.state.clockAnomalyDetected, isTrue);
      expect(other.refresh(nowEpochMs: _noon).totalHuntXp, 0);
      expect(await other.save(prefs), isTrue);
      expect(restore('coast_030').state.totalHuntXp, earned);
    });
  });

  group('Trophies', () {
    const evaluator = TrophyEvaluator();
    const progress = TrophyProgress(
      completedPins: 1,
      clearedDistricts: 1,
      crackedSafes: 1,
    );

    test('three simultaneous unlocks advance in FIFO order without overlap', () {
      final events = evaluator.evaluate(
        progress: progress,
        alreadyUnlockedIds: const {},
        nowEpochMs: _noon,
      );
      expect(events.map((event) => event.trophy.id),
          ['first_pin', 'first_district', 'first_safe']);
      final queue = TrophyNotificationQueue();
      addTearDown(queue.dispose);
      final transitions = <String?>[];
      queue.addListener(() => transitions.add(queue.currentEvent?.trophy.id));
      queue.enqueueAll(events);
      expect(transitions, ['first_pin']);
      for (final event in events) {
        expect(queue.isPresenting, isTrue);
        expect(queue.currentEvent, same(event));
        expect(event.unlockedAtEpochMs, _noon);
        queue.completeCurrent();
      }
      queue.completeCurrent();
      expect(queue.isPresenting, isFalse);
      expect(queue.currentEvent, isNull);
      expect(transitions, ['first_pin', 'first_district', 'first_safe', null]);
      queue.enqueueAll(evaluator.evaluate(
        progress: progress,
        alreadyUnlockedIds: events.map((event) => event.trophy.id).toSet(),
        nowEpochMs: _noon + 1,
      ));
      expect(queue.isPresenting, isFalse);
      queue.enqueue(events.first);
      queue.enqueue(events.last);
      expect(queue.currentEvent, same(events.first));
      queue.clear();
      expect(queue.isPresenting, isFalse);
    });

    test('all 16 milestones include the week streak and exact full clear', () {
      final events = evaluator.evaluate(
        progress: const TrophyProgress(
          completedPins: 90,
          clearedDistricts: 6,
          crackedSafes: 10,
          completedRoutes: 20,
          huntStreakDays: 7,
          completionFraction: 1,
        ),
        alreadyUnlockedIds: const {},
        nowEpochMs: _noon,
      );
      expect(events.map((event) => event.trophy.id).toSet(), hasLength(16));
      expect(events.last.trophy.rarity, TrophyRarity.platinum);
      expect(events.map((event) => event.trophy.rarity.hapticPattern).toSet(),
          {'light', 'medium', 'heavy', 'doubleHeavy'});
      final partial = evaluator.evaluate(
        progress: const TrophyProgress(huntStreakDays: 6, completionFraction: 0.999),
        alreadyUnlockedIds: const {'first_hunt', 'hunt_3'},
        nowEpochMs: _noon,
      );
      expect(partial, isEmpty);
    });
  });
}
