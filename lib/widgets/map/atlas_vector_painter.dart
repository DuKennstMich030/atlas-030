import 'package:material_ui/material_ui.dart';

import '../../models/atlas_spoiler.dart';
import '../../models/atlas_taxonomy.dart';
import 'atlas_map_palette.dart';
import 'map_geometry.dart';

Color atlasPinCategoryColor(String category) =>
    atlasCategoryFor(category)?.color ?? AtlasMapPalette.text;

IconData atlasPinCategoryIcon(String category) => category == 'SAFEHOUSE'
    ? Icons.home_rounded
    : atlasCategoryFor(category)?.icon ?? Icons.place;

/// Crimson-amber marker colors of `VERPASSBAR` entries.
const atlasMissableCrimson = Color(0xFFE0313F);
const atlasMissableAmber = Color(0xFFFFB347);

/// Selected-gold of the active `SUCH-KREIS` ring.
const atlasSelectedGold = Color(0xFFE8C15E);

/// Draws the `VERPASSBAR` diamond centered on [center] with half-diagonal
/// [radius] in the current canvas units.
void paintAtlasMissableDiamond(Canvas canvas, Offset center, double radius) {
  final diamond = Path()
    ..moveTo(center.dx, center.dy - radius)
    ..lineTo(center.dx + radius, center.dy)
    ..lineTo(center.dx, center.dy + radius)
    ..lineTo(center.dx - radius, center.dy)
    ..close();
  canvas.drawPath(
    diamond,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [atlasMissableAmber, atlasMissableCrimson],
      ).createShader(Rect.fromCircle(center: center, radius: radius)),
  );
  canvas.drawPath(
    diamond,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .22
      ..color = const Color(0xE6070709),
  );
}

/// Pins, search circles, clusters and region names over the HD map. Every
/// marker is inverse-scaled so it keeps its screen size while zooming.
class AtlasVectorPainter extends CustomPainter {
  const AtlasVectorPainter({
    required this.points,
    required this.clusters,
    required this.scale,
    this.regionLabels = const [],
    this.selectedPinId,
    this.focusedPinId,
  });

  final List<AtlasMapPoint> points;
  final List<AtlasMapCluster> clusters;
  final List<AtlasMapLabel> regionLabels;
  final double scale;
  final String? selectedPinId;
  final String? focusedPinId;

  static final _iconPainters = <int, TextPainter>{};

  static TextPainter _icon(IconData icon) => _iconPainters.putIfAbsent(
        icon.codePoint,
        () => TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              fontSize: 12,
              color: const Color(0xFF07111D),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );

  @override
  void paint(Canvas canvas, Size size) {
    final mapScale = scale.clamp(.5, 6).toDouble();
    final fill = Paint();
    final stroke = Paint()..style = PaintingStyle.stroke;

    for (final point in points.where((point) => point.isShielded)) {
      final selected = point.id == selectedPinId;
      final color = atlasPinCategoryColor(point.category);
      final center = mapPointOffset(point, size);
      final radius = atlasSearchCircleRadius * size.width;
      canvas.drawCircle(center, radius, fill..color = color.withValues(alpha: .14));
      canvas.drawCircle(
        center,
        radius,
        stroke
          ..color = selected ? atlasSelectedGold : color.withValues(alpha: .75)
          ..strokeWidth = (selected ? 2.4 : 1.4) / mapScale,
      );
      if (point.isMissable && !point.isCompleted) {
        paintAtlasMissableDiamond(canvas, center, 6 / mapScale);
      }
    }

    for (final point in points.where((point) => !point.isShielded)) {
      final emphasized = point.id == selectedPinId || point.id == focusedPinId;
      final safehouse = point.kind == AtlasMapPointKind.safehouse;
      final color = safehouse
          ? AtlasMapPalette.accent
          : atlasPinCategoryColor(point.category)
              .withValues(alpha: point.isCompleted ? .5 : 1);
      canvas.save();
      canvas.translate(point.x * size.width, point.y * size.height);
      canvas.scale(1 / mapScale);
      final radius = emphasized || safehouse ? 11.5 : 9.0;
      if (point.isPrimary) {
        canvas.drawCircle(
          Offset.zero,
          radius + 3.5,
          stroke
            ..color = color.withValues(alpha: .5)
            ..strokeWidth = 1.5,
        );
      }
      canvas.drawCircle(Offset.zero, radius + 1.5, fill..color = const Color(0xE6070709));
      canvas.drawCircle(Offset.zero, radius, fill..color = color);
      final icon = _icon(atlasPinCategoryIcon(point.category));
      final iconScale = radius / 9;
      canvas.scale(iconScale);
      icon.paint(canvas, Offset(-icon.width / 2, -icon.height / 2));
      if (point.isMissable && !point.isCompleted) {
        // Canvas units are scaled by `radius / 9` here.
        paintAtlasMissableDiamond(canvas, const Offset(7, -7), 5);
      }
      canvas.restore();
    }

    for (final cluster in clusters) {
      final color = atlasPinCategoryColor(cluster.category);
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

    final opacity = atlasRegionLabelOpacity(scale);
    if (opacity > 0) {
      for (final label in regionLabels) {
        canvas.save();
        canvas.translate(label.anchor.dx * size.width, label.anchor.dy * size.height);
        canvas.scale(1 / mapScale);
        final text = label.textPainter;
        final origin = Offset(-text.width / 2, -text.height / 2);
        if (opacity < 1) {
          canvas.saveLayer(
            (origin & text.size).inflate(6),
            Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
          );
        }
        text.paint(canvas, origin);
        if (opacity < 1) canvas.restore();
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant AtlasVectorPainter oldDelegate) =>
      points != oldDelegate.points ||
      clusters != oldDelegate.clusters ||
      regionLabels != oldDelegate.regionLabels ||
      scale != oldDelegate.scale ||
      selectedPinId != oldDelegate.selectedPinId ||
      focusedPinId != oldDelegate.focusedPinId;
}
