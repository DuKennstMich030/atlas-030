import 'package:flutter/material.dart';

import 'atlas_map_palette.dart';

const atlasDistrictAnchors = <String, Offset>{
  'NORDHAFEN': Offset(.32, .135),
  'ALTSTADT-KAI': Offset(.37, .36),
  'KORALLENBUCHT': Offset(.21, .58),
  'INDUSTRIE-PIER': Offset(.69, .43),
  'LAGUNEN-INSEL': Offset(.85, .09),
  'SÜDKAP': Offset(.53, .84),
};

const _coasts = [
  [
    Offset(.08, .27), Offset(.11, .17), Offset(.23, .10), Offset(.38, .08),
    Offset(.47, .12), Offset(.50, .20), Offset(.61, .14), Offset(.71, .15),
    Offset(.80, .20), Offset(.81, .29), Offset(.73, .32), Offset(.67, .30),
    Offset(.59, .34), Offset(.61, .40), Offset(.70, .44), Offset(.79, .41),
    Offset(.85, .48), Offset(.86, .59), Offset(.79, .65), Offset(.70, .66),
    Offset(.62, .70), Offset(.60, .75), Offset(.68, .84), Offset(.61, .91),
    Offset(.57, .96), Offset(.45, .94), Offset(.38, .89), Offset(.32, .87),
    Offset(.32, .78), Offset(.26, .76), Offset(.17, .81), Offset(.08, .77),
    Offset(.07, .68), Offset(.10, .58), Offset(.19, .53), Offset(.17, .49),
    Offset(.12, .46), Offset(.18, .41), Offset(.26, .37), Offset(.24, .33),
    Offset(.16, .37), Offset(.08, .33),
  ],
  [
    Offset(.88, .11), Offset(.94, .12), Offset(.98, .18), Offset(.98, .25),
    Offset(.95, .29), Offset(.97, .35), Offset(.95, .42), Offset(.89, .41),
    Offset(.86, .35), Offset(.88, .29), Offset(.84, .25), Offset(.84, .19),
  ],
  [
    Offset(.79, .72), Offset(.85, .69), Offset(.93, .69), Offset(.96, .73),
    Offset(.91, .78), Offset(.89, .84), Offset(.83, .84), Offset(.82, .79),
    Offset(.75, .77),
  ],
  [
    Offset(.11, .87), Offset(.17, .87), Offset(.21, .90), Offset(.19, .93),
    Offset(.10, .92), Offset(.08, .89),
  ],
];

const _parks = [
  [
    Offset(.39, .09), Offset(.61, .08), Offset(.78, .15), Offset(.80, .27),
    Offset(.68, .32), Offset(.58, .34), Offset(.48, .30), Offset(.44, .21),
  ],
  [
    Offset(.09, .54), Offset(.21, .54), Offset(.27, .61), Offset(.26, .70),
    Offset(.16, .78), Offset(.07, .77),
  ],
  [
    Offset(.37, .62), Offset(.49, .63), Offset(.56, .71), Offset(.68, .77),
    Offset(.67, .94), Offset(.51, .97), Offset(.39, .89), Offset(.32, .74),
  ],
  [
    Offset(.90, .10), Offset(.99, .13), Offset(.95, .24), Offset(.88, .25),
  ],
  [
    Offset(.85, .69), Offset(.96, .70), Offset(.95, .85), Offset(.81, .87),
  ],
];

const _highways = [
  [
    Offset(.14, .26), Offset(.29, .21), Offset(.37, .24), Offset(.43, .32),
    Offset(.40, .43), Offset(.32, .51), Offset(.32, .63), Offset(.43, .71),
    Offset(.48, .82), Offset(.56, .88),
  ],
  [
    Offset(.16, .69), Offset(.28, .64), Offset(.40, .58), Offset(.50, .48),
    Offset(.61, .48), Offset(.70, .53), Offset(.79, .56),
  ],
  [
    Offset(.37, .24), Offset(.49, .24), Offset(.60, .22), Offset(.72, .24),
    Offset(.79, .25),
  ],
  [Offset(.87, .24), Offset(.91, .27), Offset(.91, .34), Offset(.93, .38)],
];

const _bridges = [
  [Offset(.78, .25), Offset(.82, .25), Offset(.88, .24)],
  [Offset(.76, .64), Offset(.79, .68), Offset(.81, .73)],
  [Offset(.21, .79), Offset(.18, .83), Offset(.17, .88)],
];

