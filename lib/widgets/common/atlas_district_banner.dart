import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../core/companion/companion_data.dart';
import 'atlas_artwork_view.dart';

/// Maps a district name such as `Port Gellhorn` to its artwork id
/// (`port_gellhorn`); umlauts are transliterated (`Südküste` → `suedkueste`).
String atlasDistrictArtworkId(String district) {
  final lower = district.trim().toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(switch (char) {
      'ä' => 'ae',
      'ö' => 'oe',
      'ü' => 'ue',
      'ß' => 'ss',
      _ => RegExp(r'[a-z0-9]').hasMatch(char) ? char : '_',
    });
  }
  return buffer
      .toString()
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
}

class AtlasDistrictBanner extends StatelessWidget {
  const AtlasDistrictBanner({
    super.key,
    required this.district,
    this.height = 84,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final String district;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final id = atlasDistrictArtworkId(district);
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
            final width = constraints.maxWidth.isFinite
                ? (constraints.maxWidth * ratio).round().clamp(64, 1600).toInt()
                : null;
            return AtlasArtworkView(
              assetPath: AppConfig.districtArtworkAsset(id),
              cacheWidth: width,
              borderRadius: borderRadius,
              fallbackBuilder: (context) => CustomPaint(
                painter: AtlasDistrictHorizonPainter(districtId: id),
                child: const SizedBox.expand(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DistrictPalette {
  const _DistrictPalette(this.sky, this.glow, this.water, this.accent);

  final Color sky;
  final Color glow;
  final Color water;
  final Color accent;
}

const _districtPalettes = <String, _DistrictPalette>{
  'vice_city': _DistrictPalette(
    Color(0xFF0B1A33),
    Color(0xFF2BB3C0),
    Color(0xFF06263D),
    Color(0xFF7FE7F2),
  ),
  'ambrosia': _DistrictPalette(
    Color(0xFF1C1030),
    Color(0xFFFF9E5E),
    Color(0xFF102A44),
    Color(0xFFFFC38A),
  ),
  'leonida_keys': _DistrictPalette(
    Color(0xFF062A33),
    Color(0xFF1DE9B6),
    Color(0xFF07434A),
    Color(0xFFFF7F6E),
  ),
  'port_gellhorn': _DistrictPalette(
    Color(0xFF12161F),
    Color(0xFFFFB300),
    Color(0xFF141E2A),
    Color(0xFFFFD54F),
  ),
  'grassrivers': _DistrictPalette(
    Color(0xFF0A2340),
    Color(0xFF64FFDA),
    Color(0xFF0B3B5A),
    Color(0xFFB2FFF2),
  ),
  'mount_kalaga': _DistrictPalette(
    Color(0xFF0D131A),
    Color(0xFF40C4FF),
    Color(0xFF101F2A),
    Color(0xFF90CAF9),
  ),
};

/// Procedural coastal gradient with a vector horizon, seeded per district.
class AtlasDistrictHorizonPainter extends CustomPainter {
  AtlasDistrictHorizonPainter({required this.districtId})
      : _seed = fnv1a32('atlas030::district::$districtId');

  final String districtId;
  final int _seed;

  _DistrictPalette get _palette =>
      _districtPalettes[districtId] ??
      _districtPalettes.values.elementAt(_seed % _districtPalettes.length);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final palette = _palette;
    final horizon = size.height * .6;
    final sky = Rect.fromLTWH(0, 0, size.width, horizon);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.sky, palette.glow.withValues(alpha: .78)],
        ).createShader(sky),
    );

    final sunCenter = Offset(
      size.width * (.62 + (_seed % 23) / 100),
      horizon - size.height * .08,
    );
    final sunRadius = size.height * .2;
    final sunRect = Rect.fromCircle(center: sunCenter, radius: sunRadius * 1.8);
    canvas.drawCircle(
      sunCenter,
      sunRadius * 1.8,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.accent.withValues(alpha: .42),
            palette.accent.withValues(alpha: 0),
          ],
        ).createShader(sunRect),
    );
    canvas.drawCircle(
      sunCenter,
      sunRadius * .55,
      Paint()..color = palette.accent.withValues(alpha: .9),
    );

    final ridge = Path()..moveTo(0, horizon);
    for (var index = 0; index <= 6; index++) {
      final x = size.width * index / 6;
      final lift = ((_seed >> (index * 3)) & 7) / 7;
      ridge.lineTo(x, horizon - size.height * (.05 + lift * .12));
    }
    ridge
      ..lineTo(size.width, horizon)
      ..close();
    canvas.drawPath(ridge, Paint()..color = palette.sky.withValues(alpha: .82));

    final skyline = Paint()..color = const Color(0xFF070D18);
    final windows = Paint()..color = palette.accent.withValues(alpha: .55);
    for (var index = 0; index < 14; index++) {
      final bits = (_seed >> (index % 24)) & 15;
      final width = size.width * (.035 + (bits % 3) * .01);
      final height = size.height * (.06 + bits / 15 * .16);
      final left = size.width * (.04 + index * .066);
      canvas.drawRect(Rect.fromLTWH(left, horizon - height, width, height), skyline);
      if (bits.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(left + width * .3, horizon - height * .7, 1.6, 2.2),
          windows,
        );
      }
    }

    final water = Rect.fromLTWH(0, horizon, size.width, size.height - horizon);
    canvas.drawRect(
      water,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.water, const Color(0xFF050912)],
        ).createShader(water),
    );
    canvas.drawLine(
      Offset(0, horizon),
      Offset(size.width, horizon),
      Paint()
        ..color = palette.accent.withValues(alpha: .6)
        ..strokeWidth = 1,
    );
    final shimmer = Paint()
      ..color = palette.glow.withValues(alpha: .3)
      ..strokeWidth = 1;
    for (var index = 0; index < 5; index++) {
      final y = horizon + (size.height - horizon) * (index + 1) / 6;
      final x = size.width * ((index * 37 + _seed) % 70) / 100;
      canvas.drawLine(Offset(x, y), Offset(x + size.width * .16, y), shimmer);
    }
  }

  @override
  bool shouldRepaint(covariant AtlasDistrictHorizonPainter oldDelegate) =>
      districtId != oldDelegate.districtId;
}
