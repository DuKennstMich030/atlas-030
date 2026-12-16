import 'package:flutter/material.dart';

import 'atlas_map_palette.dart';
import 'map_geometry.dart';

class AtlasVectorPainter extends CustomPainter {
  const AtlasVectorPainter({
    required this.points,
    required this.landmasses,
    required this.highways,
    required this.bathymetry,
    required this.bridges,
    required this.portStructures,
    required this.buildings,
    required this.labels,
    required this.clusters,
    required this.gridLabels,
    required this.scale,
    this.selectedPinId,
  });

  final List<AtlasMapPoint> points;
  final List<Path> landmasses;
  final List<Path> highways;
  final List<Path> bathymetry;
  final List<Path> bridges;
  final List<Path> portStructures;
  final List<Path> buildings;
  final List<AtlasMapLabel> labels;
  final List<AtlasMapCluster> clusters;
  final List<AtlasMapGridLabel> gridLabels;
  final double scale;
  final String? selectedPinId;

  @override
  void paint(Canvas canvas, Size size) {
    final mapScale = scale.clamp(0.85, 6).toDouble();
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AtlasMapPalette.ocean,
    );
    _paintOceanGrid(canvas, size);
    for (final label in gridLabels) {
      canvas.save();
      canvas.translate(label.x * size.width, label.y * size.height);
      canvas.scale(1 / mapScale);
      label.textPainter.paint(canvas, Offset.zero);
      canvas.restore();
    }

    final contourPaint = Paint()
      ..color = AtlasMapPalette.bathymetry.withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 / mapScale;
    for (final contour in bathymetry) {
      canvas.drawPath(contour, contourPaint);
    }

