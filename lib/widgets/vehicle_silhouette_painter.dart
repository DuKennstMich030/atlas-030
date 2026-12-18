import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class VehicleSilhouettePainter extends CustomPainter {
  const VehicleSilhouettePainter({required this.kind, required this.color});

  final String kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (kind) {
      case 'motorcycle':
        _wheel(canvas, const Offset(12, 31), stroke);
        _wheel(canvas, const Offset(40, 31), stroke);
        final frame = Path()
          ..moveTo(12, 31)
          ..lineTo(21, 21)
          ..lineTo(31, 31)
          ..lineTo(24, 31)
          ..lineTo(21, 21)
          ..lineTo(30, 20)
          ..lineTo(40, 31);
        canvas.drawPath(frame, stroke);
        canvas.drawLine(const Offset(28, 19), const Offset(33, 16), stroke);
        canvas.drawLine(const Offset(22, 20), const Offset(18, 18), stroke);
        break;
      case 'boat':
        final hull = Path()
          ..moveTo(5, 27)
          ..lineTo(47, 27)
          ..lineTo(39, 36)
          ..lineTo(15, 36)
          ..close();
        canvas.drawPath(hull, fill);
        canvas.drawRect(const Rect.fromLTWH(19, 17, 15, 10), stroke);
        canvas.drawLine(const Offset(26, 7), const Offset(26, 16), stroke);
        canvas.drawLine(const Offset(26, 9), const Offset(36, 15), stroke);
        canvas.drawLine(const Offset(7, 40), const Offset(44, 40), stroke);
        break;
      case 'helicopter':
        canvas.drawOval(const Rect.fromLTWH(14, 17, 25, 14), fill);
        canvas.drawArc(
          const Rect.fromLTWH(18, 19, 12, 10),
          math.pi,
          math.pi,
          false,
          Paint()..color = const Color(0xFF102033),
        );
        canvas.drawLine(const Offset(38, 22), const Offset(47, 18), stroke);
        canvas.drawLine(const Offset(44, 18), const Offset(47, 25), stroke);
        canvas.drawLine(const Offset(27, 16), const Offset(27, 9), stroke);
        canvas.drawLine(const Offset(13, 9), const Offset(41, 9), stroke);
        canvas.drawLine(const Offset(20, 33), const Offset(36, 33), stroke);
        break;
      case 'offroader':
        _carBody(canvas, fill, roofHeight: 8, bodyTop: 16);
        _wheel(canvas, const Offset(14, 32), stroke, radius: 5);
        _wheel(canvas, const Offset(38, 32), stroke, radius: 5);
        canvas.drawLine(const Offset(8, 24), const Offset(5, 20), stroke);
        canvas.drawLine(const Offset(44, 24), const Offset(47, 20), stroke);
        break;
      case 'tactical_gear':
        final bag = RRect.fromRectAndRadius(
          const Rect.fromLTWH(10, 12, 32, 27),
          const Radius.circular(7),
        );
        canvas.drawRRect(bag, stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(18, 7, 16, 9),
            const Radius.circular(4),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(26, 17), const Offset(26, 35), stroke);
        canvas.drawLine(const Offset(15, 25), const Offset(37, 25), stroke);
        break;
      default:
        _carBody(canvas, fill, roofHeight: 10, bodyTop: 18);
        _wheel(canvas, const Offset(14, 32), stroke);
        _wheel(canvas, const Offset(38, 32), stroke);
        break;
    }
  }

  void _carBody(
    Canvas canvas,
    Paint fill, {
    required double roofHeight,
    required double bodyTop,
  }) {
    final body = Path()
      ..moveTo(5, 28)
      ..lineTo(9, bodyTop + 4)
      ..lineTo(17, bodyTop)
      ..lineTo(34, bodyTop)
      ..lineTo(42, bodyTop + 5)
      ..lineTo(47, 28)
      ..lineTo(46, 34)
      ..lineTo(6, 34)
      ..close();
    canvas.drawPath(body, fill);
    final roof = Path()
      ..moveTo(15, bodyTop + 2)
      ..lineTo(19, roofHeight)
      ..lineTo(32, roofHeight)
      ..lineTo(37, bodyTop + 3);
    canvas.drawPath(
      roof,
      Paint()
        ..color = const Color(0xFF102033)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _wheel(
    Canvas canvas,
    Offset center,
    Paint paint, {
    double radius = 4,
  }) {
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(
      center,
      1.2,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant VehicleSilhouettePainter oldDelegate) =>
      kind != oldDelegate.kind || color != oldDelegate.color;
}
