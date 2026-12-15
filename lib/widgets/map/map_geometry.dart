import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/material.dart';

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

class AtlasMapHit {
  const AtlasMapHit({
    required this.index,
    required this.distanceSquared,
  });

  final int index;
  final double distanceSquared;
}

AtlasMapPoint projectAtlasPin(
  AtlasPin pin, {
  required bool isPrimary,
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
