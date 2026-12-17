import 'dart:math' as math;

import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../models/atlas_spoiler.dart';

enum AtlasMapPointKind { pin, safehouse }

/// The six real regions of the bundled HD map, anchored on the artwork.
const atlasRegionAnchors = <String, Offset>{
  'VICE CITY': Offset(.765, .40),
  'AMBROSIA': Offset(.535, .30),
  'PORT GELLHORN': Offset(.215, .37),
  'MOUNT KALAGA': Offset(.30, .145),
  'GRASSRIVERS': Offset(.42, .665),
  'LEONIDA KEYS': Offset(.35, .865),
};

/// Region names are an overview aid: fully visible up to 1.6×, faded out
/// by 2.0×.
double atlasRegionLabelOpacity(double scale) => scale <= 1.6
    ? 1
    : scale >= 2.0
        ? 0
        : (2.0 - scale) / .4;

class AtlasMapPoint {
  const AtlasMapPoint({
    required this.id,
    required this.label,
    required this.category,
    this.district = '',
    required this.x,
    required this.y,
    required this.kind,
    this.isPrimary = false,
    this.isRadar = false,
    this.isCompleted = false,
    this.isShielded = false,
  });

  final String id;
  final String label;
  final String category;
  final String district;
  final double x;
  final double y;
  final AtlasMapPointKind kind;
  final bool isPrimary;
  final bool isRadar;
  final bool isCompleted;

  /// Drawn as a search circle; [x]/[y] are then the circle center.
  final bool isShielded;
}

/// A region name drawn at a constant screen size; [rect] is in screen
/// space relative to the scaled map origin.
class AtlasMapLabel {
  const AtlasMapLabel({
    required this.text,
    required this.anchor,
    required this.rect,
    required this.textPainter,
  });

  final String text;
  final Offset anchor;
  final Rect rect;
  final TextPainter textPainter;
}

class AtlasWorldCoordinate {
  const AtlasWorldCoordinate({
    required this.eastMeters,
    required this.northMeters,
  });

  final double eastMeters;
  final double northMeters;

  int get x => eastMeters.round();
  int get y => northMeters.round();
  String get formatted => '$x, $y';

  Offset toNormalized() => Offset(
        eastMeters / (AppConfig.mapWidthKm * 1000) + .5,
        .5 - northMeters / (AppConfig.mapHeightKm * 1000),
      );

  @override
  bool operator ==(Object other) =>
      other is AtlasWorldCoordinate && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

class AtlasMapCluster {
  const AtlasMapCluster({
    required this.points,
    required this.x,
    required this.y,
    required this.category,
    required this.labelPainter,
  });

  final List<AtlasMapPoint> points;
  final double x;
  final double y;
  final String category;
  final TextPainter labelPainter;
  int get count => points.length;
}

class AtlasMapHit {
  const AtlasMapHit({
    required this.index,
    required this.distanceSquared,
  });

