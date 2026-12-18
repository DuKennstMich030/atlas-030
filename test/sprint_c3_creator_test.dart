import 'dart:io';
import 'dart:ui' as ui;

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/daily_hunt/explorer_rank.dart';
import 'package:atlas_030/core/companion/sharing/share_card_models.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/providers/streamer_mode_provider.dart';
import 'package:atlas_030/services/platform_bridge_service.dart';
import 'package:atlas_030/widgets/creator/share_card_canvas.dart';
import 'package:atlas_030/widgets/creator/share_card_sheet.dart';
import 'package:atlas_030/widgets/creator/streamer_crop_overlay.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _nativeBridge = PlatformBridgeService.defaultChannel;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StreamerModeProvider', () {
    test('starts off and masks the player only while streaming', () async {
      SharedPreferences.setMockInitialValues({});
      _recordPlatformCalls();
      final streamer = StreamerModeProvider();
      addTearDown(streamer.dispose);
      await streamer.load();

      const regular = Color(0xE60B1222);
      expect(streamer.isStreamerMode, isFalse);
      expect(streamer.showNineSixteenGuides, isFalse);
      expect(streamer.effectivePlayerName('  Montana  '), 'Montana');
      expect(streamer.effectivePlayerName('   '), 'Scout');
      expect(streamer.hudPanelColor(regular), regular);
      expect(streamer.readoutFontSize(10), 10);

      await streamer.toggleStreamerMode();
      expect(streamer.effectivePlayerName('Montana'), 'ATLAS AGENT');
      expect(streamer.hudPanelColor(regular), const Color(0xF214080C));
      expect(streamer.readoutFontSize(10), closeTo(11.5, 1e-9));
    });

    test('persists both switches with a selection click and reloads them',
        () async {
      SharedPreferences.setMockInitialValues({});
      final platform = _recordPlatformCalls();
      final streamer = StreamerModeProvider();
      addTearDown(streamer.dispose);
      await streamer.load();
      var notifications = 0;
      streamer.addListener(() => notifications++);

      await streamer.toggleStreamerMode();
      await streamer.toggleNineSixteenGuides();
      expect(notifications, 2);
      expect(streamer.showsCropGuides, isTrue);
      expect(
        [
          for (final call in platform)
            if (call.method == 'HapticFeedback.vibrate') call.arguments,
        ],
        ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.selectionClick'],
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppConfig.streamerHudPreferenceKey), isTrue);
      expect(prefs.getBool(AppConfig.streamerCropGuidesPreferenceKey), isTrue);

      final reloaded = StreamerModeProvider();
      addTearDown(reloaded.dispose);
      await reloaded.load();
      expect(reloaded.isStreamerMode, isTrue);
      expect(reloaded.showsCropGuides, isTrue);

      await reloaded.toggleStreamerMode();
      // The guides only frame recordings while the clean HUD is on.
      expect(reloaded.showNineSixteenGuides, isTrue);
      expect(reloaded.showsCropGuides, isFalse);
    });

    test('never writes into a newer storage schema', () async {
      SharedPreferences.setMockInitialValues({
        AppConfig.storageSchemaVersionPreferenceKey:
            AppConfig.storageSchemaVersion + 1,
        AppConfig.streamerHudPreferenceKey: true,
      });
      _recordPlatformCalls();
      final streamer = StreamerModeProvider();
      addTearDown(streamer.dispose);
      await streamer.load();
      expect(streamer.isStreamerMode, isTrue);

      await streamer.toggleStreamerMode();
      expect(streamer.isStreamerMode, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppConfig.streamerHudPreferenceKey), isTrue);
      expect(
        prefs.containsKey(AppConfig.streamerCropGuidesPreferenceKey),
        isFalse,
      );
    });

    test('9:16 guides use the largest centered portrait frame', () {
      final handheld = NineSixteenGuidePainter.frameFor(const Size(390, 844));
      expect(handheld.width, 390);
      expect(handheld.height, closeTo(693.33, .01));
      expect(handheld.top, closeTo(75.33, .01));
      expect(
        NineSixteenGuidePainter.frameFor(const Size(1280, 720)),
        const Rect.fromLTWH(437.5, 0, 405, 720),
      );
    });
  });

  group('ShareCardData', () {
    test('favorite district ranks by finds, then share, then name', () {
      final pins = [
        for (var index = 0; index < 4; index++) _pin('n$index', 'Nordhafen'),
        for (var index = 0; index < 2; index++)
          _pin('k$index', 'Korallenbucht'),
        for (var index = 0; index < 2; index++) _pin('a$index', 'Altstadt-Kai'),
        for (var index = 0; index < 2; index++)
          _pin('l$index', 'Lagunen-Insel'),
      ];

      final favorite =
          ShareCardDistrictStat.favoriteOf(pins, {'n0', 'n1', 'k0', 'k1'});
      expect(favorite.nameDe, 'Korallenbucht');
      expect(favorite.percent, 100);

      final tie = ShareCardDistrictStat.favoriteOf(pins, {'l0', 'a1'});
      expect(tie.nameDe, 'Altstadt-Kai');
      expect(tie.percent, 50);

      final none = ShareCardDistrictStat.favoriteOf(pins, {'unbekannt'});
      expect(none.nameDe, 'Altstadt-Kai');
      expect(none.completed, 0);
      expect(none.total, 2);
      final empty = ShareCardDistrictStat.favoriteOf(const [], const {});
      expect(empty.nameDe, ShareCardDistrictStat.fallbackNameDe);
      expect(empty.total, 0);
    });

    test('progress card formats KPIs, captions and file names in German', () {
      final rank = ExplorerRank.fromXp(3250);
      final data = _sampleProgress(
        displayPlayerName: StreamerModeProvider.maskedPlayerName,
      );

      expect(data.completionLabelDe, '42,2 %');
      expect(data.rankPillDe, 'RANG 7 · ${rank.titleDe}');
      expect(
        [for (final kpi in data.kpis) '${kpi.labelDe}: ${kpi.valueDe}'],
        [
          'GESAMT-FORTSCHRITT: 42,2 % · 38 / 90 Orte',
          'EXPLORER-RANG: Rang 7 · 3.250 XP',
          'LIEBLINGSBEZIRK: Korallenbucht · 60 %',
          'JAGD-STREAK: 4 Tage Serie',
        ],
      );
      expect(
        data.shareTextDe,
        'Mein ATLAS 030 Fortschritt: 42,2 % entdeckt · Rang 7 '
        '${rank.titleDe} · Lieblingsbezirk Korallenbucht · 4 Tage Serie '
        '#ATLAS030',
      );
      expect(data.fallbackSummaryDe, contains('ATLAS AGENT · RANG 7'));
      expect(data.fallbackSummaryDe, contains('JAGD-STREAK: 4 Tage Serie'));
      expect(
        data.fileNameFor(1700000000000),
        'atlas030_fortschritt_1700000000000.png',
      );
    });

    test('percentages never claim completion early', () {
      ShareCardData progress(int completed, int total) => ShareCardData.progress(
            completedCount: completed,
            totalCount: total,
            rank: ExplorerRank.fromXp(0),
            favoriteDistrict: const ShareCardDistrictStat(
              nameDe: 'Nordhafen',
              completed: 0,
              total: 0,
            ),
            huntStreakDays: 1,
            displayPlayerName: 'Montana',
          );

      expect(formatShareCardPercentDe(99.96), '99,9 %');
      expect(formatShareCardPercentDe(100), '100 %');
      expect(formatShareCardPercentDe(-3), '0,0 %');
      expect(formatShareCardPercentDe(double.nan), '0,0 %');
      expect(wholeShareCardPercent(99.6), 99);
      expect(wholeShareCardPercent(100), 100);
      expect(progress(0, 0).completionLabelDe, '0,0 %');
      expect(progress(0, 0).isComplete, isFalse);
      expect(progress(95, 90).completionLabelDe, '100 %');
      expect(progress(90, 90).isComplete, isTrue);
      expect(progress(1, 3).streakDe, '1 Tag Serie');
    });

    test('spot cards show coordinates or the vault code', () {
      final progress = _sampleProgress();
      final spot = _sampleSpot(progress);
      expect(spot.showsSpot, isTrue);
      expect(spot.spotReadoutDe, 'KOORD. 120, -40');
      expect(
        spot.shareTextDe,
        'Fundort entdeckt: Laternenpier · Sehenswürdigkeit · Nordhafen · '
        'KOORD. 120, -40 #ATLAS030',
      );
      expect(spot.fileNameFor(5), 'atlas030_fundort_5.png');

      final vault = progress.withSpot(
        title: 'Hafentresor',
        categoryDe: 'Tresor-Code',
        districtDe: 'Industrie-Pier',
        code: 'TIDE-041',
      );
      expect(vault.isVaultSpot, isTrue);
      expect(vault.spotReadoutDe, 'CODE TIDE-041');
      expect(vault.shareTextDe, startsWith('Tresor geknackt: Hafentresor'));
      expect(vault.fallbackSummaryDe, contains('TRESOR-CODE: Hafentresor'));
      expect(parseAtlasAccentHex('#42d3c5'), const Color(0xFF42D3C5));
      expect(parseAtlasAccentHex('42D3C5'), isNull);
    });
  });

  group('PlatformBridgeService', () {
    final png = Uint8List.fromList([137, 80, 78, 71]);
    Future<ShareDispatchResult> share() =>
        const PlatformBridgeService().sharePngBytes(
          pngBytes: png,
          fileName: 'atlas030_fortschritt_1.png',
          shareText: 'Mein Fortschritt #ATLAS030',
          fallbackSummary: 'ATLAS 030 · Zusammenfassung',
        );

    test('hands bytes, file name and caption to the native share sheet',
        () async {
      final platform = _recordPlatformCalls();
      final calls = _mockNativeBridge((call) async => true);

      expect(await share(), ShareDispatchResult.shared);
      final call = calls.single;
      expect(call.method, 'sharePngBytes');
      final arguments = call.arguments as Map<Object?, Object?>;
      expect(arguments['bytes'], png);
      expect(arguments['fileName'], 'atlas030_fortschritt_1.png');
      expect(arguments['text'], 'Mein Fortschritt #ATLAS030');
      expect(_clipboardTexts(platform), isEmpty);
    });

    test('copies the summary when no native handler exists', () async {
      final platform = _recordPlatformCalls();
      expect(await share(), ShareDispatchResult.clipboardFallback);
      expect(_clipboardTexts(platform), ['ATLAS 030 · Zusammenfassung']);
    });

    test('copies the summary when the native share sheet fails', () async {
      final platform = _recordPlatformCalls();
      _mockNativeBridge(
        (call) async => throw PlatformException(code: 'no_view_controller'),
      );
      expect(await share(), ShareDispatchResult.clipboardFallback);
      expect(_clipboardTexts(platform), ['ATLAS 030 · Zusammenfassung']);
    });

    test('reports a failure when the clipboard is unavailable too', () async {
      _recordPlatformCalls(failClipboard: true);
      _mockNativeBridge(
        (call) async => throw PlatformException(code: 'io_error'),
      );
      expect(await share(), ShareDispatchResult.failed);
    });
  });

  group('ShareCardCanvas', () {
    testWidgets('keeps every text and icon inside the 9:16 content band',
        (tester) async {
      _useViewport(tester, const Size(360, 640));
      final progress = _sampleProgress(
        displayPlayerName: StreamerModeProvider.maskedPlayerName,
      );
      final spot = progress.withSpot(
        title: 'Leuchtfeuer am Altstadt-Kai mit einem sehr langen Namen',
        categoryDe: 'Sehenswürdigkeit',
        districtDe: 'Altstadt-Kai',
        formattedCoords: '-1250, 3400',
      );

      for (final data in [progress, spot]) {
        await tester.pumpWidget(
          Align(
            alignment: Alignment.topLeft,
            child: ShareCardCanvas(data: data),
          ),
        );
        expect(tester.takeException(), isNull);
        for (final (key, zone) in const [
          (ShareCardCanvas.headerZoneKey, ShareCardLayout.header),
          (ShareCardCanvas.heroZoneKey, ShareCardLayout.hero),
          (ShareCardCanvas.kpiZoneKey, ShareCardLayout.kpiGrid),
          (ShareCardCanvas.footerZoneKey, ShareCardLayout.footer),
        ]) {
          expect(tester.getRect(find.byKey(key)), zone);
        }
        final glyphs = find.byType(RichText).evaluate().toList();
        expect(glyphs, isNotEmpty);
        for (final element in glyphs) {
          final box = element.renderObject! as RenderBox;
          final rect = MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          );
          expect(
            _within(rect, ShareCardLayout.contentBand),
            isTrue,
            reason: '${(element.widget as RichText).text.toPlainText()} at $rect '
                'leaves the 9:16 content band',
          );
        }
        expect(
          find.descendant(
            of: find.byKey(ShareCardCanvas.playerBadgeKey),
            matching: find.text(StreamerModeProvider.maskedPlayerName),
          ),
          findsOneWidget,
        );
      }

      // The last pumped card is the spot layout; the ring belongs to progress.
      expect(find.byKey(ShareCardCanvas.spotCardKey), findsOneWidget);
      expect(find.text('KOORD. -1250, 3400'), findsOneWidget);
      await tester.pumpWidget(ShareCardCanvas(data: progress));
      final ring = tester.widget<CustomPaint>(
        find
            .descendant(
              of: find.byKey(ShareCardCanvas.ringKey),
              matching: find.byType(CustomPaint),
            )
            .first,
      );
      expect(
        (ring.painter! as ShareProgressRingPainter).fraction,
        closeTo(38 / 90, 1e-9),
      );
    });

    testWidgets('exports a 1080 × 1920 PNG', (tester) async {
      _useViewport(tester, const Size(360, 640));
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: boundaryKey,
            child: ShareCardCanvas(data: _sampleProgress()),
          ),
        ),
      );
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;

      final png = (await tester.runAsync(() => captureShareCardPng(boundary)))!;
      expect(_pngSize(png), const Size(1080, 1920));
    });

    testWidgets('releases the captured GPU image after encoding',
        (tester) async {
      final image = (await tester.runAsync(
        () => createTestImage(width: 9, height: 16, cache: false),
      ))!;
      final boundary = _CapturingBoundary(image);

      final png = (await tester.runAsync(() => captureShareCardPng(boundary)))!;
      expect(boundary.requestedPixelRatio, 3);
      expect(_pngSize(png), const Size(9, 16));
      expect(image.debugDisposed, isTrue);
    });
  });

  testWidgets('share sheet exports the previewed card to the native sheet',
      (tester) async {
    _useViewport(tester, const Size(390, 844));
    final calls = _mockNativeBridge((call) async => true);
    final progress = _sampleProgress();
    final spot = _sampleSpot(progress);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShareCardGeneratorSheet(
            progressData: progress,
            spotData: spot,
            initialMode: ShareCardMode.spotHighlight,
            clock: () => 42,
          ),
        ),
      ),
    );
    expect(find.byKey(ShareCardCanvas.spotCardKey), findsOneWidget);
    expect(find.text('Fundort'), findsOneWidget);

    final safeZones = find.text('Safe-Zones anzeigen');
    await tester.ensureVisible(safeZones);
    await tester.tap(safeZones);
    await tester.pump();
    expect(find.text(ShareCardSafeZoneOverlay.topLabelDe), findsOneWidget);
    final captured = find.byWidgetPredicate(
      (widget) => widget is RepaintBoundary && widget.child is ShareCardCanvas,
    );
    expect(captured, findsOneWidget);
    expect(
      find.descendant(
        of: captured,
        matching: find.text(ShareCardSafeZoneOverlay.topLabelDe),
      ),
      findsNothing,
    );

    final shareButton = find.byKey(ShareCardGeneratorSheet.shareButtonKey);
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(find.text(ShareCardGeneratorSheet.renderingStatusDe), findsOneWidget);
    await _pumpUntil(tester, () => calls.isNotEmpty);
    await tester.pump();

    final arguments = calls.single.arguments as Map<Object?, Object?>;
    expect(arguments['fileName'], 'atlas030_fundort_42.png');
    expect(arguments['text'], spot.shareTextDe);
    expect(_pngSize(arguments['bytes']! as Uint8List), const Size(1080, 1920));
    expect(find.text(ShareCardGeneratorSheet.sharedStatusDe), findsOneWidget);
  });

  test('lib/ stays free of blur filters and deprecated opacity calls', () {
    const banned = [
      'BackdropFilter',
      'ImageFilter.blur',
      'MaskFilter.blur',
      '.withOpacity(',
    ];
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final pattern in banned) {
        if (source.contains(pattern)) offenders.add('${file.path}: $pattern');
      }
    }
    expect(offenders, isEmpty);
  });
}

