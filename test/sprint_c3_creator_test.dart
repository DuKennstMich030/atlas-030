import 'dart:io';
import 'dart:ui' as ui;

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/core/companion/daily_hunt/explorer_rank.dart';
import 'package:atlas_030/core/companion/sharing/share_card_models.dart';
import 'package:atlas_030/main.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/providers/streamer_mode_provider.dart';
import 'package:atlas_030/services/atlas_repository.dart';
import 'package:atlas_030/services/platform_bridge_service.dart';
import 'package:atlas_030/widgets/creator/share_card_canvas.dart';
import 'package:atlas_030/widgets/creator/share_card_sheet.dart';
import 'package:atlas_030/widgets/creator/streamer_crop_overlay.dart';
import 'package:atlas_030/widgets/creator/streamer_hud_toggle.dart';
import 'package:atlas_030/widgets/map/atlas_vector_painter.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:flutter/material.dart';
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
      expect(streamer.effectivePlayerName('   '), 'Küsten-Scout');
      expect(streamer.hudPanelColor(regular), regular);
      expect(streamer.readoutFontSize(10), 10);

      await streamer.toggleStreamerMode();
      expect(streamer.effectivePlayerName('Montana'), 'ATLAS AGENT');
      expect(streamer.hudPanelColor(regular), const Color(0xF5060A14));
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
      final vice = ShareCardDistrictStat.favoriteOf(
        [...pins, _pin('v0', ShareCardDistrictStat.fallbackNameDe)],
        const {},
      );
      expect(vice.nameDe, 'Vice City');
      expect(vice.total, 1);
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

  testWidgets('launcher toggle masks the player and frames 9:16 recordings',
      (tester) async {
    _useViewport(tester, const Size(390, 844));
    final state = await _loadState();
    final streamer = StreamerModeProvider();
    await streamer.load();
    await tester.pumpWidget(AtlasApp(state: state, streamerMode: streamer));

    String? playerName() => tester
        .widget<Text>(find.byKey(const ValueKey('launcher-player-name')))
        .data;
    Color? badgeColor() => (tester
            .widget<Container>(find.byKey(const ValueKey('launcher-page-badge')))
            .decoration! as BoxDecoration)
        .color;
    expect(playerName(), 'Montana');
    expect(badgeColor(), const Color(0xD9070D1A));
    expect(find.byTooltip(StreamerModeProvider.toggleTooltipDe), findsOneWidget);
    expect(find.byKey(StreamerCropOverlay.overlayKey), findsNothing);

    await tester.tap(find.byKey(StreamerHudToggleButton.toggleKey));
    await tester.pump();
    expect(streamer.isStreamerMode, isTrue);
    expect(playerName(), StreamerModeProvider.maskedPlayerName);
    expect(find.text('Montana'), findsNothing);
    expect(badgeColor(), StreamerModeProvider.hudPanelFill);
    expect(
      tester.widget<Material>(find.byKey(const ValueKey('daily-hunt-hud'))).color,
      StreamerModeProvider.hudPanelFill,
    );
    expect(
      find.text('Streamer-Clean-HUD aktiv – private Angaben ausgeblendet.'),
      findsOneWidget,
    );
    await _dismissSnackBars(tester);

    await tester.tap(find.byTooltip('Einstellungen'));
    await _settleRoute(tester);
    final cropGuides = find.byKey(const ValueKey('settings-crop-guides'));
    await tester.ensureVisible(cropGuides);
    await tester.pump();
    await tester.tap(cropGuides);
    await tester.pump();
    expect(streamer.showsCropGuides, isTrue);
    Navigator.pop(tester.element(cropGuides));
    await _settleRoute(tester);

    final overlay = find.byKey(StreamerCropOverlay.overlayKey);
    expect(tester.widget(overlay), isA<IgnorePointer>());
    expect(
      find.descendant(of: overlay, matching: find.byType(RepaintBoundary)),
      findsOneWidget,
    );
    expect(
      tester
          .widget<CustomPaint>(
            find.descendant(of: overlay, matching: find.byType(CustomPaint)),
          )
          .painter,
      isA<NineSixteenGuidePainter>(),
    );

    // Taps pass through the guides, which stay above every route.
    await tester.tap(find.text('Fortschritt'));
    await _settleRoute(tester);
    expect(find.text('GEWICHTETER GESAMTFORTSCHRITT'), findsOneWidget);
    expect(overlay, findsOneWidget);

    await state.flushPendingSaves();
    await streamer.flushPendingSaves();
  });

  testWidgets('map clean HUD scales readouts and shares a discovered spot',
      (tester) async {
    _useViewport(tester, const Size(390, 844));
    final state = await _loadState();
    final streamer = StreamerModeProvider();
    await streamer.load();
    await tester.pumpWidget(AtlasApp(state: state, streamerMode: streamer));
    await tester.tap(find.text('Karte'));
    await _settleRoute(tester);

    double renderedSize(String key) => tester
        .widget<RichText>(find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(RichText),
        ))
        .text
        .style!
        .fontSize!;
    const readouts = [
      'map-coordinate-readout',
      'route-distance-readout',
      'route-eta-readout',
    ];
    final regular = {for (final key in readouts) key: renderedSize(key)};
    expect(regular['map-coordinate-readout'], 10);

    await tester.tap(find.byKey(StreamerHudToggleButton.toggleKey));
    await tester.pump();
    expect(streamer.isStreamerMode, isTrue);
    for (final key in readouts) {
      expect(
        renderedSize(key),
        closeTo(regular[key]! * StreamerModeProvider.readoutScale, 1e-9),
        reason: key,
      );
    }
    await _dismissSnackBars(tester);

    const pinTitle = 'Laternenpier';
    await tester.enterText(find.byType(TextField), pinTitle);
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await _settleRoute(tester);
    final pin = state.searchResults.singleWhere((pin) => pin.title == pinTitle);
    final paint = tester.getRect(find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is AtlasVectorPainter,
    ));
    await tester.tapAt(
      paint.topLeft + Offset(pin.x * paint.width, pin.y * paint.height),
    );
    await _settleRoute(tester);
    expect(renderedSize('pin-coordinate-readout'), closeTo(13.8, 1e-9));

    final shareSpot = find.byKey(const ValueKey('pin-share-card'));
    expect(tester.widget<TextButton>(shareSpot).onPressed, isNull);
    await tester.tap(find.text('Als gefunden markieren'));
    await tester.pump();
    expect(find.text(ShareCardGeneratorSheet.spotEntryLabelDe), findsOneWidget);
    await tester.ensureVisible(shareSpot);
    await tester.pump();
    await tester.tap(shareSpot);
    await _settleRoute(tester);

    final sheet = find.byType(ShareCardGeneratorSheet);
    expect(sheet, findsOneWidget);
    expect(find.byKey(ShareCardCanvas.spotCardKey), findsOneWidget);
    final coordinates =
        projectAtlasWorldCoordinate(Offset(pin.x, pin.y)).formatted;
    expect(
      find.descendant(of: sheet, matching: find.text('KOORD. $coordinates')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ShareCardCanvas.playerBadgeKey),
        matching: find.text(StreamerModeProvider.maskedPlayerName),
      ),
      findsOneWidget,
    );

    await state.flushPendingSaves();
    await streamer.flushPendingSaves();
  });

  testWidgets('clean HUD hides private details across profile, progress and '
      'legal views', (tester) async {
    _useViewport(tester, const Size(390, 844));
    final state = await _loadState();
    final streamer = StreamerModeProvider();
    await streamer.load();
    await streamer.toggleStreamerMode();
    await tester.pumpWidget(AtlasApp(state: state, streamerMode: streamer));

    await tester.tap(find.byTooltip('Profil & Themen'));
    await _settleRoute(tester);
    expect(find.byKey(const ValueKey('profile-name-masked')), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Spielername'), findsNothing);
    final realName = find.textContaining('Montana');
    expect(realName, findsNothing);
    // The profile list builds lazily; check each section once it is on screen.
    final preview = find.textContaining('ATLAS AGENT · ');
    await tester.scrollUntilVisible(
      preview,
      300,
      scrollable: _verticalScrollable(),
    );
    expect(preview, findsOneWidget);
    expect(realName, findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('profile-backup-hidden')),
      300,
      scrollable: _verticalScrollable(),
    );
    expect(realName, findsNothing);
    expect(find.text('JSON kopieren'), findsNothing);
    await tester.tap(find.byTooltip('Zum Taktik-Deck'));
    await _settleRoute(tester);

    await tester.tap(find.text('Fortschritt'));
    await _settleRoute(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('progress-backup-hidden')),
      400,
      scrollable: _verticalScrollable(),
    );
    expect(find.text('Exportieren'), findsNothing);
    await tester.tap(find.byTooltip(ShareCardGeneratorSheet.entryLabelDe));
    await _settleRoute(tester);
    expect(find.byKey(ShareCardCanvas.ringKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ShareCardCanvas.playerBadgeKey),
        matching: find.text(StreamerModeProvider.maskedPlayerName),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Schließen'));
    await _settleRoute(tester);
    await tester.tap(find.byTooltip('Zum Taktik-Deck'));
    await _settleRoute(tester);

    await tester.tap(find.text('Impressum'));
    await _settleRoute(tester);
    expect(
      find.textContaining(
        'Impressum und Kontakt: ${StreamerModeProvider.hiddenNoticeDe}',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('DuKennstMich030'), findsNothing);
    await tester.tap(find.text('Schließen'));
    await _settleRoute(tester);

    await tester.drag(find.byType(PageView), const Offset(-350, 0));
    await _settleRoute(tester);
    await tester.tap(find.text('Über App'));
    await _settleRoute(tester);
    expect(find.textContaining(AppConfig.appVersion), findsNothing);
    expect(
      find.textContaining('Version: ${StreamerModeProvider.hiddenNoticeDe}'),
      findsOneWidget,
    );
    await tester.tap(find.text('Schließen'));
    await _settleRoute(tester);
    await tester.tap(find.text('Share-Card'));
    await _settleRoute(tester);
    expect(find.byType(ShareCardGeneratorSheet), findsOneWidget);
    await tester.tap(find.byTooltip('Schließen'));
    await _settleRoute(tester);

    await tester.drag(find.byType(PageView), const Offset(350, 0));
    await _settleRoute(tester);
    await tester.tap(find.text('Tresor-Codes'));
    await _settleRoute(tester);
    final code = state.codes.first;
    final shareCode = find.byKey(ValueKey('vault-share-card-${code.id}'));
    await tester.ensureVisible(shareCode);
    await tester.pump();
    await tester.tap(shareCode);
    await _settleRoute(tester);
    expect(
      find.descendant(
        of: find.byType(ShareCardGeneratorSheet),
        matching: find.text('CODE ${code.code}'),
      ),
      findsOneWidget,
    );

    await state.flushPendingSaves();
    await streamer.flushPendingSaves();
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

/// Toggle feedback stays on screen for seconds; clear it before the next tap.
Future<void> _dismissSnackBars(WidgetTester tester) async {
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
      .removeCurrentSnackBar();
  await tester.pump();
}

Finder _verticalScrollable() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

void _useViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
