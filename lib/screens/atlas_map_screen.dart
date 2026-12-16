import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:atlas_030/models/atlas_vehicle.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/widgets/map/atlas_geometry_cache.dart';
import 'package:atlas_030/widgets/map/atlas_map_palette.dart';
import 'package:atlas_030/widgets/map/atlas_vector_painter.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class AtlasMapScreen extends StatelessWidget {
  const AtlasMapScreen({
    super.key,
    required this.isActive,
    this.onBackDeck,
  });

  final bool isActive;
  final VoidCallback? onBackDeck;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final pins = state.searchResults;
    final radarPins = state.radarPins;

    return Scaffold(
      backgroundColor: AtlasMapPalette.ocean,
      appBar: AppBar(
        backgroundColor: AtlasMapPalette.background,
        foregroundColor: AtlasMapPalette.text,
        leading: onBackDeck == null
            ? null
            : IconButton(
                tooltip: 'Zum Taktik-Deck',
                onPressed: onBackDeck,
                icon: const Icon(Icons.arrow_back),
              ),
        title: const Text('KARTE'),
        actions: [
          IconButton(
            tooltip: 'Karte filtern',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const _MapFilterSheet(),
            ),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: _MapSearchField(
                query: state.query,
                onChanged: state.setQuery,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _AtlasMapCanvas(
                        pins: pins,
                        activeSafehouse: state.activeSafehouse,
                        selectedPinId: state.selectedPin?.id,
                        radarPinIds: radarPins.map((pin) => pin.id).toSet(),
                        isActive: isActive,
                        onViewportCenterChanged: state.setViewportCenter,
                        onPinSelected: (pin) {
                          state.selectPin(pin);
                          if (pin != null) {
                            _showPinDetails(context, state, pin);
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
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _MapStatusChip(
                          icon: Icons.place_outlined,
                          text: '${pins.length} ORTE',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _RouteCockpit(state: state, radarPins: radarPins),
          ],
        ),
      ),
    );
  }
}

class _AtlasMapCanvas extends StatefulWidget {
  const _AtlasMapCanvas({
    required this.pins,
    required this.activeSafehouse,
    required this.selectedPinId,
    required this.radarPinIds,
    required this.isActive,
    required this.onViewportCenterChanged,
    required this.onPinSelected,
    required this.onSafehouseSelected,
  });

  final List<AtlasPin> pins;
  final AtlasSafehouse? activeSafehouse;
  final String? selectedPinId;
  final Set<String> radarPinIds;
  final bool isActive;
  final void Function(double x, double y) onViewportCenterChanged;
  final ValueChanged<AtlasPin?> onPinSelected;
  final ValueChanged<String?> onSafehouseSelected;

  @override
  State<_AtlasMapCanvas> createState() => _AtlasMapCanvasState();
}

class _AtlasMapCanvasState extends State<_AtlasMapCanvas>
    with SingleTickerProviderStateMixin {
  final AtlasGeometryCache _geometryCache = AtlasGeometryCache();
  final TransformationController _transformationController =
      TransformationController();
  double _scale = 1;

  @override
  void dispose() {
    _zoomController.dispose();
    _worldCenter.dispose();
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
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final labels = _geometryCache.resolveLabels(
          points,
          size,
          scale: _scale,
        );
        final clusters = _geometryCache.resolveClusters(
          points,
          zoomBucket: atlasMapZoomBucket(_scale),
        );
        final gridLabels = _geometryCache.resolveGridLabels();
        final landmasses = _geometryCache.resolveLandmasses(size);
        final highways = _geometryCache.resolveHighways(size);
        final bathymetry = _geometryCache.resolveBathymetry(size);
        final bridges = _geometryCache.resolveBridges(size);
        final portStructures = _geometryCache.resolvePortStructures(size);
        final buildings = _geometryCache.resolveBuildings(size);

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: TickerMode(
                enabled: widget.isActive,
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: 0.85,
                  maxScale: 6,
                  constrained: false,
                  clipBehavior: Clip.hardEdge,
                  onInteractionUpdate: (_) =>
                      _updateScale(size, widget.onViewportCenterChanged),
                  child: SizedBox(
                    width: size.width,
                    height: size.height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: AtlasVectorPainter(
                            points: points,
                            landmasses: landmasses,
                            highways: highways,
                            bathymetry: bathymetry,
                            bridges: bridges,
                            portStructures: portStructures,
                            buildings: buildings,
                            labels: labels,
                            clusters: clusters,
                            gridLabels: gridLabels,
                            scale: _scale,
                            selectedPinId: widget.selectedPinId,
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
                              size,
                              points,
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
            Positioned(
              top: 10,
              right: 10,
              child: ValueListenableBuilder<AtlasWorldCoordinate>(
                valueListenable: _worldCenter,
                builder: (context, coordinate, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xE60B1222),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.white.withValues(alpha: .16)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    child: Text(
                      'KOORD. ${coordinate.formatted}',
                      style: const TextStyle(
                        color: AtlasMapPalette.text,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const IgnorePointer(
              child: Center(
                child: Icon(Icons.add, size: 22, color: Color(0xBBE6F5FF)),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xE60B1222),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: .16)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Verkleinern',
                      onPressed: () => _zoomBy(size, .75),
                      icon: const Icon(Icons.remove),
                      color: AtlasMapPalette.text,
                    ),
                    IconButton(
                      tooltip: 'Vergrößern',
                      onPressed: () => _zoomBy(size, 1.4),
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

  void _updateScale(
    Size size,
    void Function(double x, double y) onViewportCenterChanged,
  ) {
    if (_zoomController.isAnimating) _zoomController.stop();
    final nextScale = _transformationController.value.getMaxScaleOnAxis();
    final clampedScale = nextScale.clamp(0.85, 6).toDouble();
    final thresholdChanged = (_scale < 1.85) != (clampedScale < 1.85);
    if (thresholdChanged || (nextScale - _scale).abs() >= 0.015) {
      setState(() => _scale = clampedScale);
    }
    final matrix = _transformationController.value.storage;
    final x = ((size.width / 2 - matrix[12]) / clampedScale / size.width)
        .clamp(0.0, 1.0)
        .toDouble();
    final y = ((size.height / 2 - matrix[13]) / clampedScale / size.height)
        .clamp(0.0, 1.0)
        .toDouble();
    _worldCenter.value = projectAtlasWorldCoordinate(Offset(x, y));
    onViewportCenterChanged(x, y);
  }

  void _zoomBy(Size size, double factor) {
    final nextScale = (_scale * factor).clamp(.85, 6).toDouble();
    final current = _transformationController.value.storage;
    final center = Offset(
      ((size.width / 2 - current[12]) / _scale / size.width)
          .clamp(0.0, 1.0)
          .toDouble(),
      ((size.height / 2 - current[13]) / _scale / size.height)
          .clamp(0.0, 1.0)
          .toDouble(),
    );
    _animateZoomToPoint(center, nextScale, size);
  }

  void _animateZoomToPoint(Offset center, double targetScale, Size size) {
    final begin = Matrix4.copy(_transformationController.value);
    final end = Matrix4.identity()
      ..translate(
        size.width / 2 - center.dx * size.width * targetScale,
        size.height / 2 - center.dy * size.height * targetScale,
      )
      ..scale(targetScale);
    _zoomAnimation = Matrix4Tween(begin: begin, end: end).animate(
      CurvedAnimation(parent: _zoomController, curve: Curves.easeOutCubic),
    );
    setState(() => _scale = targetScale);
    _worldCenter.value = projectAtlasWorldCoordinate(center);
    widget.onViewportCenterChanged(center.dx, center.dy);
    _zoomController.forward(from: 0);
  }

  void _selectNearest(
    Offset position,
    Size size,
    List<AtlasMapPoint> points,
    List<AtlasMapCluster> clusters,
  ) {
    final cluster = nearestAtlasMapCluster(
      clusters,
      position,
      size,
      scale: _scale,
    );
    if (cluster != null) {
      _animateZoomToPoint(
        Offset(cluster.x, cluster.y),
        (_scale * 2).clamp(1.7, 6).toDouble(),
        size,
      );
      return;
    }
    final hit = nearestAtlasMapPoint(points, position, size);
    if (hit != null && isAtlasMapHitWithinTouchTarget(hit, scale: _scale)) {
      if (hit.index < widget.pins.length) {
        widget.onPinSelected(widget.pins[hit.index]);
      } else {
        widget.onSafehouseSelected(widget.activeSafehouse?.id);
      }
      return;
    }
    widget.onPinSelected(null);
  }

  late final ValueNotifier<AtlasWorldCoordinate> _worldCenter =
      ValueNotifier(projectAtlasWorldCoordinate(const Offset(.5, .5)));
  late final AnimationController _zoomController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..addListener(() => _transformationController.value = _zoomAnimation.value);
  late Animation<Matrix4> _zoomAnimation =
      AlwaysStoppedAnimation(Matrix4.identity());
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

void _showPinDetails(BuildContext context, AtlasState state, AtlasPin pin) {
  final screenContext = context;
  final coordinate = projectAtlasWorldCoordinate(
    Offset(pin.x, pin.y),
  ).formatted;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AtlasMapPalette.background,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) => _SelectedPinCard(
            pin: pin,
            isCompleted: state.completedPinIds.contains(pin.id),
            isInRoute: state.routePinIds.contains(pin.id),
            routeIsFull: state.routePinIds.length >= 5,
            coordinate: coordinate,
            onClose: () => Navigator.pop(context),
            onCopyCoordinate: () async {
              try {
                await Clipboard.setData(ClipboardData(text: coordinate));
                if (screenContext.mounted) {
                  ScaffoldMessenger.of(screenContext).showSnackBar(
                    const SnackBar(content: Text('Koordinaten kopiert.')),
                  );
                }
              } catch (_) {
                if (screenContext.mounted) {
                  ScaffoldMessenger.of(screenContext).showSnackBar(
                    const SnackBar(
                      content: Text('Koordinaten konnten nicht kopiert werden.'),
                    ),
                  );
                }
              }
            },
            onNextUndiscovered: () {
              AtlasPin? next;
              for (final candidate in state.pins) {
                if (candidate.chapterMin <= state.activeChapter &&
                    !state.completedPinIds.contains(candidate.id) &&
                    candidate.id != pin.id) {
                  next = candidate;
                  break;
                }
              }
              if (next == null) return;
              state.selectPin(next);
              Navigator.pop(context);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (screenContext.mounted) {
                  _showPinDetails(screenContext, state, next!);
                }
              });
            },
            onToggleCompleted: () {
              HapticFeedback.mediumImpact();
              state.togglePinCompleted(pin.id);
            },
            onToggleRoute: () {
              if (state.routePinIds.contains(pin.id)) {
                state.removeRoutePin(pin.id);
              } else {
                state.addRoutePin(pin.id);
              }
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

class _MapFilterSheet extends StatelessWidget {
  const _MapFilterSheet();

  @override
  Widget build(BuildContext context) => Consumer<AtlasState>(
        builder: (context, state, _) => SafeArea(
          child: Padding(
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
                      onPressed: () {
                        state.setCategoryFilter(null);
                        state.setDistrictFilter(null);
                      },
                      child: const Text('Zurücksetzen'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('KATEGORIE'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('Alle'),
                      selected: state.categoryFilter == null,
                      onSelected: (_) => state.setCategoryFilter(null),
                    ),
                    for (final category in state.availableCategories)
                      ChoiceChip(
                        label: Text(atlasPinCategoryLabel(category)),
                        selected: state.categoryFilter == category,
                        onSelected: (_) => state.setCategoryFilter(category),
                      ),
                  ],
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
                      onSelected: (_) => state.setDistrictFilter(null),
                    ),
                    for (final district in state.availableDistricts)
                      ChoiceChip(
                        label: Text(district),
                        selected: state.districtFilter == district,
                        onSelected: (_) => state.setDistrictFilter(district),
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
    required this.pin,
    required this.isCompleted,
    required this.isInRoute,
    required this.routeIsFull,
    required this.coordinate,
    required this.onClose,
    required this.onCopyCoordinate,
    required this.onNextUndiscovered,
    required this.onToggleCompleted,
    required this.onToggleRoute,
  });

  final AtlasPin pin;
  final bool isCompleted;
  final bool isInRoute;
  final bool routeIsFull;
  final String coordinate;
  final VoidCallback onClose;
  final VoidCallback onCopyCoordinate;
  final VoidCallback onNextUndiscovered;
  final VoidCallback onToggleCompleted;
  final VoidCallback onToggleRoute;

  @override
  Widget build(BuildContext context) => Card(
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
                      pin.title,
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
                  _DetailBadge(label: pin.categoryLabel),
                  _DetailBadge(label: pin.district),
                  _DetailBadge(label: 'Kap. ${pin.chapterMin}'),
                ],
              ),
              if (pin.tip.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  pin.tip,
                  style: const TextStyle(
                    color: AtlasMapPalette.text,
                    fontSize: 13,
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Koordinaten  $coordinate',
                        style: const TextStyle(
                          color: AtlasMapPalette.accent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Koordinaten kopieren',
                      onPressed: onCopyCoordinate,
                      icon: const Icon(Icons.copy, size: 18),
                    ),
                  ],
                ),
              ),
              if (pin.missable)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'VERPASSBAR',
                    style: TextStyle(
                      color: AtlasMapPalette.coastLight,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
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
                    child: FilledButton.icon(
                      onPressed: isCompleted ? null : onToggleCompleted,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(
                        isCompleted ? 'Gefunden' : 'Als gefunden markieren',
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
                  label: const Text('Nächstes unentdecktes'),
                ),
              ),
            ],
          ),
        ),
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

class _RouteCockpit extends StatelessWidget {
  const _RouteCockpit({required this.state, required this.radarPins});

  final AtlasState state;
  final List<AtlasPin> radarPins;

  @override
  Widget build(BuildContext context) {
    final availableSafehouses = state.safehouses
        .where((safehouse) => safehouse.chapterMin <= state.activeChapter)
        .toList(growable: false);
    final availableVehicles = state.vehicles
        .where((vehicle) => vehicle.chapterMin <= state.activeChapter)
        .toList(growable: false);
    final distance = formatAtlasDistance(state.routeDistanceKm);
    final eta = state.nextRoutePin == null
        ? '—'
        : '~${state.routeEtaMinutes.ceil()} Min.';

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
                      : 'RADAR · ${radarPins.map((pin) => pin.title).join('  ›  ')}',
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
                          style: const TextStyle(
                            color: AtlasMapPalette.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Fahrzeit: $eta',
                          style: const TextStyle(color: AtlasMapPalette.muted),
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
                        HapticFeedback.mediumImpact();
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
        value: value ?? '',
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
            DropdownMenuItem(value: itemId(item), child: Text(itemLabel(item))),
        ],
        onChanged: (id) => onChanged(id == null || id.isEmpty ? null : id),
      );
}

class _MapStatusChip extends StatelessWidget {
  const _MapStatusChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xE60E1629),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0x661854B0)),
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