class AtlasCartography {
  AtlasCartography(Size size)
      : coast = Path(),
        interior = Path(),
        parks = Path(),
        urban = Path(),
        docks = Path(),
        blocks = Path(),
        streets = Path(),
        highways = Path(),
        bridges = Path(),
        piers = Path(),
        runway = Path(),
        runwayMarkings = Path(),
        grid = Path() {
    Offset pixel(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    Path smooth(List<Offset> points, {bool closed = false}) {
      final path = Path();
      final start = closed ? Offset.lerp(points.last, points.first, .5)! : points.first;
      final first = pixel(start);
      path.moveTo(first.dx, first.dy);
      for (var index = closed ? 0 : 1; index < points.length - (closed ? 0 : 1); index++) {
        final control = pixel(points[index]);
        final end = pixel(Offset.lerp(points[index], points[(index + 1) % points.length], .5)!);
        path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      }
      if (closed) {
        path.close();
      } else {
        final end = pixel(points.last);
        path.lineTo(end.dx, end.dy);
      }
      return path;
    }

    for (final outline in _coasts) {
      coast.addPath(smooth(outline, closed: true), Offset.zero);
      final center = outline.reduce((a, b) => a + b) / outline.length.toDouble();
      interior.addPath(smooth([
        for (final point in outline) Offset.lerp(center, point, .956)!,
      ], closed: true), Offset.zero);
    }
    for (final park in _parks) {
      parks.addPath(smooth(park, closed: true), Offset.zero);
    }
    for (final road in _highways) {
      highways.addPath(smooth(road), Offset.zero);
    }
    for (final crossing in _bridges) {
      bridges.addPath(smooth(crossing), Offset.zero);
    }

    void neighborhood(Rect bounds, int cols, int rows, double lean, Path zone) {
      Offset point(double x, double y) => pixel(Offset(
        bounds.left + x * bounds.width + lean * (y - .5),
        bounds.top + y * bounds.height - lean * (x - .5),
      ));
      void quad(Path path, double left, double top, double right, double bottom) {
        path.addPolygon([
          point(left, top), point(right, top), point(right, bottom), point(left, bottom),
        ], true);
      }

      quad(zone, 0, 0, 1, 1);
      for (var col = 0; col <= cols; col++) {
        final a = point(col / cols, 0);
        final b = point(col / cols, 1);
        streets.moveTo(a.dx, a.dy);
        streets.lineTo(b.dx, b.dy);
      }
      for (var row = 0; row <= rows; row++) {
        final a = point(0, row / rows);
        final b = point(1, row / rows);
        streets.moveTo(a.dx, a.dy);
        streets.lineTo(b.dx, b.dy);
      }
      for (var col = 0; col < cols; col++) {
        for (var row = 0; row < rows; row++) {
          if ((col * 5 + row * 3) % 13 == 4) continue;
          final left = (col + .14) / cols;
          final right = (col + .84) / cols;
          final top = (row + .18) / rows;
          final bottom = (row + .82) / rows;
          if ((col + row) % 3 == 0) {
            final median = (top + bottom) / 2;
            quad(blocks, left, top, right, median - .04 / rows);
            quad(blocks, left, median + .04 / rows, right, bottom);
          } else {
            quad(blocks, left, top, right, bottom);
          }
        }
      }
    }

    neighborhood(const Rect.fromLTRB(.13, .17, .43, .31), 10, 5, -.035, urban);
    neighborhood(const Rect.fromLTRB(.25, .34, .51, .52), 9, 8, .065, urban);
    neighborhood(const Rect.fromLTRB(.21, .61, .37, .74), 6, 5, -.06, urban);
    neighborhood(const Rect.fromLTRB(.58, .46, .83, .64), 8, 5, .035, docks);
    neighborhood(const Rect.fromLTRB(.885, .24, .945, .38), 3, 5, -.014, urban);
    neighborhood(const Rect.fromLTRB(.46, .78, .56, .85), 4, 3, -.037, urban);

    for (final rect in [
      const Rect.fromLTRB(.14, .31, .155, .398),
      const Rect.fromLTRB(.18, .30, .192, .37),
      const Rect.fromLTRB(.76, .60, .77, .70),
      const Rect.fromLTRB(.79, .59, .803, .67),
      const Rect.fromLTRB(.83, .53, .91, .543),
      const Rect.fromLTRB(.83, .556, .89, .568),
      const Rect.fromLTRB(.26, .73, .28, .80),
    ]) {
      piers.addRect(Rect.fromPoints(pixel(rect.topLeft), pixel(rect.bottomRight)));
    }

    runway.addPolygon([
      for (final point in const [
        Offset(.494, .314), Offset(.608, .181), Offset(.625, .197), Offset(.511, .330),
      ]) pixel(point),
    ], true);
    const runwayStart = Offset(.507, .314);
    const runwayEnd = Offset(.610, .195);
    for (var dash = 0; dash < 8; dash++) {
      final a = pixel(Offset.lerp(runwayStart, runwayEnd, (dash + .12) / 8)!);
      final b = pixel(Offset.lerp(runwayStart, runwayEnd, (dash + .60) / 8)!);
      runwayMarkings.moveTo(a.dx, a.dy);
      runwayMarkings.lineTo(b.dx, b.dy);
    }
    for (var index = 1; index < 5; index++) {
      final x = size.width * index / 5;
      final y = size.height * index / 5;
      grid.moveTo(x, 0);
      grid.lineTo(x, size.height);
      grid.moveTo(0, y);
      grid.lineTo(size.width, y);
    }
  }

  final Path coast;
  final Path interior;
  final Path parks;
  final Path urban;
  final Path docks;
  final Path blocks;
  final Path streets;
  final Path highways;
  final Path bridges;
  final Path piers;
  final Path runway;
  final Path runwayMarkings;
  final Path grid;
}

/// Terrain layers; the HD map artwork is composited between [base] and
/// [overlay] so roads, labels, routes and pins always stay on top of it.
enum AtlasTerrainLayer { base, overlay, all }

class AtlasTerrainPainter extends CustomPainter {
  const AtlasTerrainPainter(
    this.geometry, {
    required this.detail,
    this.layer = AtlasTerrainLayer.all,
  });

