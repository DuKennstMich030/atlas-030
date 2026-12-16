import 'package:flutter/material.dart';

class CharacterPortraitPainter extends CustomPainter {
  const CharacterPortraitPainter({
    required this.paletteIndex,
    required this.accentHex,
  });

  final int paletteIndex;
  final String accentHex;

  @override
  void paint(Canvas canvas, Size size) {
    final accent = Color(
      int.parse(accentHex.replaceFirst('#', ''), radix: 16) | 0xFF000000,
    );
    final center = Offset(size.width / 2, size.height * .43);
    final radius = size.width * .23;
    final index = paletteIndex % 6;
    final dark = Paint()..color = const Color(0xFF122235);
    final jacket = Paint()..color = Color.lerp(accent, const Color(0xFF122235), .46)!;
    final skin = Paint()..color = const Color(0xFFE2B99C);
    final hair = Paint()..color = const Color(0xFF253042);
    final rim = Paint()
      ..color = accent.withValues(alpha: .82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, radius + 3, rim);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, size.height * .91),
        width: size.width * .84,
        height: size.height * .53,
      ),
      jacket,
    );
    final collar = Path()
      ..moveTo(size.width * .29, size.height * .68)
      ..lineTo(center.dx, size.height * (.76 + index * .008))
      ..lineTo(size.width * .71, size.height * .68)
      ..lineTo(size.width * .63, size.height * .87)
      ..lineTo(size.width * .36, size.height * .87)
      ..close();
    canvas.drawPath(collar, dark);
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: radius * 2,
        height: radius * 2.45,
      ),
      skin,
    );

    final hairPath = Path()
      ..moveTo(center.dx - radius, center.dy - radius * .12)
      ..quadraticBezierTo(
        center.dx - radius * (1.12 + index * .04),
        center.dy - radius * 1.55,
        center.dx + radius * .12,
        center.dy - radius * 1.18,
      )
      ..quadraticBezierTo(
        center.dx + radius * 1.25,
        center.dy - radius * 1.35,
        center.dx + radius,
        center.dy + radius * .32,
      )
      ..lineTo(center.dx + radius * .56, center.dy + radius * .2)
      ..lineTo(center.dx + radius * .42, center.dy - radius * .45)
      ..lineTo(center.dx - radius * .18, center.dy - radius * .38)
      ..lineTo(center.dx - radius * .62, center.dy + radius * .22)
      ..close();
    canvas.drawPath(hairPath, hair);

    if (index == 1 || index == 4) {
      final visor = Paint()..color = accent;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            center.dx - radius * .86,
            center.dy - radius * .5,
            radius * 1.72,
            radius * .38,
          ),
          const Radius.circular(4),
        ),
        visor,
      );
    } else if (index == 2 || index == 5) {
      final band = Paint()
        ..color = accent
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(center.dx - radius * .83, center.dy - radius * .37),
        Offset(center.dx + radius * .83, center.dy - radius * .37),
        band,
      );
    } else {
      canvas.drawCircle(
        Offset(center.dx - radius * .38, center.dy + radius * .2),
        radius * .055,
        dark,
      );
      canvas.drawCircle(
        Offset(center.dx + radius * .38, center.dy + radius * .2),
        radius * .055,
        dark,
      );
    }

    final badgeCenter = Offset(size.width * .74, size.height * .74);
    canvas.drawCircle(badgeCenter, size.width * .105, dark);
    canvas.drawCircle(badgeCenter, size.width * .105, rim..strokeWidth = 1.5);
    final emblem = Paint()
      ..color = accent
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      badgeCenter + Offset(-size.width * .045, 0),
      badgeCenter + Offset(size.width * .045, 0),
      emblem,
    );
    canvas.drawLine(
      badgeCenter + Offset(0, -size.width * .045),
      badgeCenter + Offset(0, size.width * .045),
      emblem,
    );
  }

  @override
  bool shouldRepaint(CharacterPortraitPainter oldDelegate) =>
      oldDelegate.paletteIndex != paletteIndex ||
      oldDelegate.accentHex != accentHex;
}
