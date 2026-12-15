import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:atlas_030/models/atlas_vehicle.dart';
import 'package:atlas_030/providers/atlas_provider.dart';
import 'package:atlas_030/widgets/map/atlas_geometry_cache.dart';
import 'package:atlas_030/widgets/map/atlas_map_palette.dart';
import 'package:atlas_030/widgets/map/atlas_vector_painter.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AtlasMapScreen extends StatelessWidget {
  const AtlasMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final pins = state.searchResults;
    final completedPinIds = state.completedPinIds;
    final radarPins = pins
        .where((pin) => !completedPinIds.contains(pin.id))
        .take(3)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AtlasMapPalette.ocean,
      appBar: AppBar(
        backgroundColor: AtlasMapPalette.background,
        foregroundColor: AtlasMapPalette.text,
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
                        onPinSelected: state.selectPin,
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
                          detail: state.error.toString(),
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
            if (state.selectedPin case final pin?)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: _SelectedPinCard(
                  pin: pin,
                  isCompleted: completedPinIds.contains(pin.id),
                  isInRoute: state.routePinIds.contains(pin.id),
                  routeIsFull: state.routePinIds.length >= 5,
                  onClose: () => state.selectPin(null),
                  onToggleCompleted: () => state.togglePinCompleted(pin.id),
                  onToggleRoute: () {
                    if (state.routePinIds.contains(pin.id)) {
                      state.removeRoutePin(pin.id);
                    } else {
                      state.addRoutePin(pin.id);
                    }
                  },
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
    required this.onPinSelected,
    required this.onSafehouseSelected,
  });

  final List<AtlasPin> pins;
  final AtlasSafehouse? activeSafehouse;
  final String? selectedPinId;
  final Set<String> radarPinIds;
  final ValueChanged<AtlasPin?> onPinSelected;
  final ValueChanged<String?> onSafehouseSelected;

  @override
  State<_AtlasMapCanvas> createState() => _AtlasMapCanvasState();
}

class _AtlasMapCanvasState extends State<_AtlasMapCanvas> {
  final AtlasGeometryCache _geometryCache = AtlasGeometryCache();
  final TransformationController _transformationController =
      TransformationController();
  double _scale = 1;

  @override
  void dispose() {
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
        final landmasses = _geometryCache.resolveLandmasses(size);
        final highways = _geometryCache.resolveHighways(size);

        return RepaintBoundary(
          child: InteractiveViewer(
            transformationController: _transformationController,
            minScale: 0.85,
            maxScale: 6,
            constrained: false,
            clipBehavior: Clip.hardEdge,
            onInteractionUpdate: (_) => _updateScale(),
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
                      labels: labels,
                      scale: _scale,
                      selectedPinId: widget.selectedPinId,
                    ),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) =>
                          _selectNearest(details.localPosition, size, points),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _updateScale() {
    final nextScale = _transformationController.value.getMaxScaleOnAxis();
    final clampedScale = nextScale.clamp(0.85, 6).toDouble();
    final thresholdChanged = (_scale < 1.25) != (clampedScale < 1.25);
    if (!thresholdChanged && (nextScale - _scale).abs() < 0.015) return;
    setState(() => _scale = clampedScale);
  }

  void _selectNearest(
    Offset position,
    Size size,
    List<AtlasMapPoint> points,
  ) {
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
                _FilterDropdown(
                  label: 'Kategorie',
                  allLabel: 'Alle Kategorien',
                  selected: state.categoryFilter,
                  choices: state.availableCategories,
                  displayChoice: atlasPinCategoryLabel,
                  onChanged: state.setCategoryFilter,
                ),
                const SizedBox(height: 12),
                _FilterDropdown(
                  label: 'Bezirk',
                  allLabel: 'Alle Bezirke',
                  selected: state.districtFilter,
                  choices: state.availableDistricts,
                  displayChoice: (district) => district,
                  onChanged: state.setDistrictFilter,
                ),
              ],
            ),
          ),
        ),
      );
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.allLabel,
    required this.selected,
    required this.choices,
    required this.displayChoice,
    required this.onChanged,
  });

  final String label;
  final String allLabel;
  final String? selected;
  final List<String> choices;
  final String Function(String) displayChoice;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        value: selected ?? '',
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          DropdownMenuItem(value: '', child: Text(allLabel)),
          for (final choice in choices)
            DropdownMenuItem(
              value: choice,
              child: Text(displayChoice(choice)),
            ),
        ],
        onChanged: (value) => onChanged(value == null || value.isEmpty ? null : value),
      );
}

class _SelectedPinCard extends StatelessWidget {
  const _SelectedPinCard({
    required this.pin,
    required this.isCompleted,
    required this.isInRoute,
    required this.routeIsFull,
    required this.onClose,
    required this.onToggleCompleted,
    required this.onToggleRoute,
  });

  final AtlasPin pin;
  final bool isCompleted;
  final bool isInRoute;
  final bool routeIsFull;
  final VoidCallback onClose;
  final VoidCallback onToggleCompleted;
  final VoidCallback onToggleRoute;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        color: AtlasMapPalette.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              const Icon(Icons.place, color: AtlasMapPalette.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pin.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AtlasMapPalette.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pin.categoryLabel} · ${pin.district} · KAPITEL ${pin.chapterMin}',
                      style: const TextStyle(
                        color: AtlasMapPalette.muted,
                        fontSize: 11,
                      ),
                    ),
                    if (pin.tip.isNotEmpty)
                      Text(
                        pin.tip,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AtlasMapPalette.text,
                          fontSize: 12,
                        ),
                      ),
                    if (pin.missable)
                      const Padding(
                        padding: EdgeInsets.only(top: 3),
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
                  ],
                ),
              ),
              IconButton(
                tooltip: isInRoute ? 'Aus Route entfernen' : 'Zur Route hinzufügen',
                onPressed: isInRoute || !routeIsFull ? onToggleRoute : null,
                icon: Icon(
                  isInRoute ? Icons.route : Icons.add_road,
                  color: AtlasMapPalette.accent,
                ),
              ),
              IconButton(
                tooltip: isCompleted ? 'Als offen markieren' : 'Als erledigt markieren',
                onPressed: onToggleCompleted,
                icon: Icon(
                  isCompleted ? Icons.check_circle : Icons.check_circle_outline,
                  color: isCompleted
                      ? AtlasMapPalette.accent
                      : AtlasMapPalette.muted,
                ),
              ),
              IconButton(
                tooltip: 'Schließen',
                onPressed: onClose,
                icon: const Icon(Icons.close, size: 19),
              ),
            ],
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
    final distance = state.routeDistanceKm.toStringAsFixed(1).replaceAll('.', ',');
    final eta = state.activeVehicle == null
        ? '—'
        : '${state.routeEtaMinutes.ceil()} Min.';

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
                      'Strecke: $distance km',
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
              FilledButton.icon(
                onPressed: state.nextRoutePin == null
                    ? null
                    : state.completeNextRoutePin,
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
