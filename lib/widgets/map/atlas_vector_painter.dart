import 'package:flutter/material.dart';

import 'atlas_map_palette.dart';
import 'map_geometry.dart';

class AtlasVectorPainter extends CustomPainter {
  const AtlasVectorPainter({
    required this.points,
    required this.labels,
    required this.clusters,
    required this.gridLabels,
    required this.scale,
    this.selectedPinId,
  });

  final List<AtlasMapPoint> points;
  final List<AtlasMapLabel> labels;
  final List<AtlasMapCluster> clusters;
  final List<AtlasMapGridLabel> gridLabels;
  final double scale;
  final String? selectedPinId;

  @override
  void paint(Canvas canvas, Size size) {
    final mapScale = scale.clamp(.85, 6).toDouble();
    final fill = Paint();
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / mapScale;
    for (final label in gridLabels) {
      canvas.save();
      canvas.translate(label.x * size.width, label.y * size.height);
      canvas.scale(1 / mapScale);
      label.textPainter.paint(canvas, Offset.zero);
      canvas.restore();
    }

    for (final point in points) {
      final center = mapPointOffset(point, size);
      final safehouse = point.kind == AtlasMapPointKind.safehouse;
      final selected = !safehouse && point.id == selectedPinId;
      final color = selected || safehouse ? AtlasMapPalette.accent : _categoryColor(point.category);
      final radius = (selected || safehouse ? 7.5 : 5.0) / mapScale;
      canvas.drawCircle(center, radius, fill..color = color);
      canvas.drawCircle(center, radius, outline..color = AtlasMapPalette.background);
      if (safehouse) {
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 5 / mapScale, height: 5 / mapScale),
          fill..color = AtlasMapPalette.background,
        );
      } else {
        canvas.drawCircle(center, radius * .32, fill..color = AtlasMapPalette.text);
      }
      if (point.isPrimary) {
        canvas.drawCircle(center, radius + 3 / mapScale, outline..color = color.withValues(alpha: .44));
      }
    }
    for (final cluster in clusters) {
      final color = _categoryColor(cluster.category);
      canvas.save();
      canvas.translate(cluster.x * size.width, cluster.y * size.height);
      canvas.scale(1 / mapScale);
      final radius = cluster.count >= 10 ? 15.0 : 13.0;
      canvas.drawCircle(Offset.zero, radius + 3, fill..color = color.withValues(alpha: .24));
      canvas.drawCircle(Offset.zero, radius, fill..color = color);
      canvas.drawCircle(Offset.zero, radius - 2, fill..color = const Color(0xFFE6F5FF));
      final text = cluster.labelPainter;
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      canvas.restore();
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

  void _paintLabel(Canvas canvas, AtlasMapLabel label, double scale) {
    canvas.save();
    canvas.translate(label.left, label.top);
    canvas.scale(1 / scale);
    final water = label.kind == AtlasMapLabelKind.water;
    if (!water) {
      final district = label.kind == AtlasMapLabelKind.district;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, label.width, label.height),
        const Radius.circular(5),
      );
      canvas.drawRRect(rect, Paint()..color = district ? const Color(0xD9070D1A) : const Color(0xEE0E1629));
      canvas.drawRRect(
        rect,
        Paint()
          ..color = district ? const Color(0xFF748494) : const Color(0x9938BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .75,
      );
    }
    label.textPainter.paint(canvas, water ? const Offset(2, 2) : const Offset(6, 4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AtlasVectorPainter oldDelegate) =>
      points != oldDelegate.points ||
      labels != oldDelegate.labels ||
      clusters != oldDelegate.clusters ||
      gridLabels != oldDelegate.gridLabels ||
      scale != oldDelegate.scale ||
      selectedPinId != oldDelegate.selectedPinId;
}
