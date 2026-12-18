import 'dart:math' as math;

import 'package:atlas_030/config/app_config.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/providers/streamer_mode_provider.dart';
import 'package:atlas_030/theme/atlas_theme.dart';
import 'package:atlas_030/widgets/safe_keypad.dart';
import 'package:flutter/foundation.dart';
import 'package:atlas_030/widgets/common/atlas_artwork_view.dart';
import 'package:atlas_030/widgets/companion/companion_widgets.dart';
import 'package:atlas_030/widgets/creator/share_card_sheet.dart';
import 'package:atlas_030/widgets/creator/streamer_hud_toggle.dart';
import 'package:atlas_030/widgets/map/atlas_geometry_cache.dart';
import 'package:atlas_030/widgets/map/atlas_map_palette.dart';
import 'package:atlas_030/widgets/map/atlas_vector_painter.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class AtlasMapScreen extends StatelessWidget {
  /// The opaque bottom navigation docks directly below the radar drawer.
  static const _mapNavReserve = kBottomNavHeight;

  const AtlasMapScreen({
    super.key,
    required this.isActive,
    this.focusRequest = 0,
    this.targetPinId,
  });

  final bool isActive;
  final int focusRequest;
  final String? targetPinId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final pins = state.searchResults;
    final radarPins = state.radarPins;
    final completed = state.completedPinIds;
    final spoilerLevel = state.mapSpoilerLevel;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final clean = StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false;
    final sections = state.sections;
    final hideCompleted = state.hideCompleted;

    return Scaffold(
      backgroundColor: AtlasMapPalette.ocean,
      appBar: clean ? null : AppBar(
        titleSpacing: 10,
        title: _MapSearchField(query: state.query, onChanged: state.setQuery),
        actions: [
          IconButton(
            key: const ValueKey('map-hide-completed'),
            tooltip: hideCompleted ? 'Erledigte einblenden' : 'Erledigte ausblenden',
            isSelected: hideCompleted,
            onPressed: () {
              atlasSelectionHaptic();
              state.setHideCompleted(!hideCompleted);
            },
            icon: const Icon(Icons.visibility_outlined),
            selectedIcon: const Icon(
              Icons.visibility_off_outlined,
              color: AtlasColors.accent,
            ),
          ),
          const StreamerHudToggleButton(),
          IconButton(
            tooltip: 'Karte filtern',
            onPressed: () => showAtlasMapFilterSheet(context),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        top: clean,
        child: Column(
          children: [
            if (!clean && !keyboardOpen)
              Container(
                color: AtlasColors.background,
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final section in <String?>[null, ...sections])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          showCheckmark: false,
                          selected: state.section == section && state.hiddenCategories.isEmpty,
                          label: Text(section ?? 'Alle'),
                          onSelected: (_) {
                            atlasSelectionHaptic();
                            state.setSection(section);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.zero,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _AtlasMapCanvas(
                        key: ObjectKey(state.pins),
                        clean: clean,
                        focusRequest: focusRequest,
                        pins: pins,
                        activeSafehouse: state.activeSafehouse,
                        selectedPinId: state.selectedPin?.id,
                        radarPinIds: radarPins.map((pin) => pin.id).toSet(),
                        completedPinIds: completed,
                        shieldedPinIds: {
                          for (final pin in pins)
                            if (pin.isShieldedAt(
                              spoilerLevel,
                              completed: completed.contains(pin.id),
                            ))
                              pin.id,
                        },
                        showRegionLabels: state.activeCustomMapImageBytes == null,
                        isActive: isActive,
                        targetPinId: targetPinId,
                        onViewportCenterChanged: state.setViewportCenter,
                        onPinSelected: (pin) {
                          state.selectPin(pin);
                          if (pin != null) {
                            showPinDetails(context, state, pin);
                          }
                        },
                        onSafehouseSelected: state.setActiveSafehouse,
                      ),
                      if (state.isLoading)
                        const Center(
                          child: CircularProgressIndicator(
                            color: AtlasMapPalette.accent,
                          ),
                        )
                      else if (state.error != null)
                        _MapStateMessage(
                          message:
                              'Kartendaten konnten nicht geladen werden.',
                          detail: 'Versuche es später erneut.',
                        )
                      else if (pins.isEmpty)
                        const _MapStateMessage(
                          message: 'Keine Orte für diese Auswahl.',
                          detail: 'Passe Suche oder Filter an.',
                        ),
                      if (clean)
                        const Positioned(
                          right: 10, top: 10,
                          child: StreamerHudToggleButton(panelColor: AtlasColors.scrim),
                        )
                      else if (!keyboardOpen) ...[
                        Positioned(
                          left: 10,
                          top: 10,
                          child: _MapStatusChip(
                            key: const ValueKey('map-discovered-pill'),
                            icon: Icons.task_alt,
                            text: '${state.discoveredPinCount} / '
                                '${state.pins.length} ENTDECKT',
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: _StoryShieldPill(
                            chapter: state.activeChapter,
                            onPressed: () => _showChapterPicker(context),
                          ),
                        ),
                      ],
                      if (!clean && !keyboardOpen) Positioned(
                        right: 10,
                        bottom: 10,
                        child: _SpoilerShieldToggle(
                          level: spoilerLevel,
                          onPressed: () =>
                              state.setMapSpoilerLevel(spoilerLevel.next),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!clean && !keyboardOpen)
              _RadarDrawer(state: state, radarPins: radarPins),
            if (!clean && !keyboardOpen)
              const ColoredBox(
                color: AtlasColors.background,
                child: SizedBox(height: _mapNavReserve, width: double.infinity),
              ),
          ],
        ),
      ),
    );
  }

  static void _showChapterPicker(BuildContext context) {
    atlasSelectionHaptic();
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Consumer<AtlasState>(
        builder: (context, state, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('STORY-SHIELD', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                const Text(
                  'Orte späterer Kapitel bleiben verborgen. '
                  'Wähle dein aktuelles Kapitel.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (var chapter = 1; chapter <= 5; chapter++)
                      ChoiceChip(
                        key: ValueKey('story-shield-chapter-$chapter'),
                        showCheckmark: false,
                        label: Text('Kap. $chapter'),
                        selected: state.spoilerShieldEnabled &&
                            state.activeChapter == chapter,
                        onSelected: (_) {
                          atlasSelectionHaptic();
                          state.setActiveChapter(chapter);
                          Navigator.pop(context);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showAtlasMapFilterSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _MapFilterSheet(),
    );

class _AtlasMapCanvas extends StatefulWidget {
  const _AtlasMapCanvas({
    super.key,
    required this.clean,
    required this.focusRequest,
    required this.pins,
    required this.activeSafehouse,
    required this.selectedPinId,
    required this.radarPinIds,
    required this.completedPinIds,
    required this.shieldedPinIds,
    required this.showRegionLabels,
    required this.isActive,
    required this.targetPinId,
    required this.onViewportCenterChanged,
    required this.onPinSelected,
    required this.onSafehouseSelected,
  });

  final List<AtlasPin> pins;
  final bool clean;
  final int focusRequest;
  final AtlasSafehouse? activeSafehouse;
  final String? selectedPinId;
  final Set<String> radarPinIds;
  final Set<String> completedPinIds;
  final Set<String> shieldedPinIds;

  /// Region names belong to the bundled HD map, not to custom pack images.
  final bool showRegionLabels;
  final bool isActive;
  final String? targetPinId;
  final void Function(double x, double y) onViewportCenterChanged;
  final ValueChanged<AtlasPin?> onPinSelected;
  final ValueChanged<String?> onSafehouseSelected;

  @override
  State<_AtlasMapCanvas> createState() => _AtlasMapCanvasState();
}

class _AtlasMapCanvasState extends State<_AtlasMapCanvas>
    with SingleTickerProviderStateMixin {
  static const _crosshairRadius = 24.0;

  late final AtlasGeometryCache _geometryCache;
  final TransformationController _transformationController =
      TransformationController();
  late final AnimationController _zoomController;
  late Animation<Matrix4> _zoomAnimation;
  double _scale = 1;
  Size _viewportSize = Size.zero;

  /// The square 1:1 map; it covers the viewport at scale 1 and opens fitted.
  Size _contentSize = Size.zero;
  double _minScale = .85;
  bool _targetApplied = false;
  bool _centered = false;
  List<AtlasMapPoint> _focusCandidates = const [];
  String? _crosshairPinId;

  /// Last tapped pin; panning hands the label back to the crosshair.
  String? _tappedLocationId;

  @override
  void initState() {
    super.initState();
    final districts = <String, List<AtlasPin>>{};
    for (final pin in context.read<AtlasState>().pins) {
      (districts[pin.district] ??= []).add(pin);
    }
    _geometryCache = AtlasGeometryCache(regions: {
      for (final entry in districts.entries)
        entry.key.toUpperCase(): districtCenter(entry.value),
    });
    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )
      ..addListener(() => _transformationController.value = _zoomAnimation.value)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _commitViewportCenter();
      });
    _transformationController.addListener(_updateTransform);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _commitViewportCenter();
    });
  }

  @override
  void didUpdateWidget(_AtlasMapCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusRequest != widget.focusRequest ||
        oldWidget.targetPinId != widget.targetPinId) {
      _targetApplied = false;
      _tappedLocationId = null;
    }
  }

  @override
  void dispose() {
    _zoomController.dispose();
    _geometryCache.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = _geometryCache.resolvePoints(
      pins: widget.pins,
      safehouse: widget.activeSafehouse,
      selectedPinId: widget.selectedPinId,
      radarPinIds: widget.radarPinIds,
      completedPinIds: widget.completedPinIds,
      shieldedPinIds: widget.shieldedPinIds,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (viewport.isEmpty) return const SizedBox.shrink();
        final side = math.max(viewport.width, viewport.height);
        final content = Size.square(side);
        _viewportSize = viewport;
        _contentSize = content;
        _minScale = math.min(.85, math.min(viewport.width, viewport.height) / side);
        if (!_targetApplied && widget.targetPinId != null) {
          // Projected points keep a shielded target inside its search circle.
          final target = points.where((point) =>
              point.kind == AtlasMapPointKind.pin && point.id == widget.targetPinId);
          if (target.isNotEmpty) {
            _targetApplied = true;
            _centered = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _animateZoomToPoint(Offset(target.first.x, target.first.y), 2.8);
              }
            });
          }
        }
        if (!_centered && !viewport.isEmpty) {
          _centered = true;
          // Open on the whole 1:1 map, centered in the viewport.
          final fit = math.min(viewport.width, viewport.height) / side;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _transformationController.value.isIdentity()) {
              _transformationController.value =
                  Matrix4.diagonal3Values(fit, fit, 1)
                    ..setTranslationRaw(
                      (viewport.width - side * fit) / 2,
                      (viewport.height - side * fit) / 2,
                      0,
                    );
            }
          });
        }
        final clusters = _geometryCache.resolveClusters(
          points,
          zoomBucket: atlasMapZoomBucket(_scale),
        );
        final regionLabels = widget.showRegionLabels
            ? _geometryCache.resolveRegionLabels(content, scale: _scale)
            : const <AtlasMapLabel>[];
        final clusteredIds = {
          for (final cluster in clusters)
            for (final point in cluster.points) point.id,
        };
        final visiblePoints = points.where((point) => !clusteredIds.contains(point.id)).toList();
        _focusCandidates = visiblePoints;
        _crosshairPinId = _crosshairHit();
        final focusId = _tappedLocationId ?? _crosshairPinId;
        final focusPoint = visiblePoints.where((point) => point.id == focusId).firstOrNull;

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: TickerMode(
                enabled: widget.isActive,
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: _minScale,
                  maxScale: 6,
                  boundaryMargin: EdgeInsets.all(side),
                  constrained: false,
                  clipBehavior: Clip.hardEdge,
                  onInteractionStart: (_) => _zoomController.stop(),
                  onInteractionUpdate: (details) {
                    if (_tappedLocationId != null &&
                        details.focalPointDelta != Offset.zero) {
                      setState(() => _tappedLocationId = null);
                    }
                  },
                  onInteractionEnd: (_) => _commitViewportCenter(),
                  child: SizedBox.fromSize(
                    size: content,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const RepaintBoundary(child: MapArtwork()),
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: AtlasVectorPainter(
                              points: visiblePoints,
                              clusters: clusters,
                              regionLabels: regionLabels,
                              scale: _scale,
                              selectedPinId: widget.selectedPinId,
                              focusedPinId: focusId,
                            ),
                          ),
                        ),
                        if (widget.selectedPinId != null)
                          RepaintBoundary(
                            child: _SelectedPinPulse(
                              points: points,
                              selectedPinId: widget.selectedPinId!,
                              scale: _scale,
                            ),
                          ),
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (details) => _selectNearest(
                              details.localPosition,
                              visiblePoints,
                              clusters,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!widget.clean && focusPoint != null)
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _transformationController,
                  builder: (context, _) => _positionFocusLabel(focusPoint),
                ),
              ),
            if (!widget.clean) const IgnorePointer(
              child: Center(
                child: Icon(Icons.add, size: 22, color: Color(0xBBE6F5FF)),
              ),
            ),
            if (!widget.clean) Positioned(
              left: 10,
              bottom: 10,
              child: _MapHudPanel(
                radius: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Verkleinern',
                      onPressed: () => _zoomBy(.75),
                      icon: const Icon(Icons.remove),
                      color: AtlasMapPalette.text,
                    ),
                    IconButton(
                      tooltip: 'Vergrößern',
                      onPressed: () => _zoomBy(1.4),
                      icon: const Icon(Icons.add),
                      color: AtlasMapPalette.text,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Offset _toViewport(AtlasMapPoint point) {
    final matrix = _transformationController.value;
    final scale = matrix.getMaxScaleOnAxis();
    return Offset(
      point.x * _contentSize.width * scale + matrix.storage[12],
      point.y * _contentSize.height * scale + matrix.storage[13],
    );
  }

  Widget _positionFocusLabel(AtlasMapPoint point) {
    final anchor = _toViewport(point);
    if (!(Offset.zero & _viewportSize).contains(anchor)) {
      return const SizedBox.shrink();
    }
    const maxWidth = 220.0;
    final half = math.min(maxWidth / 2 + atlasLabelEdgeInset, _viewportSize.width / 2);
    final above = anchor.dy >= 72;
    return Stack(
      children: [
        Positioned(
          left: anchor.dx.clamp(half, math.max(half, _viewportSize.width - half)).toDouble(),
          top: above ? anchor.dy - 20 : anchor.dy + 20,
          child: FractionalTranslation(
            translation: Offset(-.5, above ? -1 : 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: _PinFocusLabel(point: point),
            ),
          ),
        ),
      ],
    );
  }

  String? _crosshairHit() {
    if (_contentSize.isEmpty || _viewportSize.isEmpty) return null;
    final center = _transformationController.toScene(_viewportSize.center(Offset.zero));
    final hit = nearestAtlasMapPoint(_focusCandidates, center, _contentSize);
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if (hit == null ||
        !isAtlasMapHitWithinTouchTarget(hit, scale: scale, radius: _crosshairRadius)) {
      return null;
    }
    return _focusCandidates[hit.index].id;
  }

  void _updateTransform() {
    if (_contentSize.isEmpty) return;
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if (atlasMapZoomBucket(_scale) != atlasMapZoomBucket(scale) ||
        (scale - _scale).abs() >= .008 ||
        _crosshairHit() != _crosshairPinId) {
      setState(() => _scale = scale);
    }
  }

  Offset _normalizedCenter() {
    final center = _transformationController.toScene(_viewportSize.center(Offset.zero));
    return Offset(
      (center.dx / _contentSize.width).clamp(0.0, 1.0).toDouble(),
      (center.dy / _contentSize.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  void _commitViewportCenter() {
    if (_contentSize.isEmpty) return;
    final center = _normalizedCenter();
    widget.onViewportCenterChanged(center.dx, center.dy);
  }

  void _zoomBy(double factor) {
    final nextScale = (_scale * factor).clamp(_minScale, 6).toDouble();
    _animateZoomToPoint(_normalizedCenter(), nextScale);
  }

  void _animateZoomToPoint(Offset center, double targetScale) {
    final viewport = _viewportSize;
    final begin = Matrix4.copy(_transformationController.value);
    final width = _contentSize.width * targetScale;
    final height = _contentSize.height * targetScale;
    double translate(double anchor, double extent, double viewport) =>
        extent <= viewport ? (viewport - extent) / 2 : viewport / 2 - anchor * extent;
    final end = Matrix4.identity()
      ..setTranslationRaw(translate(center.dx, width, viewport.width),
          translate(center.dy, height, viewport.height), 0)
      ..scaleByDouble(targetScale, targetScale, targetScale, 1);
    _zoomAnimation = Matrix4Tween(begin: begin, end: end).animate(
      _zoomController.drive(CurveTween(curve: Curves.easeOutCubic)),
    );
    _zoomController.forward(from: 0);
  }

  void _selectNearest(
    Offset position,
    List<AtlasMapPoint> points,
    List<AtlasMapCluster> clusters,
  ) {
    final size = _contentSize;
    final cluster = nearestAtlasMapCluster(
      clusters,
      position,
      size,
      scale: _scale,
      radius: 22,
    );
    final hit = nearestAtlasMapPoint(points, position, size);
    if (cluster != null &&
        (hit == null || hit.distanceSquared >=
            (Offset(cluster.x * size.width, cluster.y * size.height) - position).distanceSquared)) {
      _animateZoomToPoint(
        Offset(cluster.x, cluster.y),
        atlasMapZoomBucket(_scale) == 0 ? 1.65 : 2.5,
      );
      return;
    }
    if (hit != null && isAtlasMapHitWithinTouchTarget(hit, scale: _scale, radius: 22)) {
      final point = points[hit.index];
      setState(() => _tappedLocationId = point.id);
      if (point.kind == AtlasMapPointKind.pin) {
        widget.onPinSelected(widget.pins.firstWhere((pin) => pin.id == point.id));
      } else {
        widget.onSafehouseSelected(point.id);
      }
      return;
    }
    setState(() => _tappedLocationId = null);
    widget.onPinSelected(null);
  }
}

/// Caption for the focused pin.
class _PinFocusLabel extends StatelessWidget {
  const _PinFocusLabel({required this.point});

  final AtlasMapPoint point;

  @override
  Widget build(BuildContext context) {
    final safehouse = point.kind == AtlasMapPointKind.safehouse;
    final color = safehouse
        ? AtlasMapPalette.accent
        : atlasPinCategoryColor(point.category);
    final subtitle = [
      safehouse ? 'Unterschlupf' : atlasPinCategoryLabel(point.category),
      if (point.district.isNotEmpty) point.district,
      if (point.isShielded) 'Such-Kreis',
    ].join(' · ');
    return DecoratedBox(
      key: const ValueKey('map-focus-label'),
      decoration: BoxDecoration(
        color: const Color(0xEB070709),
        borderRadius: BorderRadius.circular(6),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              point.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AtlasMapPalette.text,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedPinPulse extends StatefulWidget {
  const _SelectedPinPulse({
    required this.points,
    required this.selectedPinId,
    required this.scale,
  });

  final List<AtlasMapPoint> points;
  final String selectedPinId;
  final double scale;

  @override
  State<_SelectedPinPulse> createState() => _SelectedPinPulseState();
}

class _SelectedPinPulseState extends State<_SelectedPinPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SelectedPinPulsePainter(
          points: widget.points,
          selectedPinId: widget.selectedPinId,
          scale: widget.scale,
          controller: _controller,
        ),
      );
}

class _SelectedPinPulsePainter extends CustomPainter {
  _SelectedPinPulsePainter({
    required this.points,
    required this.selectedPinId,
    required this.scale,
    required this.controller,
  }) : super(repaint: controller);

  final List<AtlasMapPoint> points;
  final String selectedPinId;
  final double scale;
  final Animation<double> controller;

  @override
  void paint(Canvas canvas, Size size) {
    AtlasMapPoint? point;
    for (final item in points) {
      if (item.id == selectedPinId) {
        point = item;
        break;
      }
    }
    if (point == null) return;
    final phase = controller.value;
    final center = Offset(point.x * size.width, point.y * size.height);
    if (point.isShielded) {
      // Selected-gold pulse breathing on the edge of the search circle.
      final base = atlasSearchCircleRadius * size.width;
      canvas.drawCircle(
        center,
        base * (1 + phase * .14),
        Paint()
          ..color = atlasSelectedGold.withValues(alpha: (1 - phase) * .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 / scale,
      );
      return;
    }
    final radius = 8 + phase * 14;
    canvas.drawCircle(
      Offset(point.x * size.width, point.y * size.height),
      radius / scale,
      Paint()
        ..color = AtlasMapPalette.accent.withValues(alpha: 1 - phase)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / scale,
    );
  }

  @override
  bool shouldRepaint(covariant _SelectedPinPulsePainter oldDelegate) =>
      points != oldDelegate.points ||
      selectedPinId != oldDelegate.selectedPinId ||
      scale != oldDelegate.scale ||
      controller != oldDelegate.controller;
}

void showPinDetails(BuildContext context, AtlasState state, AtlasPin pin,
    {ValueChanged<String>? onMapJump}) {
  final screenContext = context;
  var current = pin;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AtlasMapPalette.background,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(14, 14, 14, 18 + MediaQuery.viewInsetsOf(context).bottom),
        child: StatefulBuilder(
          builder: (context, update) => ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              final item = current;
              final coordinate = projectAtlasWorldCoordinate(Offset(item.x, item.y)).formatted;
              final streamer = StreamerModeProvider.maybeOf(context);
              final completed = state.completedPinIds;
              final route = state.routePinIds;
              final candidates = state.pins.where((candidate) =>
                  candidate.chapterMin <= state.activeChapter &&
                  !completed.contains(candidate.id) && candidate.id != item.id);
              double distance(AtlasPin other) =>
                  (Offset(item.x, item.y) - Offset(other.x, other.y)).distanceSquared;
              final next = candidates.isEmpty ? null : candidates.reduce(
                (a, b) => distance(a) <= distance(b) ? a : b,
              );
              final spoilerLevel = state.mapSpoilerLevel;
              return _SelectedPinCard(
                onMapJump: onMapJump == null ? null : () {
                  Navigator.pop(context);
                  onMapJump(item.id);
                },
                pin: item,
                activeShieldChapter: state.activeChapter,
                interiorSiblings: state.interiorSiblings(item),
                completedPinIds: completed,
                onToggleInterior: state.togglePinCompleted,
                onOpenSibling: (sibling) {
                  update(() => current = sibling);
                  state.selectPin(sibling);
                },
                spoilerLevel: spoilerLevel,
                onRevealSpoiler: () =>
                    state.setMapSpoilerLevel(AtlasSpoilerLevel.exact),
                isCompleted: completed.contains(item.id),
                isInRoute: route.contains(item.id),
                routeIsFull: route.length >= 5,
                coordinate: coordinate,
                coordinateFontSize: streamer?.readoutFontSize(12) ?? 12,
                onClose: () => Navigator.pop(context),
                onShareSpot: () =>
                    ShareCardGeneratorSheet.show(context, pin: item),
                onCopyCoordinate: () async {
                  try {
                    await Clipboard.setData(ClipboardData(text: coordinate));
                    if (screenContext.mounted) {
                      ScaffoldMessenger.of(screenContext).showSnackBar(
                        const SnackBar(content: Text('Koordinaten kopiert.')),
                      );
                    }
                  } on PlatformException {
                    if (screenContext.mounted) {
                      ScaffoldMessenger.of(screenContext).showSnackBar(
                        const SnackBar(content: Text('Koordinaten konnten nicht kopiert werden.')),
                      );
                    }
                  }
                },
                onNextUndiscovered: next == null ? null : () {
                  update(() => current = next);
                  state.selectPin(next);
                },
                // Silent: a selection click and the state update, no toast.
                onToggleCompleted: () {
                  if (!kIsWeb) HapticFeedback.selectionClick();
                  state.togglePinCompleted(item.id);
                },
                onToggleRoute: () {
                  if (route.contains(item.id)) {
                    state.removeRoutePin(item.id);
                  } else {
                    state.addRoutePin(item.id);
                  }
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _MapSearchField extends StatefulWidget {
  const _MapSearchField({required this.query, required this.onChanged});

  final String query;
  final ValueChanged<String> onChanged;

  @override
  State<_MapSearchField> createState() => _MapSearchFieldState();
}

class _MapSearchFieldState extends State<_MapSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _MapSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        key: const ValueKey('atlas-map-search'),
        controller: _controller,
        onChanged: widget.onChanged,
        style: const TextStyle(color: AtlasMapPalette.text),
        decoration: InputDecoration(
          hintText: 'Orte suchen',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: AtlasMapPalette.surface,
          suffixIcon: widget.query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Suche löschen',
                  onPressed: () {
                    _controller.clear();
                    widget.onChanged('');
                  },
                  icon: const Icon(Icons.close),
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      );
}

class MapArtwork extends StatelessWidget {
  const MapArtwork({super.key});

  @override
  Widget build(BuildContext context) {
    const standard = AtlasArtworkView(
      assetPath: AppConfig.worldMapArtworkAsset,
      fit: BoxFit.fill,
      cacheWidth: 2048,
      fallbackBuilder: atlasNoArtwork,
    );
    final bytes = context.select<AtlasState, Uint8List?>((s) => s.activeCustomMapImageBytes);
    if (bytes == null) return standard;
    return Image.memory(
      bytes,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      cacheWidth: 2048,
      cacheHeight: 2048,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stackTrace) => standard,
    );
  }
}

class _MapFilterSheet extends StatelessWidget {
  const _MapFilterSheet();

  @override
  Widget build(BuildContext context) => Consumer<AtlasState>(
        builder: (context, state, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'KARTENFILTER',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: state.resetMapFilters,
                      child: const Text('Zurücksetzen'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('KATEGORIE'),
                const SizedBox(height: 6),
                ChoiceChip(
                  label: const Text('Alle'),
                  selected: state.hiddenCategories.isEmpty,
                  onSelected: (_) {
                    atlasSelectionHaptic();
                    state.setCategoryFilter(null);
                  },
                ),
                for (final category in state.availableCategories)
                  Row(
                    key: ValueKey('filter-category-$category'),
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FilterChip(
                            avatar: Icon(
                              atlasPinCategoryIcon(category),
                              size: 16,
                              color: atlasPinCategoryColor(category),
                            ),
                            label: Text(
                              '${atlasPinCategoryLabel(category)} · '
                              '${state.packIndex.categoryCount(category)}',
                            ),
                            selected: state.isCategoryVisible(category),
                            onSelected: (_) {
                              atlasSelectionHaptic();
                              state.toggleCategoryVisible(category);
                            },
                          ),
                        ),
                      ),
                      TextButton(
                        key: ValueKey('filter-only-$category'),
                        onPressed: state.categoryFilter == category ||
                                state.packIndex.categoryCount(category) == 0
                            ? null
                            : () {
                                atlasSelectionHaptic();
                                state.setCategoryFilter(category);
                              },
                        child: const Text('Nur'),
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                const Text('STATUS'),
                const SizedBox(height: 6),
                FilterChip(
                  key: const ValueKey('filter-missable'),
                  avatar: const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Color(0xFFFF5A4E),
                  ),
                  label: const Text('Nur VERPASSBAR'),
                  selected: state.missableOnly,
                  onSelected: (value) {
                    atlasSelectionHaptic();
                    state.setMissableOnly(value);
                  },
                ),
                const SizedBox(height: 14),
                const Text('BEZIRK'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('Alle'),
                      selected: state.districtFilter == null,
                      onSelected: (_) {
                        atlasSelectionHaptic();
                        state.setDistrictFilter(null);
                      },
                    ),
                    for (final district in state.availableDistricts)
                      ChoiceChip(
                        label: Text(district),
                        selected: state.districtFilter == district,
                        onSelected: (_) {
                          atlasSelectionHaptic();
                          state.setDistrictFilter(district);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _SelectedPinCard extends StatelessWidget {
  const _SelectedPinCard({
    this.onMapJump,
    required this.pin,
    required this.activeShieldChapter,
    this.interiorSiblings = const [],
    this.completedPinIds = const {},
    required this.onToggleInterior,
    required this.onOpenSibling,
    required this.spoilerLevel,
    required this.onRevealSpoiler,
    required this.isCompleted,
    required this.isInRoute,
    required this.routeIsFull,
    required this.coordinate,
    this.coordinateFontSize = 12,
    required this.onClose,
    required this.onShareSpot,
    required this.onCopyCoordinate,
    required this.onNextUndiscovered,
    required this.onToggleCompleted,
    required this.onToggleRoute,
  });

  final AtlasPin pin;
  final VoidCallback? onMapJump;

  /// Story-Shield chapter; later reopen chapters stay unnamed.
  final int activeShieldChapter;

  /// Items of the same interior, including [pin].
  final List<AtlasPin> interiorSiblings;
  final Set<String> completedPinIds;
  final ValueChanged<String> onToggleInterior;
  final ValueChanged<AtlasPin> onOpenSibling;
  final AtlasSpoilerLevel spoilerLevel;
  final VoidCallback onRevealSpoiler;
  final bool isCompleted;
  final bool isInRoute;
  final bool routeIsFull;
  final String coordinate;
  final double coordinateFontSize;
  final VoidCallback onClose;

  /// Opens the 9:16 spot card; available once the place is discovered.
  final VoidCallback onShareSpot;
  final VoidCallback onCopyCoordinate;
  final VoidCallback? onNextUndiscovered;
  final VoidCallback onToggleCompleted;
  final VoidCallback onToggleRoute;

  @override
  Widget build(BuildContext context) {
    final shielded = pin.isShieldedAt(spoilerLevel, completed: isCompleted);
    final streaming = StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false;
    final tip = pin.tipAt(streaming ? AtlasSpoilerLevel.hint : spoilerLevel,
        completed: !streaming && isCompleted);
    final code = pin.revealedSafeCode;
    final codeRevealed = !streaming && (spoilerLevel == AtlasSpoilerLevel.exact || isCompleted);
    return Card(
        margin: EdgeInsets.zero,
        color: AtlasMapPalette.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.place, color: AtlasMapPalette.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pin.publicTitle,
                      style: const TextStyle(
                        color: AtlasMapPalette.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Schließen',
                    onPressed: onClose,
                    icon: const Icon(Icons.close, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (pin.missable)
                    _MissableBadge(chapter: pin.chapterMin),
                  _DetailBadge(label: pin.categoryLabel),
                  _DetailBadge(label: pin.district),
                  _DetailBadge(label: 'Kap. ${pin.chapterMin}'),
                ],
              ),
              AtlasAvailabilityPanel(
                pin: pin,
                activeShieldChapter: activeShieldChapter,
              ),
              if (interiorSiblings.isNotEmpty) ...[
                const SizedBox(height: 12),
                InteriorChecklistCard(
                  siblings: interiorSiblings,
                  completedPinIds: completedPinIds,
                  currentPinId: pin.id,
                  onToggle: onToggleInterior,
                  onOpen: onOpenSibling,
                ),
              ],
              if (tip.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  tip,
                  key: const ValueKey('pin-tip'),
                  style: const TextStyle(
                    color: AtlasMapPalette.text,
                    fontSize: 13,
                  ),
                ),
              ],
              if (onMapJump != null)
                TextButton.icon(
                  onPressed: onMapJump,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Auf Karte zeigen'),
                ),
              if (streaming && code.isNotEmpty)
                const Text(StreamerModeProvider.hiddenNoticeDe)
              else if (shielded || (code.isNotEmpty && !codeRevealed)) ...[
                const SizedBox(height: 10),
                _SpoilerNotice(
                  text: shielded
                      ? 'Such-Kreis aktiv: Der genaue Ort und der Hinweis sind '
                          'verborgen.'
                      : 'Code verborgen (${'•' * code.length.clamp(3, 8)}).',
                  onReveal: onRevealSpoiler,
                ),
              ] else if (code.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'SAFE-CODE  $code',
                  key: const ValueKey('pin-safe-code'),
                  style: const TextStyle(
                    color: AtlasColors.accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
              if (!streaming && (pin.category == 'safe' || code.isNotEmpty))
                SafeKeypad(
                  key: ValueKey(pin.id),
                  code: code,
                  revealed: codeRevealed,
                  completed: isCompleted,
                  onSolved: onToggleCompleted,
                ),
              const SizedBox(height: 12),
              Text(
                pin.reward.isEmpty
                    ? 'Belohnung: ${AtlasExplorerProgress.xpPerPin} EP'
                    : 'Belohnung: ${codeRevealed ? pin.reward : atlasMaskSecretCodes(pin.reward, safeCode: pin.safeCode)} · ${AtlasExplorerProgress.xpPerPin} EP',
                style: const TextStyle(
                  color: AtlasMapPalette.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        shielded
                            ? 'Koordinaten  im Such-Kreis verborgen'
                            : 'Koordinaten  $coordinate',
                        key: const ValueKey('pin-coordinate-readout'),
                        style: TextStyle(
                          color: AtlasMapPalette.accent,
                          fontSize: coordinateFontSize,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Koordinaten kopieren',
                      onPressed: shielded ? null : onCopyCoordinate,
                      icon: const Icon(Icons.copy, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isInRoute || (!isCompleted && !routeIsFull)
                          ? onToggleRoute
                          : null,
                      icon: Icon(isInRoute ? Icons.route : Icons.add_road),
                      label: Text(isInRoute ? 'Aus Route entfernen' : 'Zur Route'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      container: true,
                      excludeSemantics: true,
                      button: true,
                      enabled: true,
                      toggled: isCompleted,
                      label: isCompleted
                          ? 'Entdeckt – tippen zum Aufheben'
                          : 'Als entdeckt markieren',
                      onTap: onToggleCompleted,
                      child: FilledButton(
                        onPressed: onToggleCompleted,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          backgroundColor: isCompleted
                              ? AtlasColors.accent
                              : Colors.transparent,
                          foregroundColor: isCompleted
                              ? AtlasColors.background
                              : AtlasColors.accent,
                          side: const BorderSide(color: AtlasColors.accent),
                        ),
                        child: const Text(
                          'Entdeckt',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onNextUndiscovered,
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Nächstes Unentdecktes'),
                ),
              ),
              // The share row stays hidden while the place is still open
              // and slides in once it is marked as discovered.
              AnimatedSize(
                key: const ValueKey('pin-share-reveal'),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: isCompleted
                    ? RepaintBoundary(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              key: const ValueKey('pin-share-card'),
                              onPressed: onShareSpot,
                              style: FilledButton.styleFrom(
                                backgroundColor: AtlasColors.accent,
                                foregroundColor: AtlasColors.background,
                              ),
                              icon: const Icon(Icons.ios_share, size: 18),
                              label: const Text(
                                ShareCardGeneratorSheet.spotEntryLabelDe,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      );
  }
}

class _MissableBadge extends StatelessWidget {
  const _MissableBadge({required this.chapter});

  final int chapter;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: const ValueKey('pin-missable-badge'),
        decoration: BoxDecoration(
          color: const Color(0xFFFF5A4E),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                'VERPASSBAR · Kap. $chapter',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .6,
                ),
              ),
            ],
          ),
        ),
      );
}

class _SpoilerNotice extends StatelessWidget {
  const _SpoilerNotice({required this.text, required this.onReveal});

  final String text;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Icon(Icons.shield_outlined, size: 16, color: AtlasMapPalette.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AtlasMapPalette.muted, fontSize: 12),
            ),
          ),
          TextButton(
            key: const ValueKey('pin-reveal-spoiler'),
            onPressed: onReveal,
            child: const Text('Aufdecken'),
          ),
        ],
      );
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AtlasMapPalette.ocean,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AtlasMapPalette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: const TextStyle(
              color: AtlasMapPalette.accent,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
}

/// Collapsible radar drawer. Collapsed it is a single row with the nearest
/// target so the map keeps most of the screen; „Route & Filter“ expands the
/// route cockpit in place.
class _RadarDrawer extends StatefulWidget {
  const _RadarDrawer({required this.state, required this.radarPins});

  final AtlasState state;
  final List<AtlasPin> radarPins;

  @override
  State<_RadarDrawer> createState() => _RadarDrawerState();
}

class _RadarDrawerState extends State<_RadarDrawer> {
  bool _expanded = false;

  void _toggle() {
    atlasSelectionHaptic();
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final next = state.nextRoutePin;
    final summary = next == null
        ? 'RADAR · Keine offenen Orte'
        : 'RADAR · ${next.publicTitle} '
            '(${formatAtlasDistance(state.routeDistanceKm)})';
    final maxExpanded = MediaQuery.sizeOf(context).height * .45;
    return ColoredBox(
      key: const ValueKey('map-radar-drawer'),
      color: AtlasMapPalette.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1, thickness: 1, color: AtlasColors.navBorder),
          SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 4),
              child: Row(
                children: [
                  const Icon(Icons.radar, size: 17, color: AtlasMapPalette.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      label: next == null
                          ? 'Radar: keine offenen Orte'
                          : 'Radar: nächster Ort ${next.publicTitle}, '
                              '${formatAtlasDistance(state.routeDistanceKm)}',
                      excludeSemantics: true,
                      child: Text(
                        summary,
                        key: const ValueKey('map-radar-summary'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AtlasMapPalette.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('map-radar-toggle'),
                    onPressed: _toggle,
                    style: TextButton.styleFrom(
                      foregroundColor: AtlasColors.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(_expanded ? 'Route & Filter ▾' : 'Route & Filter ▴'),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxExpanded),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _RouteCockpit(state: state, radarPins: widget.radarPins),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                            child: OutlinedButton.icon(
                              key: const ValueKey('map-radar-filter'),
                              onPressed: () => showAtlasMapFilterSheet(context),
                              icon: const Icon(Icons.tune, size: 17),
                              label: const Text('Kartenfilter'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Interactive Story-Shield pill; opens the chapter picker.
class _StoryShieldPill extends StatelessWidget {
  const _StoryShieldPill({required this.chapter, required this.onPressed});

  final int chapter;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Story-Shield: Kapitel $chapter. Tippen zum Ändern',
        excludeSemantics: true,
        child: _MapHudPanel(
          radius: 9,
          child: InkWell(
            key: const ValueKey('map-story-shield-pill'),
            borderRadius: BorderRadius.circular(9),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(
                  '🛡 Kap. $chapter',
                  style: TextStyle(
                    color: AtlasColors.accent,
                    fontSize: StreamerModeProvider.maybeOf(context)
                            ?.readoutFontSize(11) ??
                        11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .4,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _RouteCockpit extends StatelessWidget {
  const _RouteCockpit({required this.state, required this.radarPins});

  final AtlasState state;
  final List<AtlasPin> radarPins;

  @override
  Widget build(BuildContext context) {
    final availableSafehouses = state.mapSafehouses
        .where((safehouse) => safehouse.chapterMin <= state.activeChapter)
        .toList(growable: false);
    final availableVehicles = state.mapVehicles
        .where((vehicle) => vehicle.chapterMin <= state.activeChapter)
        .toList(growable: false);
    final distance = formatAtlasDistance(state.routeDistanceKm);
    final eta = state.nextRoutePin == null
        ? '—'
        : state.activeVehicle != null && state.activeVehicle!.topSpeedKmh <= 0
            ? 'Geschwindigkeit unbekannt'
            : '~${state.routeEtaMinutes.ceil()} Min.';
    final streamer = StreamerModeProvider.maybeOf(context);
    final readoutBase = DefaultTextStyle.of(context).style.fontSize ?? 14;
    final readoutSize = streamer != null && streamer.isStreamerMode
        ? streamer.readoutFontSize(readoutBase)
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      color: AtlasMapPalette.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _CompactSelector<AtlasSafehouse>(
                  label: 'UNTERSCHLUPF',
                  value: state.activeSafehouse?.id,
                  items: availableSafehouses,
                  itemId: (item) => item.id,
                  itemLabel: (item) => '${item.name} · ${item.district}',
                  onChanged: state.setActiveSafehouse,
                  emptyLabel: 'Kein Unterschlupf',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactSelector<AtlasVehicle>(
                  label: 'FAHRZEUG',
                  value: state.activeVehicle?.id,
                  items: availableVehicles,
                  itemId: (item) => item.id,
                  itemLabel: (item) => item.name,
                  onChanged: state.setActiveVehicle,
                  emptyLabel: 'Fahrzeug wählen',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.radar,
                size: 17,
                color: AtlasMapPalette.accent,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  radarPins.isEmpty
                      ? 'RADAR · Keine offenen Orte'
                      : 'RADAR · ${radarPins.map((pin) => pin.publicTitle).join('  ›  ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AtlasMapPalette.text,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.alt_route,
                    size: 17,
                    color: AtlasMapPalette.accent,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Distanz: $distance',
                          key: const ValueKey('route-distance-readout'),
                          style: TextStyle(
                            color: AtlasMapPalette.text,
                            fontWeight: FontWeight.w700,
                            fontSize: readoutSize,
                          ),
                        ),
                        Text(
                          'Fahrzeit: $eta',
                          key: const ValueKey('route-eta-readout'),
                          style: TextStyle(
                            color: AtlasMapPalette.muted,
                            fontSize: readoutSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: state.nextRoutePin == null
                    ? null
                    : () {
                        if (!kIsWeb) HapticFeedback.mediumImpact();
                        state.completeNextRoutePin();
                      },
                icon: const Icon(Icons.check, size: 17),
                label: const Text('Nächsten abschließen'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactSelector<T> extends StatelessWidget {
  const _CompactSelector({
    required this.label,
    required this.value,
    required this.items,
    required this.itemId,
    required this.itemLabel,
    required this.onChanged,
    required this.emptyLabel,
  });

  final String label;
  final String? value;
  final List<T> items;
  final String Function(T) itemId;
  final String Function(T) itemLabel;
  final ValueChanged<String?> onChanged;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value ?? '',
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        style: const TextStyle(
          fontSize: 11,
          color: AtlasMapPalette.text,
        ),
        items: [
          DropdownMenuItem(value: '', child: Text(emptyLabel)),
          for (final item in items)
            DropdownMenuItem(value: itemId(item), child: Text(itemLabel(item),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: items.isEmpty ? null : (id) => onChanged(id == null || id.isEmpty ? null : id),
      );
}

class _MapStatusChip extends StatelessWidget {
  const _MapStatusChip({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  static const _fill = AtlasColors.glass;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: StreamerModeProvider.maybeOf(context)?.hudPanelColor(_fill) ??
              _fill,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: AtlasColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AtlasMapPalette.accent),
              const SizedBox(width: 5),
              Text(
                text,
                style: const TextStyle(
                  color: AtlasMapPalette.text,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      );
}

/// Translucent map HUD panel that turns near-opaque in streamer mode.
class _MapHudPanel extends StatelessWidget {
  const _MapHudPanel({required this.radius, required this.child});

  static const _fill = AtlasColors.glass;

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: StreamerModeProvider.maybeOf(context)?.hudPanelColor(_fill) ??
              _fill,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: child,
      );
}

/// Cycles the map spoiler shield: Such-Kreis → Hinweis → Exakt.
class _SpoilerShieldToggle extends StatelessWidget {
  const _SpoilerShieldToggle({required this.level, required this.onPressed});

  final AtlasSpoilerLevel level;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final icon = switch (level) {
      AtlasSpoilerLevel.searchCircle => Icons.radio_button_unchecked,
      AtlasSpoilerLevel.hint => Icons.shield_outlined,
      AtlasSpoilerLevel.exact => Icons.lock_open,
    };
    return _MapHudPanel(
      radius: 12,
      child: Tooltip(
        message: 'Spoiler-Schild: ${level.labelDe} – tippen für '
            '„${level.next.labelDe}“',
        child: TextButton.icon(
          key: const ValueKey('map-spoiler-toggle'),
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: AtlasMapPalette.text,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
          icon: Icon(icon, size: 17, color: AtlasMapPalette.accent),
          label: Text(
            level == AtlasSpoilerLevel.exact ? 'EXAKT' : level.labelDe.toUpperCase(),
          ),
        ),
      ),
    );
  }
}

class _MapStateMessage extends StatelessWidget {
  const _MapStateMessage({required this.message, required this.detail});

  final String message;
  final String detail;

  @override
  Widget build(BuildContext context) => Center(
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xE60E1629),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x661854B0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AtlasMapPalette.text,
                    fontWeight: FontWeight.w700,
                ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AtlasMapPalette.muted,
                    fontSize: 12,
                ),
                ),
              ],
          ),
          ),
        );
}
