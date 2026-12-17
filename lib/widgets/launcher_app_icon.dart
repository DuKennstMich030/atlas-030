import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum LauncherGlyph {
  map, book, progress, key, compass, clock, palette, document,
  profile, shield, districts, info, share, packs,
}

class LauncherAppIcon extends StatelessWidget {
  const LauncherAppIcon({
    super.key,
    required this.label,
    required this.glyph,
    required this.accent,
    required this.onTap,
    this.isNew = false,
  });

  final String label;
  final LauncherGlyph glyph;
  final Color accent;
  final VoidCallback onTap;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(18);
    return Semantics(
      button: true,
      label: isNew ? '$label, neu' : label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: corners,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Column(
            children: [
              SizedBox.square(
                key: ValueKey('launcher-icon-${glyph.name}'),
                dimension: 64,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: corners,
                    border: Border.all(color: accent.withValues(alpha: .64)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(accent, Colors.white, .34)!,
                        Color.lerp(accent, const Color(0xFF15233C), .58)!,
                        const Color(0xFF090F21),
                      ],
                      stops: const [0, .35, 1],
                    ),
                  ),
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _GlyphPainter(glyph, accent, isNew)),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: SizedBox(
                  height: 15,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black, offset: Offset(0, 1))],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.accent, this.isNew);

  final LauncherGlyph glyph;
  final Color accent;
  final bool isNew;

  @override
  void paint(Canvas canvas, Size size) {
    final sheen = Path()
      ..moveTo(12, 12)
      ..quadraticBezierTo(16, 5, 29, 5)
      ..lineTo(46, 5)
      ..quadraticBezierTo(40, 10, 25, 10)
      ..close();
    canvas.drawPath(sheen, Paint()..color = const Color(0x91FFFFFF));
    final ink = Paint()
      ..color = const Color(0xFFF4FAFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double endX, double endY) =>
        canvas.drawLine(Offset(x, y), Offset(endX, endY), ink);
    void ring(double x, double y, double radius) =>
        canvas.drawCircle(Offset(x, y), radius, ink);
    void shape(List<Offset> points) =>
        canvas.drawPath(Path()..addPolygon(points, true), ink);
    void box(double x, double y, double w, double h) => canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(2)),
          ink,
        );

    switch (glyph) {
      case LauncherGlyph.map:
        shape(const [Offset(17, 23), Offset(27, 18), Offset(37, 23), Offset(47, 18),
          Offset(47, 42), Offset(37, 47), Offset(27, 42), Offset(17, 47)]);
        line(27, 19, 27, 41);
        line(37, 24, 37, 46);
      case LauncherGlyph.packs:
        shape(const [Offset(15, 25), Offset(32, 17), Offset(49, 25), Offset(32, 33)]);
        for (final y in [32.0, 39.0]) {
          line(15, y, 32, y + 8);
          line(32, y + 8, 49, y);
        }
      case LauncherGlyph.book:
        box(18, 19, 28, 27);
        line(32, 20, 32, 45);
        line(23, 28, 27, 28);
        line(37, 28, 41, 28);
        line(23, 34, 27, 34);
        line(37, 34, 41, 34);
      case LauncherGlyph.progress:
        line(18, 45, 47, 45);
        box(20, 35, 5, 10);
        box(30, 29, 5, 16);
        box(40, 20, 5, 25);
      case LauncherGlyph.key:
        ring(25, 24, 8);
        line(31, 30, 45, 44);
        line(38, 37, 42, 33);
        line(42, 41, 46, 37);
      case LauncherGlyph.compass:
        ring(32, 32, 15);
        shape(const [Offset(38, 24), Offset(35, 35), Offset(25, 40), Offset(29, 29)]);
      case LauncherGlyph.clock:
        ring(32, 34, 12);
        line(32, 34, 32, 26);
        line(32, 34, 39, 36);
        line(28, 17, 36, 17);
      case LauncherGlyph.palette:
        ring(32, 32, 14);
        ring(26, 26, 2);
        ring(36, 25, 2);
        ring(40, 34, 2);
        ring(29, 39, 3);
      case LauncherGlyph.document:
        box(21, 17, 22, 30);
        for (final y in [25.0, 31.0, 37.0]) {
          line(26, y, 38, y);
        }
      case LauncherGlyph.profile:
        ring(32, 25, 7);
        canvas.drawArc(const Rect.fromLTWH(19, 34, 26, 20), 3.14, 3.14, false, ink);
      case LauncherGlyph.shield:
        shape(const [Offset(32, 17), Offset(45, 22), Offset(43, 36),
          Offset(32, 48), Offset(21, 36), Offset(19, 22)]);
        line(26, 32, 30, 36);
        line(30, 36, 38, 27);
      case LauncherGlyph.districts:
        for (final x in [19.0, 34.0]) {
          for (final y in [19.0, 34.0]) {
            box(x, y, 11, 11);
          }
        }
      case LauncherGlyph.info:
        ring(32, 32, 14);
        ring(32, 25, 1);
        line(32, 32, 32, 40);
      case LauncherGlyph.share:
        // Upload arrow inside a 9:16 frame.
        box(23, 16, 18, 32);
        line(32, 38, 32, 23);
        line(27, 28, 32, 23);
        line(37, 28, 32, 23);
        line(28, 43, 36, 43);
    }
    if (isNew) {
      const center = Offset(53, 11);
      canvas.drawCircle(center, 9, Paint()..shader = RadialGradient(
        colors: [accent, accent.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: 9)));
      canvas.drawCircle(center, 3, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || accent != oldDelegate.accent || isNew != oldDelegate.isNew;
}
