import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/companion/sharing/share_card_models.dart';
import '../../providers/atlas_provider.dart';
import '../../providers/streamer_mode_provider.dart';
import '../../services/platform_bridge_service.dart';
import '../../theme/atlas_theme.dart';
import '../map/map_geometry.dart';
import 'share_card_canvas.dart';

int _epochNowMs() => DateTime.now().millisecondsSinceEpoch;

/// Progress card for the active world; [masked] hides the player name.
ShareCardData buildProgressShareCardData(
  AtlasState state, {
  bool masked = false,
}) {
  final pins = state.pins;
  final completedIds = state.completedPinIds;
  return ShareCardData.progress(
    completedCount: pins.where((pin) => completedIds.contains(pin.id)).length,
    totalCount: pins.length,
    rank: state.explorerRank,
    favoriteDistrict: ShareCardDistrictStat.favoriteOf(pins, completedIds),
    huntStreakDays: state.dailyHuntState.streakDays,
    displayPlayerName: StreamerModeProvider.resolvePlayerName(
      state.playerName,
      masked: masked,
    ),
    themeAccentColor: AtlasColors.accent,
    masked: masked,
  );
}

ShareCardData shareCardDataForPin(ShareCardData progress, AtlasPin pin) =>
    progress.withSpot(
      title: pin.publicTitle,
      categoryDe: pin.categoryLabel,
      districtDe: pin.district,
      formattedCoords:
          projectAtlasWorldCoordinate(Offset(pin.x, pin.y)).formatted,
    );

ShareCardData shareCardDataForCode(ShareCardData progress, AtlasCode code) =>
    progress.withSpot(
      title: code.title,
      categoryDe: 'Tresor-Code',
      districtDe: code.district,
      code: code.code,
    );

/// Renders [boundary] at [pixelRatio] (1080 × 1920 px for the 360 × 640 dp
/// card) and encodes it as PNG. The GPU texture is always released.
Future<Uint8List> captureShareCardPng(
  RenderRepaintBoundary boundary, {
  double pixelRatio = ShareCardLayout.exportPixelRatio,
}) async {
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) throw StateError('PNG encoding returned no data.');
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
  }
}

/// Bottom sheet that previews the 9:16 card and shares it as a PNG.
class ShareCardGeneratorSheet extends StatefulWidget {
  const ShareCardGeneratorSheet({
    super.key,
    required this.progressData,
    this.spotData,
    this.initialMode = ShareCardMode.progressOverview,
    this.bridge = const PlatformBridgeService(),
    this.clock = _epochNowMs,
  });

  static const entryLabelDe = '9:16 Share-Card';
  static const spotEntryLabelDe = '9:16 Fundort-Card teilen';
  static const shareButtonLabelDe = '9:16 Card teilen (1080×1920)';
  static const renderingStatusDe = 'Card wird in 1080 × 1920 px gerendert …';
  static const sharedStatusDe = 'Teilen-Menü geöffnet.';
  static const clipboardStatusDe =
      'Teilen ist hier nicht verfügbar – Zusammenfassung in die Zwischenablage kopiert.';
  static const failedStatusDe =
      'Card konnte nicht geteilt werden. Bitte erneut versuchen.';
  static const sheetKey = ValueKey('share-card-sheet');
  static const shareButtonKey = ValueKey('share-card-share-button');
  static const statusKey = ValueKey('share-card-status');

  final ShareCardData progressData;

  /// Discovered place or vault code; enables the spot layout.
  final ShareCardData? spotData;
  final ShareCardMode initialMode;
  final PlatformBridgeService bridge;

  /// Epoch milliseconds for unique export file names.
  final int Function() clock;

  /// Opens the sheet for the active world, optionally highlighting [pin] or
  /// [code]. Respects the Streamer-Clean-HUD name masking.
  static Future<void> show(
    BuildContext context, {
    AtlasPin? pin,
    AtlasCode? code,
  }) {
    final state = Provider.of<AtlasState>(context, listen: false);
    final masked = StreamerModeProvider.maybeOf(context, listen: false)
            ?.isStreamerMode ??
        false;
    final progress = buildProgressShareCardData(state, masked: masked);
    final spot = pin != null
        ? shareCardDataForPin(progress, pin)
        : code != null && !masked
            ? shareCardDataForCode(progress, code)
            : null;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AtlasColors.background,
      builder: (_) => ShareCardGeneratorSheet(
        progressData: progress,
        spotData: spot,
        initialMode: spot == null
            ? ShareCardMode.progressOverview
            : ShareCardMode.spotHighlight,
      ),
    );
  }

  @override
  State<ShareCardGeneratorSheet> createState() =>
      _ShareCardGeneratorSheetState();
}