  final int index;
  final double distanceSquared;
}

int atlasMapZoomBucket(double scale) => scale < 1.35 ? 0 : scale < 1.80 ? 1 : 2;

const atlasLabelEdgeInset = 12.0;

double clampAtlasLabelLeft(double left, double width, double viewportWidth) =>
    left.clamp(
      atlasLabelEdgeInset,
      math.max(atlasLabelEdgeInset, viewportWidth - width - atlasLabelEdgeInset),
    ).toDouble();

AtlasWorldCoordinate projectAtlasWorldCoordinate(Offset normalized) =>
    AtlasWorldCoordinate(
      eastMeters: (normalized.dx.clamp(0.0, 1.0).toDouble() - .5) *
          AppConfig.mapWidthKm *
          1000,
      northMeters: (.5 - normalized.dy.clamp(0.0, 1.0).toDouble()) *
          AppConfig.mapHeightKm *
          1000,
    );

List<AtlasMapCluster> clusterAtlasMapPoints(
  List<AtlasMapPoint> points, {
  required int zoomBucket,
  String? selectedPinId,
}) {
  if (zoomBucket == 2) return const [];
  final cell = zoomBucket == 0 ? .24 : .095;
  final bins = <(int, int), List<AtlasMapPoint>>{};
  for (final point in points) {
    if (point.kind != AtlasMapPointKind.pin ||
        point.id == selectedPinId ||
        point.isShielded) {
      continue;
    }
    final key = ((point.x / cell).floor(), (point.y / cell).floor());
    (bins[key] ??= []).add(point);
  }
  final clusters = <AtlasMapCluster>[];
  for (final group in bins.values) {
    if (group.length < 2) continue;
    final x = group.map((point) => point.x).reduce((a, b) => a + b) / group.length;
    final y = group.map((point) => point.y).reduce((a, b) => a + b) / group.length;
    final categories = <String, int>{};
    for (final point in group) {
      categories.update(point.category, (count) => count + 1, ifAbsent: () => 1);
    }
    final category = categories.entries.reduce(
      (first, second) => first.value >= second.value ? first : second,
    ).key;
    final painter = TextPainter(
      text: TextSpan(
        text: '${group.length}',
        style: const TextStyle(
          color: Color(0xFF07111D),
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    clusters.add(
      AtlasMapCluster(
        points: List.unmodifiable(group),
        x: x,
        y: y,
        category: category,
        labelPainter: painter,
      ),
    );
  }
  return List.unmodifiable(clusters);
}

AtlasMapPoint projectAtlasPin(
  AtlasPin pin, {
  required bool isPrimary,
  bool isRadar = false,
  bool isCompleted = false,
  bool isShielded = false,
}) {
  final position = isShielded ? pin.searchCircleCenter : Offset(pin.x, pin.y);
  return AtlasMapPoint(
    id: pin.id,
    label: pin.title,
    category: pin.category,
    district: pin.district,
    x: position.dx.clamp(0.0, 1.0).toDouble(),
    y: position.dy.clamp(0.0, 1.0).toDouble(),
    kind: AtlasMapPointKind.pin,
    isPrimary: isPrimary,
    isRadar: isRadar,
    isCompleted: isCompleted,
    isShielded: isShielded,
  );
}

AtlasMapPoint projectAtlasSafehouse(AtlasSafehouse safehouse) =>
    AtlasMapPoint(
      id: safehouse.id,
      label: safehouse.name,
      category: 'SAFEHOUSE',
      district: safehouse.district,
      x: safehouse.x.clamp(0.0, 1.0).toDouble(),
      y: safehouse.y.clamp(0.0, 1.0).toDouble(),
      kind: AtlasMapPointKind.safehouse,
      isPrimary: true,
    );

Offset mapPointOffset(AtlasMapPoint point, Size size) =>
    Offset(point.x * size.width, point.y * size.height);

AtlasMapHit? nearestAtlasMapPoint(
  List<AtlasMapPoint> points,
  Offset position,
  Size size,
) {
  if (points.isEmpty || size.isEmpty) return null;

  var nearestIndex = -1;
  var nearestDistanceSquared = double.infinity;
  for (var index = 0; index < points.length; index++) {
    final offset = mapPointOffset(points[index], size);
    final dx = offset.dx - position.dx;
    final dy = offset.dy - position.dy;
    final distanceSquared = dx * dx + dy * dy;
    if (distanceSquared < nearestDistanceSquared) {
      nearestDistanceSquared = distanceSquared;
      nearestIndex = index;
    }
  }
  return nearestIndex < 0
      ? null
      : AtlasMapHit(
          index: nearestIndex,
          distanceSquared: nearestDistanceSquared,
        );
}

bool isAtlasMapHitWithinTouchTarget(
  AtlasMapHit hit, {
  required double scale,
  double radius = 44,
}) {
  final safeScale = scale.clamp(0.85, 6).toDouble();
  final mapSpaceRadius = radius / safeScale;
  return hit.distanceSquared <= mapSpaceRadius * mapSpaceRadius;
}

AtlasMapCluster? nearestAtlasMapCluster(
  List<AtlasMapCluster> clusters,
  Offset position,
  Size size, {
  required double scale,
  double radius = 44,
}) {
  final safeScale = scale.clamp(.85, 6).toDouble();
  final radiusSquared = (radius / safeScale) * (radius / safeScale);
  AtlasMapCluster? nearest;
  var nearestDistanceSquared = double.infinity;
  for (final cluster in clusters) {
    final center = Offset(cluster.x * size.width, cluster.y * size.height);
    final dx = center.dx - position.dx;
    final dy = center.dy - position.dy;
    final distanceSquared = dx * dx + dy * dy;
    if (distanceSquared <= radiusSquared &&
        distanceSquared < nearestDistanceSquared) {
      nearest = cluster;
      nearestDistanceSquared = distanceSquared;
    }
  }
  return nearest;
}

/// Uniform 2D grid of accepted label rectangles: a candidate is only
/// compared with rectangles registered in the cells it touches.
class AtlasLabelCollisionGrid {
  AtlasLabelCollisionGrid({this.cellSize = 64});

  final double cellSize;
  final _cells = <(int, int), List<Rect>>{};

  Iterable<(int, int)> _cellsOf(Rect rect) sync* {
    final left = (rect.left / cellSize).floor();
    final right = (rect.right / cellSize).floor();
    final top = (rect.top / cellSize).floor();
    final bottom = (rect.bottom / cellSize).floor();
    for (var column = left; column <= right; column++) {
      for (var row = top; row <= bottom; row++) {
        yield (column, row);
      }
    }
  }

  bool overlaps(Rect rect) => _cellsOf(rect).any(
        (cell) => _cells[cell]?.any((other) => other.overlaps(rect)) ?? false,
      );

  /// Registers [rect] unless it overlaps an accepted rectangle.
  bool tryInsert(Rect rect) {
    if (overlaps(rect)) return false;
    for (final cell in _cellsOf(rect)) {
      (_cells[cell] ??= []).add(rect);
    }
    return true;
  }
}

List<int> suppressAtlasLabelCollisions(
  List<Rect> rectangles, {
  required List<int> priorityOrder,
}) {
  final grid = AtlasLabelCollisionGrid();
  return List<int>.unmodifiable([
    for (final index in priorityOrder)
      if (index >= 0 &&
          index < rectangles.length &&
          grid.tryInsert(rectangles[index]))
        index,
  ]);
}
