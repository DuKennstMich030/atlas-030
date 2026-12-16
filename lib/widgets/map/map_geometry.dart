import 'dart:math' as math;

import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import 'atlas_cartography.dart';

enum AtlasMapPointKind { pin, safehouse }
enum AtlasMapLabelKind { place, district, water }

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
}

class AtlasMapLabel {
  const AtlasMapLabel({
    required this.pointId,
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.secondary,
    required this.kind,
    required this.textPainter,
  });

  final String pointId;
  final String text;
  final double left;
  final double top;
  final double width;
  final double height;
  final bool secondary;
  final AtlasMapLabelKind kind;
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

class AtlasMapGridLabel {
  const AtlasMapGridLabel({
    required this.text,
    required this.x,
    required this.y,
    required this.textPainter,
  });

  final String text;
  final double x;
  final double y;
  final TextPainter textPainter;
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

/// Screen-space HUD areas (ORTE badge, KOORD. pill, zoom controls) that
/// zoomed pin labels must never cover.
List<Rect> atlasMapHudExclusions(Size viewport) => [
      const Rect.fromLTWH(0, 0, 116, 46),
      Rect.fromLTWH(math.max(0.0, viewport.width - 184), 0, 184, 46),
      Rect.fromLTWH(0, math.max(0.0, viewport.height - 70), 126, 70),
    ];

double clampAtlasLabelLeft(double left, double width, double viewportWidth) =>
    left.clamp(
      atlasLabelEdgeInset,
      math.max(atlasLabelEdgeInset, viewportWidth - width - atlasLabelEdgeInset),
    ).toDouble();

const _clusterAvoidDistricts = ['ALTSTADT-KAI', 'KORALLENBUCHT'];
const _clusterAvoidRadius = .075;

/// Pushes an overview cluster anchor slightly away from the busy
/// ALTSTADT-KAI and KORALLENBUCHT banners so they stay readable.
Offset nudgeAtlasClusterAnchor(Offset anchor) {
  var result = anchor;
  for (final name in _clusterAvoidDistricts) {
    final banner = atlasDistrictAnchors[name]!;
    final delta = result - banner;
    final distance = delta.distance;
    if (distance >= _clusterAvoidRadius) continue;
    final direction = distance < 1e-6 ? const Offset(0, 1) : delta / distance;
    result = banner + direction * _clusterAvoidRadius;
  }
  return Offset(
    result.dx.clamp(0.0, 1.0).toDouble(),
    result.dy.clamp(0.0, 1.0).toDouble(),
  );
}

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
    if (point.kind != AtlasMapPointKind.pin || point.id == selectedPinId) continue;
    final key = ((point.x / cell).floor(), (point.y / cell).floor());
    (bins[key] ??= []).add(point);
  }
  final clusters = <AtlasMapCluster>[];
  for (final group in bins.values) {
    if (group.length < 2) continue;
    final anchor = nudgeAtlasClusterAnchor(Offset(
      group.map((point) => point.x).reduce((a, b) => a + b) / group.length,
      group.map((point) => point.y).reduce((a, b) => a + b) / group.length,
    ));
    final x = anchor.dx;
    final y = anchor.dy;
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
}) =>
    AtlasMapPoint(
      id: pin.id,
      label: pin.title,
      category: pin.category,
      district: pin.district,
      x: pin.x.clamp(0.0, 1.0).toDouble(),
      y: pin.y.clamp(0.0, 1.0).toDouble(),
      kind: AtlasMapPointKind.pin,
      isPrimary: isPrimary,
      isRadar: isRadar,
    );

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

List<int> suppressAtlasLabelCollisions(
  List<Rect> rectangles, {
  required List<int> priorityOrder,
}) {
  final accepted = <int>[];
  for (final index in priorityOrder) {
    if (index < 0 ||
        index >= rectangles.length ||
        accepted.any((other) => rectangles[other].overlaps(rectangles[index]))) {
      continue;
    }
    accepted.add(index);
  }
  return List<int>.unmodifiable(accepted);
}