  final AtlasCartography geometry;
  final bool detail;
  final AtlasTerrainLayer layer;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void area(Path path, Color color) => canvas.drawPath(path, fill..color = color);
    void line(Path path, Color color, double width) =>
        canvas.drawPath(path, stroke..color = color..strokeWidth = width);

    if (layer != AtlasTerrainLayer.overlay) {
      canvas.drawRect(Offset.zero & size, fill..color = AtlasMapPalette.ocean);
      line(geometry.coast, const Color(0xFF103170), 29);
      line(geometry.coast, const Color(0xFF0B2354), 25);
      line(geometry.coast, const Color(0xFF103170), 20);
      line(geometry.coast, const Color(0xFF153977), 13);
      line(geometry.coast, const Color(0xFF21447B), 8);
      area(geometry.coast, const Color(0xFF2E2A24));
      line(geometry.coast, const Color(0xFFA18359), .8);
      area(geometry.interior, const Color(0xFF172E37));
      canvas.save();
      canvas.clipPath(geometry.interior);
      area(geometry.parks, const Color(0xFF0E332E));
      line(geometry.parks, const Color(0xFF26564C), 1.1);
      area(geometry.urban, const Color(0xFF16233B));
      area(geometry.docks, const Color(0xFF1E293B));
      if (detail) {
        area(geometry.blocks, const Color(0xFF334861));
        line(geometry.blocks, const Color(0xFF52617A), .35);
      }
      canvas.restore();
    }
    if (layer == AtlasTerrainLayer.base) return;

    canvas.save();
    canvas.clipPath(geometry.interior);
    line(geometry.streets, const Color(0xFF5A677B), detail ? .8 : .48);
    area(geometry.runway, const Color(0xFF596674));
    line(geometry.runwayMarkings, const Color(0xFFF0E8CF), .8);
    canvas.restore();
    area(geometry.piers, const Color(0xFF637486));
    line(geometry.piers, const Color(0xFF9097A0), .65);
    line(geometry.highways, const Color(0xFF101620), 5);
    line(geometry.highways, const Color(0xFFD8A458), 3.25);
    line(geometry.highways, const Color(0xFFFFF1D2), .75);
    line(geometry.bridges, const Color(0xFF111827), 4.5);
    line(geometry.bridges, const Color(0xFFD3DEE8), 2.3);
    line(geometry.grid, const Color(0x355EA4D4), .65);
  }

  @override
  bool shouldRepaint(covariant AtlasTerrainPainter oldDelegate) =>
      geometry != oldDelegate.geometry ||
      detail != oldDelegate.detail ||
      layer != oldDelegate.layer;
}
