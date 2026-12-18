import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';

import 'map_geometry.dart';

class AtlasGeometryCache {
  AtlasGeometryCache({this.regions = const {}});

  final Map<String, Offset> regions;
  List<AtlasPin>? _pins;
  AtlasSafehouse? _safehouse;
  String? _selectedPinId;
  Set<String> _radarPinIds = const {};
  Set<String> _completedPinIds = const {};
  Set<String> _shieldedPinIds = const {};
  List<AtlasMapPoint> _points = const [];
  final _clusters = <int, List<AtlasMapCluster>>{};
  List<AtlasMapPoint>? _clusterSource;
  String? _clusterSelection;
  final _regionPainters = <String, TextPainter>{};
  List<AtlasMapLabel> _regionLabels = const [];
  (Size, double)? _regionKey;

  static const regionStyle = TextStyle(
    color: Color(0xFFF4F7FB),
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: 4.2,
    shadows: [
      Shadow(color: Color(0xCC000000), offset: Offset(0, 1.2)),
    ],
  );

  List<AtlasMapPoint> resolvePoints({
    required List<AtlasPin> pins,
    required AtlasSafehouse? safehouse,
    required String? selectedPinId,
    required Set<String> radarPinIds,
    Set<String> completedPinIds = const {},
    Set<String> shieldedPinIds = const {},
  }) {
    if (listEquals(_pins, pins) &&
        identical(_safehouse, safehouse) &&
        _selectedPinId == selectedPinId &&
        setEquals(_radarPinIds, radarPinIds) &&
        setEquals(_completedPinIds, completedPinIds) &&
        setEquals(_shieldedPinIds, shieldedPinIds)) {
      return _points;
    }
    _pins = pins;
    _safehouse = safehouse;
    _selectedPinId = selectedPinId;
    _radarPinIds = Set.unmodifiable(radarPinIds);
    _completedPinIds = Set.unmodifiable(completedPinIds);
    _shieldedPinIds = Set.unmodifiable(shieldedPinIds);
    return _points = List.unmodifiable([
      for (final pin in pins)
        projectAtlasPin(
          pin,
          isPrimary: pin.id == selectedPinId || radarPinIds.contains(pin.id),
          isRadar: radarPinIds.contains(pin.id),
          isCompleted: completedPinIds.contains(pin.id),
          isShielded: shieldedPinIds.contains(pin.id),
        ),
      if (safehouse != null) projectAtlasSafehouse(safehouse),
    ]);
  }

  List<AtlasMapCluster> resolveClusters(
    List<AtlasMapPoint> points, {
    required int zoomBucket,
  }) {
    if (_clusterSelection != _selectedPinId || !_sameClusterGeometry(points)) {
      _clearClusters();
      _clusterSelection = _selectedPinId;
    }
    _clusterSource = points;
    return _clusters.putIfAbsent(
      zoomBucket,
      () => clusterAtlasMapPoints(points, zoomBucket: zoomBucket, selectedPinId: _selectedPinId),
    );
  }

  bool _sameClusterGeometry(List<AtlasMapPoint> points) {
    final previous = _clusterSource;
    if (identical(previous, points)) return true;
    if (previous == null || previous.length != points.length) return false;
    for (var index = 0; index < points.length; index++) {
      final a = previous[index];
      final b = points[index];
      if (a.id != b.id || a.x != b.x || a.y != b.y ||
          a.kind != b.kind || a.category != b.category ||
          a.isShielded != b.isShielded) {
        return false;
      }
    }
    return true;
  }

  void _clearClusters() {
    for (final clusters in _clusters.values) {
      for (final cluster in clusters) {
        cluster.labelPainter.dispose();
      }
    }
    _clusters.clear();
  }

  /// Region names for a map of [size] at [scale]. Overlapping names are
  /// dropped in anchor order via a 2D collision grid; empty once faded out.
  List<AtlasMapLabel> resolveRegionLabels(Size size, {required double scale}) {
    if (size.width <= 4 || size.height <= 4 || atlasRegionLabelOpacity(scale) <= 0) {
      return const [];
    }
    final key = (size, scale);
    if (_regionKey == key) return _regionLabels;
    _regionKey = key;
    final grid = AtlasLabelCollisionGrid();
    final labels = <AtlasMapLabel>[];
    for (final region in regions.entries) {
      final painter = _regionPainters.putIfAbsent(
        region.key,
        () => TextPainter(
          text: TextSpan(text: region.key, style: regionStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(),
      );
      final center = Offset(
        region.value.dx * size.width * scale,
        region.value.dy * size.height * scale,
      );
      final rect = Rect.fromCenter(
        center: center,
        width: painter.width + 8,
        height: painter.height + 4,
      );
      if (grid.tryInsert(rect)) {
        labels.add(AtlasMapLabel(
          text: region.key,
          anchor: region.value,
          rect: rect,
          textPainter: painter,
        ));
      }
    }
    return _regionLabels = List.unmodifiable(labels);
  }

  void dispose() {
    _clearClusters();
    for (final painter in _regionPainters.values) {
      painter.dispose();
    }
    _regionPainters.clear();
    _regionLabels = const [];
  }
}