    final landPaint = Paint()
      ..style = PaintingStyle.fill;
    final coastUnderlayPaint = Paint()
      ..color = AtlasMapPalette.ocean
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 / mapScale;
    final coastPaint = Paint()
      ..color = AtlasMapPalette.coast
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25 / mapScale;
    for (final landmass in landmasses) {
      landPaint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AtlasMapPalette.landLight, AtlasMapPalette.land],
      ).createShader(landmass.getBounds());
      canvas.drawPath(landmass, landPaint);
      landPaint.shader = null;
      canvas.drawPath(landmass, coastUnderlayPaint);
      canvas.drawPath(landmass, coastPaint);
    }

    final buildingFill = Paint()
      ..color = AtlasMapPalette.architecture.withValues(alpha: 0.36)
      ..style = PaintingStyle.fill;
    final buildingOutline = Paint()
      ..color = AtlasMapPalette.text.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7 / mapScale;
    if (mapScale >= 1.45) {
      for (final building in buildings) {
        canvas.drawPath(building, buildingFill);
        canvas.drawPath(building, buildingOutline);
      }
    }

    final pierFill = Paint()
      ..color = AtlasMapPalette.pier.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    for (final structure in portStructures) {
      canvas.drawPath(structure, pierFill);
    }

    final highwayOutlinePaint = Paint()
      ..color = AtlasMapPalette.land
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 4.2 / mapScale;
    final highwayPaint = Paint()
      ..color = AtlasMapPalette.coastLight
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.4 / mapScale;
    for (final highway in highways) {
      canvas.drawPath(highway, highwayOutlinePaint);
      canvas.drawPath(highway, highwayPaint);
    }

    final bridgeOutlinePaint = Paint()
      ..color = AtlasMapPalette.landLight
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5 / mapScale;
    final bridgePaint = Paint()
      ..color = AtlasMapPalette.text
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2 / mapScale;
    for (final bridge in bridges) {
      canvas.drawPath(bridge, bridgeOutlinePaint);
      canvas.drawPath(bridge, bridgePaint);
    }

    final markerRadius = 5.5 / mapScale;
    final selectedPaint = Paint()..color = AtlasMapPalette.accent;
    final safehousePaint = Paint()..color = AtlasMapPalette.accent;
    final pinPaint = Paint()..color = AtlasMapPalette.text;
    final pinOutlinePaint = Paint()
      ..color = AtlasMapPalette.background
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / mapScale;
    for (final point in points) {
      final world = projectAtlasWorldCoordinate(Offset(point.x, point.y));
      final normalized = world.toNormalized();
      final offset = Offset(normalized.dx * size.width, normalized.dy * size.height);
      final isSelected =
          point.kind == AtlasMapPointKind.pin && point.id == selectedPinId;
      final paint = switch (point.kind) {
        AtlasMapPointKind.safehouse => safehousePaint,
        AtlasMapPointKind.pin when isSelected => selectedPaint,
        AtlasMapPointKind.pin =>
          Paint()..color = _categoryColor(point.category),
      };
      final radius = isSelected ? markerRadius * 1.5 : markerRadius;
      canvas.drawCircle(offset, radius, paint);
      if (point.kind == AtlasMapPointKind.pin) {
        canvas.drawCircle(offset, radius, pinOutlinePaint);
        canvas.drawCircle(
          offset,
          radius * 0.34,
          Paint()..color = isSelected ? AtlasMapPalette.background : pinPaint.color,
        );
      }
      if (isSelected ||
          point.isRadar ||
          point.kind == AtlasMapPointKind.safehouse) {
        final haloColor =
            isSelected || point.kind == AtlasMapPointKind.safehouse
                ? const Color(0x4038BDF8)
                : const Color(0x402472DB);
        canvas.drawCircle(
          offset,
          radius + 3 / mapScale,
          Paint()
            ..color = haloColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 / mapScale,
        );
      }

    }
    for (final cluster in clusters) {
      final center = Offset(cluster.x * size.width, cluster.y * size.height);
      final radius = 13 / mapScale;
      final accent = _categoryColor(cluster.category);
      canvas.drawCircle(
        center,
        radius + 3 / mapScale,
        Paint()..color = accent.withValues(alpha: .18),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / mapScale,
      );
      canvas.drawCircle(
        center,
        radius - 3 / mapScale,
        Paint()..color = const Color(0xFFE6F5FF),
      );
      cluster.labelPainter.paint(
        canvas,
        Offset(
          center.dx - cluster.labelPainter.width / 2,
          center.dy - cluster.labelPainter.height / 2,
        ),
      );
    }
    for (final label in labels) {
      _paintLabel(canvas, label, mapScale);
    }
  }

  Color _categoryColor(String category) => switch (category) {
        'landmark' => const Color(0xFFFFC857),
        'collectible' => const Color(0xFF76E0B5),
        'intel' => const Color(0xFF8FBDFF),
        'stash' => const Color(0xFFFF8F70),
        'safe' => const Color(0xFFD8A8FF),
        _ => AtlasMapPalette.text,
      };

  void _paintLabel(Canvas canvas, AtlasMapLabel label, double mapScale) {
    final horizontalPadding =
        label.kind == AtlasMapLabelKind.water ? 2.0 : 6.0;
    final verticalPadding = label.kind == AtlasMapLabelKind.water ? 2.0 : 4.0;
    canvas.save();
    canvas.translate(label.left, label.top);
    canvas.scale(1 / mapScale);
    if (label.kind != AtlasMapLabelKind.water) {
      final isDistrict = label.kind == AtlasMapLabelKind.district;
      final background = isDistrict
          ? const Color(0xB20E1629)
          : label.secondary
              ? const Color(0xD90B2354)
              : const Color(0xF20E1629);
      final border = isDistrict
          ? const Color(0x9938BDF8)
          : label.secondary
              ? const Color(0x661854B0)
              : const Color(0x9938BDF8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, label.width, label.height),
          const Radius.circular(5),
        ),
        Paint()..color = background,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, label.width, label.height),
          const Radius.circular(5),
        ),
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.75,
      );
    }
    label.textPainter.paint(
      canvas,
      Offset(horizontalPadding, verticalPadding),
    );
    canvas.restore();
  }

  void _paintOceanGrid(Canvas canvas, Size size) {
    final mapScale = scale.clamp(0.85, 6).toDouble();
    final paint = Paint()
      ..color = const Color(0x182472DB)
      ..strokeWidth = 1 / mapScale;
    for (var index = 1; index < 8; index++) {
      final x = size.width * index / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var index = 1; index < 5; index++) {
      final y = size.height * index / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant AtlasVectorPainter oldDelegate) =>
      !identical(points, oldDelegate.points) ||
      !identical(landmasses, oldDelegate.landmasses) ||
      !identical(highways, oldDelegate.highways) ||
      !identical(bathymetry, oldDelegate.bathymetry) ||
      !identical(bridges, oldDelegate.bridges) ||
      !identical(portStructures, oldDelegate.portStructures) ||
      !identical(buildings, oldDelegate.buildings) ||
      !identical(labels, oldDelegate.labels) ||
      !identical(clusters, oldDelegate.clusters) ||
      !identical(gridLabels, oldDelegate.gridLabels) ||
      scale != oldDelegate.scale ||
      selectedPinId != oldDelegate.selectedPinId;
}