class _ShareCardGeneratorSheetState extends State<ShareCardGeneratorSheet> {
  final _shareBoundaryKey = GlobalKey();
  late var _mode = widget.spotData == null
      ? ShareCardMode.progressOverview
      : widget.initialMode;
  var _showSafeZones = false;
  var _busy = false;
  String? _status;
  var _statusIsError = false;

  var _backdropRequested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_backdropRequested) return;
    _backdropRequested = true;
    // Warm the 2027 backdrop so the export rarely captures the fallback.
    precacheImage(
      ResizeImage(
        const AssetImage(AppConfig.heroArtwork2027),
        width: ShareCardCanvas.backdropCacheWidth,
      ),
      context,
      onError: (error, stackTrace) =>
          debugPrint('ATLAS 030 share backdrop unavailable: $error'),
    );
  }

  ShareCardData get _data {
    final spot = widget.spotData;
    return _mode == ShareCardMode.spotHighlight && spot != null
        ? spot
        : widget.progressData;
  }

  @override
  Widget build(BuildContext context) {
    final spot = widget.spotData;
    final status = _status;
    final previewHeight =
        (MediaQuery.sizeOf(context).height * .5).clamp(240.0, 460.0).toDouble();
    return SingleChildScrollView(
      key: ShareCardGeneratorSheet.sheetKey,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '9:16 SHARE-CARD',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Schließen',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Hochformat für Kurzvideos & Storys · 1080 × 1920 px',
            style: TextStyle(color: AtlasColors.muted, fontSize: 12),
          ),
          if (spot != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  key: const ValueKey('share-card-mode-progress'),
                  label: const Text('Fortschritt'),
                  selected: _mode == ShareCardMode.progressOverview,
                  onSelected: _busy
                      ? null
                      : (_) => _setMode(ShareCardMode.progressOverview),
                ),
                ChoiceChip(
                  key: const ValueKey('share-card-mode-spot'),
                  label: Text(spot.isVaultSpot ? 'Tresor-Code' : 'Fundort'),
                  selected: _mode == ShareCardMode.spotHighlight,
                  onSelected: _busy
                      ? null
                      : (_) => _setMode(ShareCardMode.spotHighlight),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: previewHeight,
            child: Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: FittedBox(
                    child: SizedBox.fromSize(
                      size: ShareCardLayout.canvasSize,
                      child: Stack(
                        children: [
                          // The capture covers exactly this 360 × 640 dp card,
                          // independent of the preview scale around it.
                          RepaintBoundary(
                            key: _shareBoundaryKey,
                            child: ShareCardCanvas(data: _data),
                          ),
                          if (_showSafeZones) const ShareCardSafeZoneOverlay(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _showSafeZones,
            onChanged: (value) => setState(() => _showSafeZones = value),
            title: const Text('Safe-Zones anzeigen'),
            subtitle: const Text('Nur in der Vorschau – nicht im Export'),
          ),
          const SizedBox(height: 4),
          FilledButton.icon(
            key: ShareCardGeneratorSheet.shareButtonKey,
            onPressed: _busy ? null : _share,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share),
            label: const Text(ShareCardGeneratorSheet.shareButtonLabelDe),
          ),
          if (status != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                status,
                key: ShareCardGeneratorSheet.statusKey,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _statusIsError
                      ? const Color(0xFFFF8A80)
                      : AtlasColors.muted,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _setMode(ShareCardMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _status = null;
    });
  }

  Future<void> _share() async {
    if (_busy) return;
    final data = _data;
    setState(() {
      _busy = true;
      _statusIsError = false;
      _status = ShareCardGeneratorSheet.renderingStatusDe;
    });
    ShareDispatchResult result;
    try {
      // Capture only after the latest preview frame has been painted.
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _shareBoundaryKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw StateError('Share card preview is not mounted.');
      }
      final png = await captureShareCardPng(boundary);
      result = await widget.bridge.sharePngBytes(
        pngBytes: png,
        fileName: data.fileNameFor(widget.clock()),
        shareText: data.shareTextDe,
        fallbackSummary: data.fallbackSummaryDe,
      );
    } catch (error) {
      debugPrint('ATLAS 030 share card export failed: $error');
      result = ShareDispatchResult.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusIsError = result == ShareDispatchResult.failed;
      _status = switch (result) {
        ShareDispatchResult.shared => ShareCardGeneratorSheet.sharedStatusDe,
        ShareDispatchResult.clipboardFallback =>
          ShareCardGeneratorSheet.clipboardStatusDe,
        ShareDispatchResult.failed => ShareCardGeneratorSheet.failedStatusDe,
      };
    });
  }
}
