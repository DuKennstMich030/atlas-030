import 'dart:math' as math;
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import 'common/atlas_artwork_view.dart';

class WorldSceneBackdrop extends StatefulWidget {
  const WorldSceneBackdrop({
    super.key,
    required this.theme,
    required this.weather,
    required this.isVisible,
    this.movingScenes = true,
    this.pages,
    this.tilt,
  });

  final String theme;
  final String weather;
  final bool isVisible;
  final bool movingScenes;
  final PageController? pages;
  final ValueListenable<Offset>? tilt;

  @override
  State<WorldSceneBackdrop> createState() => _WorldSceneBackdropState();
}

class _WorldSceneBackdropState extends State<WorldSceneBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scene;
  final _layers = _SceneLayers();

  bool get _animate => widget.isVisible && widget.movingScenes;

  @override
  void initState() {
    super.initState();
    _scene = AnimationController(vsync: this, duration: const Duration(seconds: 24));
    if (_animate) _scene.repeat();
  }

  @override
  void didUpdateWidget(covariant WorldSceneBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_animate == (oldWidget.isVisible && oldWidget.movingScenes)) return;
    if (_animate) {
      _scene.repeat();
    } else {
      _scene.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _scene.dispose();
    _layers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TickerMode(
        enabled: widget.isVisible,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
                final cacheWidth = constraints.maxWidth.isFinite
                    ? (constraints.maxWidth * ratio).round().clamp(64, 2048).toInt()
                    : null;
                return AtlasArtworkView(
                  assetPath: AppConfig.launcherHeroArtworkAsset(widget.theme),
                  cacheWidth: cacheWidth,
                  fallbackBuilder: (context) => RepaintBoundary(
                    child: CustomPaint(
                      painter: _WorldScenePainter(
                        theme: widget.theme,
                        animation: _scene,
                        movingScenes: widget.movingScenes,
                        pages: widget.pages,
                        tilt: widget.tilt,
                        layers: _layers,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                );
              },
            ),
            if (widget.weather != 'Keine')
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _WeatherPainter(
                      theme: widget.theme,
                      weather: widget.weather,
                      animation: _scene,
                      movingScenes: widget.movingScenes,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _SceneLayers {
  (Size, String)? _key;
  final _pictures = <Picture>[];

  List<Picture> resolve(
    Size size,
    String theme,
    List<void Function(Canvas)> layers,
  ) {
    final key = (size, theme);
    if (_key != key) {
      dispose();
      _key = key;
      for (final layer in layers) {
        final recorder = PictureRecorder();
        layer(Canvas(recorder));
        _pictures.add(recorder.endRecording());
      }
    }
    return _pictures;
  }

  void dispose() {
    for (final picture in _pictures) {
      picture.dispose();
    }
    _pictures.clear();
  }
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
    required this.animation,
    required this.movingScenes,
    required this.pages,
    required this.tilt,
    required this.layers,
  }) : super(repaint: movingScenes ? Listenable.merge([animation, pages, tilt]) : null);

  final String theme;
  final Animation<double> animation;
  final bool movingScenes;
  final PageController? pages;
  final ValueListenable<Offset>? tilt;
  final _SceneLayers layers;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final palette = _palettes[theme] ?? _palettes.values.first;
    final phase = movingScenes ? animation.value : 0.0;
    final controller = pages;
    final page = movingScenes && controller != null &&
            controller.positions.length == 1 && controller.position.hasContentDimensions
        ? controller.page ?? 0.0
        : 0.0;
    final drag = movingScenes ? tilt?.value ?? Offset.zero : Offset.zero;
    final parallax = drag + Offset(-page * 13 + math.sin(phase * math.pi * 2) * 2, 0);
    final pictures = layers.resolve(size, theme, [
      (canvas) => _paintSky(canvas, size, palette),
      (canvas) {
        _paintIsland(canvas, size, palette, .47, .08, .68, -.12);
        _paintIsland(canvas, size, palette, .53, .13, .78, .36);
        _paintSkyline(canvas, size, palette, .55, distant: true);
      },
      (canvas) {
        _paintSkyline(canvas, size, palette, .61);
        _paintPalms(canvas, size);
      },
    ]);
    canvas.drawPicture(pictures[0]);
    for (var index = 1; index < pictures.length; index++) {
      canvas.save();
      canvas.translate(parallax.dx * index * .5, parallax.dy * index * .35);
      canvas.drawPicture(pictures[index]);
      canvas.restore();
    }
    _paintWater(canvas, size, palette, phase);
  }

  void _paintSky(Canvas canvas, Size size, _ScenePalette palette) {
    final sky = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.sky, palette.horizon.withValues(alpha: .64), palette.water],
          stops: const [0, .51, .84],
        ).createShader(sky),
    );

    final sunCenter = Offset(size.width * .74, size.height * .36);
    final sunRadius = size.shortestSide * .155;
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
      ..lineTo(size.width * (left + width), size.height * (y + .045))
      ..lineTo(size.width * left, size.height * (y + .045))
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF0A1420));
    final ridge = Paint()
      ..color = palette.accent.withValues(alpha: .17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, ridge);
  }

  void _paintSkyline(Canvas canvas, Size size, _ScenePalette palette, double horizon,
      {bool distant = false}) {
    final baseY = size.height * horizon;
    final buildingPaint = Paint()
      ..color = distant ? const Color(0xFF211736) : const Color(0xFF08111D);
    final windowPaint = Paint()..color = palette.sun.withValues(alpha: distant ? .26 : .66);
    for (var index = 0; index < 20; index++) {
      final x = size.width * (index * .061 - (distant ? .071 : .095));
      final width = size.width * (.035 + (index % 3) * .009);
      final height = size.height * (.023 + ((index * 7) % 9) * .009);
      final building = Rect.fromLTWH(x, baseY - height, width, height);
      canvas.drawRect(building, buildingPaint);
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

    canvas.drawRect(Rect.fromLTWH(-30, baseY - 2, size.width + 60, distant ? 5 : 9), buildingPaint);
    if (distant) return;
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

  void _paintPalms(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF070F1A);
    for (final anchor in const [Offset(.09, .64), Offset(.18, .62), Offset(.94, .64)]) {
      final base = Offset(anchor.dx * size.width, anchor.dy * size.height);
      final height = size.shortestSide * (anchor.dx < .15 ? .17 : .11);
      final crown = base - Offset(height * .24, height);
      final trunk = Path()
        ..moveTo(base.dx - 3, base.dy)
        ..quadraticBezierTo(base.dx + 2, crown.dy + height * .38, crown.dx, crown.dy)
        ..lineTo(crown.dx + 3, crown.dy)
        ..quadraticBezierTo(base.dx + 6, crown.dy + height * .38, base.dx + 3, base.dy)
        ..close();
      canvas.drawPath(trunk, paint);
      for (var leaf = -2; leaf <= 2; leaf++) {
        final tip = crown + Offset(leaf * height * .24, (leaf.abs() - 1) * height * .18);
        final frond = Path()
          ..moveTo(crown.dx, crown.dy + 3)
          ..quadraticBezierTo(tip.dx, crown.dy - height * .34, tip.dx, tip.dy)
          ..quadraticBezierTo(tip.dx * .55 + crown.dx * .45, crown.dy - 6, crown.dx, crown.dy + 3);
        canvas.drawPath(frond, paint);
      }
    }
  }

  void _paintWater(
    Canvas canvas,
    Size size,
    _ScenePalette palette,
    double phase,
  ) {
    final waterTop = size.height * .625;
    final shimmerPaint = Paint()
      ..color = palette.accent.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (var index = 0; index < 22; index++) {
      final y = waterTop + size.height * index * .016;
      final drift = ((phase + index * .13) % 1) * size.width * .08;
      final x = (index.isEven ? .08 : .53) * size.width + drift;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + size.width * (.12 + (index % 3) * .03), y),
        shimmerPaint,
      );
      final glint = size.width * (.025 + index * .004) *
          (.62 + .38 * math.sin(index + phase * math.pi * 2));
      final reflection = size.width * .74 + math.sin(index * 2.4) * glint / 2;
      canvas.drawLine(Offset(reflection - glint, y), Offset(reflection + glint, y),
        shimmerPaint..color = palette.sun.withValues(alpha: .30 - index * .01));
      shimmerPaint.color = palette.accent.withValues(alpha: .14);
    }
  }

  @override
  bool shouldRepaint(covariant _WorldScenePainter oldDelegate) =>
      theme != oldDelegate.theme ||
      movingScenes != oldDelegate.movingScenes ||
      pages != oldDelegate.pages || tilt != oldDelegate.tilt;
}

/// Weather particles stay above both the HD hero artwork and its fallback.
class _WeatherPainter extends CustomPainter {
  _WeatherPainter({
    required this.theme,
    required this.weather,
    required this.animation,
    required this.movingScenes,
  }) : super(repaint: movingScenes ? animation : null);

  final String theme;
  final String weather;
  final Animation<double> animation;
  final bool movingScenes;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final palette = _palettes[theme] ?? _palettes.values.first;
    _paintWeather(canvas, size, palette, movingScenes ? animation.value : 0.0);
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
  bool shouldRepaint(covariant _WeatherPainter oldDelegate) =>
      theme != oldDelegate.theme ||
      weather != oldDelegate.weather ||
      movingScenes != oldDelegate.movingScenes ||
      animation != oldDelegate.animation;
}