class _CapturingBoundary extends RenderRepaintBoundary {
  _CapturingBoundary(this.image);

  final ui.Image image;
  double? requestedPixelRatio;

  @override
  Future<ui.Image> toImage({double pixelRatio = 1.0}) async {
    requestedPixelRatio = pixelRatio;
    return image;
  }
}

AtlasPin _pin(String id, String district) => AtlasPin(
      id: id,
      title: 'Ort $id',
      district: district,
      category: 'landmark',
      x: .5,
      y: .5,
      chapterMin: 1,
      missable: false,
      tip: '',
    );

ShareCardData _sampleProgress({String displayPlayerName = 'Montana'}) =>
    ShareCardData.progress(
      completedCount: 38,
      totalCount: 90,
      rank: ExplorerRank.fromXp(3250),
      favoriteDistrict: const ShareCardDistrictStat(
        nameDe: 'Korallenbucht',
        completed: 6,
        total: 10,
      ),
      huntStreakDays: 4,
      displayPlayerName: displayPlayerName,
      themeAccentColor: const Color(0xFF1DE9B6),
    );

ShareCardData _sampleSpot(ShareCardData progress) => progress.withSpot(
      title: 'Laternenpier',
      categoryDe: 'Sehenswürdigkeit',
      districtDe: 'Nordhafen',
      formattedCoords: '120, -40',
    );

