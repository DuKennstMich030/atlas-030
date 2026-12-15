import 'package:flutter/material.dart';

import 'atlas_map_palette.dart';
import 'map_geometry.dart';

class AtlasVectorPainter extends CustomPainter {
  const AtlasVectorPainter({
    required this.points,
    required this.landmasses,
    required this.highways,
    required this.labels,
    required this.scale,
    this.selectedPinId,
  });

  final List<AtlasMapPoint> points;
  final List<Path> landmasses;
  final List<Path> highways;
  final List<AtlasMapLabel> labels;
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

    final landPaint = Paint()
      ..color = AtlasMapPalette.land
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
      canvas.drawPath(landmass, landPaint);
      canvas.drawPath(landmass, coastUnderlayPaint);
      canvas.drawPath(landmass, coastPaint);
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

    final markerRadius = 5.5 / mapScale;
    final selectedPaint = Paint()..color = AtlasMapPalette.accent;
    final routePaint = Paint()..color = AtlasMapPalette.coastLight;
    final safehousePaint = Paint()..color = AtlasMapPalette.accent;
    final pinPaint = Paint()..color = AtlasMapPalette.text;
    for (final point in points) {
      final offset = Offset(point.x * size.width, point.y * size.height);
      final isSelected =
          point.kind == AtlasMapPointKind.pin && point.id == selectedPinId;
      final paint = switch (point.kind) {
        AtlasMapPointKind.safehouse => safehousePaint,
        AtlasMapPointKind.pin when isSelected => selectedPaint,
        AtlasMapPointKind.pin when point.isRadar => routePaint,
        AtlasMapPointKind.pin => pinPaint,
      };
      final radius = isSelected ? markerRadius * 1.5 : markerRadius;
      canvas.drawCircle(offset, radius, paint);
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
    for (final label in labels) {
      _paintLabel(canvas, label, mapScale);
    }
  }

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
      !identical(labels, oldDelegate.labels) ||
      scale != oldDelegate.scale ||
      selectedPinId != oldDelegate.selectedPinId;
}
