import 'package:flutter/material.dart';

class WorldSceneBackdrop extends StatefulWidget {
  const WorldSceneBackdrop({
    super.key,
    required this.theme,
    required this.weather,
    required this.isVisible,
  });

  final String theme;
  final String weather;
  final bool isVisible;

  @override
  State<WorldSceneBackdrop> createState() => _WorldSceneBackdropState();
}

class _WorldSceneBackdropState extends State<WorldSceneBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scene = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void didUpdateWidget(covariant WorldSceneBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible == oldWidget.isVisible) return;
    if (widget.isVisible) {
      _scene.repeat();
    } else {
      _scene.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TickerMode(
        enabled: widget.isVisible,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _WorldScenePainter(
              theme: widget.theme,
              weather: widget.weather,
              animation: _scene,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
}

class _ScenePalette {
  const _ScenePalette(this.sky, this.horizon, this.sun, this.accent, this.water);

  final Color sky;
  final Color horizon;
  final Color sun;
  final Color accent;
  final Color water;
}

const _palettes = <String, _ScenePalette>{
  'Küsten-Sonnenuntergang': _ScenePalette(
    Color(0xFF140B2E),
    Color(0xFFE93578),
    Color(0xFFFF9E2C),
    Color(0xFF00E5FF),
    Color(0xFF092C4A),
  ),
  'Neon-Hafen bei Nacht': _ScenePalette(
    Color(0xFF070D1F),
    Color(0xFF00F0FF),
    Color(0xFF9D4EDD),
    Color(0xFF00F0FF),
    Color(0xFF071A32),
  ),
  'Korallenbucht-Lagune': _ScenePalette(
    Color(0xFF061E26),
    Color(0xFF1DE9B6),
    Color(0xFFFF6E40),
    Color(0xFF1DE9B6),
    Color(0xFF082D38),
  ),
  'Südkap-Sturm': _ScenePalette(
    Color(0xFF0D131A),
    Color(0xFFFFC400),
    Color(0xFF40C4FF),
    Color(0xFF40C4FF),
    Color(0xFF101F2A),
  ),
};

class _WeatherParticle {
  const _WeatherParticle(this.x, this.y, this.speed, this.size, this.phase);

  final double x;
  final double y;
  final double speed;
  final double size;
  final double phase;
}

const _weatherParticles = <_WeatherParticle>[
  _WeatherParticle(.08, .18, .18, 1.5, .2),
  _WeatherParticle(.19, .37, .31, 1.2, .8),
  _WeatherParticle(.29, .12, .23, 1.8, .4),
  _WeatherParticle(.38, .56, .42, 1.1, .1),
  _WeatherParticle(.47, .24, .28, 1.6, .6),
  _WeatherParticle(.58, .43, .36, 1.2, .9),
  _WeatherParticle(.68, .16, .22, 1.4, .3),
  _WeatherParticle(.77, .35, .39, 1.7, .7),
  _WeatherParticle(.88, .21, .26, 1.3, .5),
  _WeatherParticle(.14, .66, .35, 1.1, .4),
  _WeatherParticle(.32, .78, .44, 1.5, .7),
  _WeatherParticle(.54, .69, .29, 1.2, .2),
  _WeatherParticle(.73, .81, .38, 1.6, .8),
  _WeatherParticle(.91, .63, .21, 1.3, .1),
  _WeatherParticle(.24, .91, .32, 1.4, .6),
  _WeatherParticle(.62, .94, .41, 1.1, .3),
];

class _WorldScenePainter extends CustomPainter {
  _WorldScenePainter({
    required this.theme,
    required this.weather,
    required this.animation,
  }) : super(repaint: animation);

  final String theme;
  final String weather;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final palette = _palettes[theme] ?? _palettes.values.first;
    final phase = animation.value;
    final sky = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.sky, palette.horizon.withValues(alpha: .64), palette.water],
          stops: const [0, .48, 1],
        ).createShader(sky),
    );

    final sunCenter = Offset(size.width * .76, size.height * .28);
    final sunRadius = size.shortestSide * .12;
    canvas.drawCircle(
      sunCenter,
      sunRadius * 2.15,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.sun.withValues(alpha: .35),
            palette.sun.withValues(alpha: .08),
            palette.sun.withValues(alpha: 0),
          ],
          stops: const [0, .42, 1],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius * 2.15)),
    );
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: .9), palette.sun, palette.horizon],
          stops: const [0, .34, 1],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius)),
    );

    _paintIsland(canvas, size, palette, .59, .08, .21, .16);
    _paintIsland(canvas, size, palette, .71, .04, .36, .22);
    _paintIsland(canvas, size, palette, .91, .12, .26, .13);
    _paintHarbor(canvas, size, palette);
    _paintWater(canvas, size, palette, phase);
    _paintWeather(canvas, size, palette, phase);
  }

  void _paintIsland(
    Canvas canvas,
    Size size,
    _ScenePalette palette,
    double y,
    double height,
    double width,
    double left,
  ) {
    final path = Path()
      ..moveTo(size.width * left, size.height * y)
      ..cubicTo(
        size.width * (left + width * .17),
        size.height * (y - height * .32),
        size.width * (left + width * .31),
        size.height * (y + height * .28),
        size.width * (left + width * .47),
        size.height * y,
      )
      ..cubicTo(
        size.width * (left + width * .68),
        size.height * (y - height * .15),
        size.width * (left + width * .83),
        size.height * (y + height * .22),
        size.width * (left + width),
        size.height * y,
      )
      ..lineTo(size.width * (left + width), size.height)
      ..lineTo(size.width * left, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF0A1420));
    final ridge = Paint()
      ..color = palette.accent.withValues(alpha: .17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, ridge);
  }

  void _paintHarbor(Canvas canvas, Size size, _ScenePalette palette) {
    final baseY = size.height * .69;
    final buildingPaint = Paint()..color = const Color(0xFF08111D);
    for (var index = 0; index < 17; index++) {
      final x = size.width * (index * .064 - .02);
      final width = size.width * (.035 + (index % 3) * .009);
      final height = size.height * (.07 + (index % 5) * .018);
      final building = Rect.fromLTWH(x, baseY - height, width, height);
      canvas.drawRect(building, buildingPaint);
      final windowPaint = Paint()..color = palette.sun.withValues(alpha: .42);
      for (var row = 0; row < 3; row++) {
        for (var column = 0; column < 2; column++) {
          if ((index + row + column) % 3 == 0) continue;
          canvas.drawRect(
            Rect.fromLTWH(
              x + 3 + column * 7,
              baseY - height + 5 + row * 8,
              2.3,
              3.2,
            ),
            windowPaint,
          );
        }
      }
    }

    final pierPaint = Paint()
      ..color = palette.accent.withValues(alpha: .42)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(size.width * .1, baseY + 8),
      Offset(size.width * .42, baseY + 8),
      pierPaint,
    );
    canvas.drawLine(
      Offset(size.width * .24, baseY + 8),
      Offset(size.width * .24, baseY + 32),
      pierPaint,
    );
    canvas.drawLine(
      Offset(size.width * .24, baseY + 32),
      Offset(size.width * .34, baseY + 32),
      pierPaint,
    );
  }

  void _paintWater(
    Canvas canvas,
    Size size,
    _ScenePalette palette,
    double phase,
  ) {
    final waterTop = size.height * .72;
    final shimmerPaint = Paint()
      ..color = palette.accent.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (var index = 0; index < 13; index++) {
      final y = waterTop + size.height * index * .022;
      final drift = ((phase + index * .13) % 1) * size.width * .08;
      final x = (index.isEven ? .08 : .53) * size.width + drift;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + size.width * (.12 + (index % 3) * .03), y),
        shimmerPaint,
      );
    }
  }

  void _paintWeather(
    Canvas canvas,
    Size size,
    _ScenePalette palette,
    double phase,
  ) {
    if (weather == 'Keine') return;
    final rain = weather == 'Regen';
    final color = weather == 'Glühwürmchen'
        ? const Color(0xFFFFE082)
        : palette.accent;
    final particlePaint = Paint()..color = color.withValues(alpha: .52);
    for (final particle in _weatherParticles) {
      final progress = (phase * particle.speed + particle.phase) % 1;
      final x = particle.x * size.width +
          (rain ? progress * 18 : (progress - .5) * 9);
      final y = ((particle.y + progress * (rain ? 1.3 : .28)) % 1) * size.height;
      if (rain) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x - 3, y + 9),
          particlePaint..strokeWidth = 1,
        );
      } else {
        canvas.drawCircle(
          Offset(x, y),
          particle.size,
          particlePaint..color = color.withValues(alpha: .25 + progress * .45),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WorldScenePainter oldDelegate) =>
      theme != oldDelegate.theme || weather != oldDelegate.weather;
}