/// Width and height from the PNG IHDR chunk.
Size _pngSize(Uint8List png) {
  expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
  final header = ByteData.sublistView(png, 16, 24);
  return Size(
    header.getUint32(0).toDouble(),
    header.getUint32(4).toDouble(),
  );
}

bool _within(Rect inner, Rect outer) =>
    inner.left >= outer.left - .01 &&
    inner.top >= outer.top - .01 &&
    inner.right <= outer.right + .01 &&
    inner.bottom <= outer.bottom + .01;

/// Records haptics and clipboard traffic on the platform channel.
List<MethodCall> _recordPlatformCalls({bool failClipboard = false}) {
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    calls.add(call);
    if (failClipboard && call.method == 'Clipboard.setData') {
      throw PlatformException(code: 'clipboard_unavailable');
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

List<String?> _clipboardTexts(List<MethodCall> platform) => [
      for (final call in platform)
        if (call.method == 'Clipboard.setData')
          (call.arguments as Map<Object?, Object?>)['text'] as String?,
    ];

/// Stands in for the Android/iOS handler of the share bridge channel.
List<MethodCall> _mockNativeBridge(
  Future<Object?> Function(MethodCall call) handler,
) {
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_nativeBridge, (call) {
    calls.add(call);
    return handler(call);
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_nativeBridge, null));
  return calls;
}

/// PNG export runs on the engine, so it needs real time between frames.
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var attempt = 0; attempt < 400 && !done(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump();
  }
  expect(done(), isTrue, reason: 'The share card export did not finish.');
}

void _useViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
