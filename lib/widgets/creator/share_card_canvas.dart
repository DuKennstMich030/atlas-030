import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/companion/sharing/share_card_models.dart';
import '../../config/app_config.dart';
import '../../theme/atlas_theme.dart';
import '../common/atlas_artwork_view.dart';

/// Geometry of the 360 × 640 dp card, exported at 3× as 1080 × 1920 px.
///
/// The top and bottom bands stay free of text and logos so the platform UI,
/// captions and audio tickers of vertical video apps never cover content.
abstract final class ShareCardLayout {
  static const canvasSize = Size(360, 640);
  static const exportPixelRatio = 3.0;
  static const topSafeZone = Rect.fromLTRB(0, 0, 360, 74);
  static const header = Rect.fromLTRB(24, 78, 336, 112);
  static const hero = Rect.fromLTRB(24, 120, 336, 330);
  static const kpiGrid = Rect.fromLTRB(24, 344, 336, 486);
  static const footer = Rect.fromLTRB(24, 494, 336, 516);
  static const bottomSafeZone = Rect.fromLTRB(0, 520, 360, 640);

  /// The only band that may carry text, logos or stats.
  static const contentBand = Rect.fromLTRB(0, 78, 360, 516);
}

const _ink = AtlasColors.text;
const _muted = AtlasColors.muted;
const _night = AtlasColors.background;
const _violet = AtlasColors.surfaceRaised;
const _amber = AtlasColors.accent;

/// The exported 9:16 card. Always lays out at [ShareCardLayout.canvasSize];
/// previews scale it with a `FittedBox`.
class ShareCardCanvas extends StatelessWidget {
  const ShareCardCanvas({super.key, required this.data});

  static const headerZoneKey = ValueKey('share-card-header');
  static const heroZoneKey = ValueKey('share-card-hero');
  static const kpiZoneKey = ValueKey('share-card-kpis');
  static const footerZoneKey = ValueKey('share-card-footer');
  static const playerBadgeKey = ValueKey('share-card-player');
  static const ringKey = ValueKey('share-card-ring');
  static const spotCardKey = ValueKey('share-card-spot');
  static const backdropKey = ValueKey('share-card-backdrop');

  /// Decode width of the 2027 backdrop: the 1080 px export width.
  static const backdropCacheWidth = 1080;

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context) ?? const MediaQueryData();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        // The export must look identical regardless of system font scaling.
        data: media.copyWith(textScaler: TextScaler.noScaling),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Roboto',
            color: _ink,
            fontSize: 12,
            height: 1.1,
            decoration: TextDecoration.none,
          ),
          child: SizedBox.fromSize(
            size: ShareCardLayout.canvasSize,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: ShareCardBackdropPainter(
                      accent: data.themeAccentColor,
                    ),
                  ),
                ),
                // 2027 key art over the vector night sea; the painter stays
                // visible whenever the asset is missing or still decoding.
                const Positioned.fill(
                  child: AtlasArtworkView(
                    key: backdropKey,
                    assetPath: AppConfig.heroArtwork2027,
                    cacheWidth: backdropCacheWidth,
                    fallbackBuilder: atlasNoArtwork,
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, .45, 1],
                        colors: [
                          Color(0xD9070709),
                          Color(0x99070709),
                          Color(0xF2070709),
                        ],
                      ),
                    ),
                  ),
                ),
                _zone(
                  ShareCardLayout.header,
                  headerZoneKey,
                  _ShareCardHeader(data: data),
                ),
                _zone(
                  ShareCardLayout.hero,
                  heroZoneKey,
                  data.showsSpot
                      ? _SpotHero(data: data)
                      : _ProgressHero(data: data),
                ),
                _zone(
                  ShareCardLayout.kpiGrid,
                  kpiZoneKey,
                  _KpiGrid(data: data),
                ),
                _zone(
                  ShareCardLayout.footer,
                  footerZoneKey,
                  _Footer(accent: data.themeAccentColor, masked: data.masked),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _zone(Rect rect, Key key, Widget child) => Positioned.fromRect(
        rect: rect,
        child: SizedBox(
          key: key,
          width: rect.width,
          height: rect.height,
          child: child,
        ),
      );
}

/// Preview-only marker for the platform safe zones; never exported.
class ShareCardSafeZoneOverlay extends StatelessWidget {
  const ShareCardSafeZoneOverlay({super.key});

  static const topLabelDe = 'SAFE-ZONE · PLATTFORM-UI';
  static const bottomLabelDe = 'SAFE-ZONE · UNTERTITEL & AUDIO';

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox.fromSize(
            size: ShareCardLayout.canvasSize,
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: ShareCardLayout.topSafeZone,
                  child: const _SafeZoneBand(label: topLabelDe),
                ),
                Positioned.fromRect(
                  rect: ShareCardLayout.bottomSafeZone,
                  child: const _SafeZoneBand(label: bottomLabelDe),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SafeZoneBand extends StatelessWidget {
  const _SafeZoneBand({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Color(0x47FF5252),
          border: Border.symmetric(
            horizontal: BorderSide(color: Color(0xCCFF5252)),
          ),
        ),
        child: _FitText(
          label,
          alignment: Alignment.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            decoration: TextDecoration.none,
          ),
        ),
      );
}

class _ShareCardHeader extends StatelessWidget {
  const _ShareCardHeader({required this.data});

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final accent = data.themeAccentColor;
    return Row(
      children: [
        SizedBox.square(
          dimension: 34,
          child: CustomPaint(painter: AtlasEmblemPainter(accent: accent)),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FitText(
                'ATLAS 030',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.4,
                ),
              ),
              const SizedBox(height: 3),
              _FitText(
                'INTERAKTIVER BEGLEITER',
                style: TextStyle(
                  color: accent,
                  fontSize: 7.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 128),
          child: Container(
            key: ShareCardCanvas.playerBadgeKey,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _night.withValues(alpha: .72),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: accent.withValues(alpha: .55)),
            ),
            child: _FitText(
              data.displayPlayerName,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProgressHero extends StatelessWidget {
  const _ProgressHero({required this.data});

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final accent = data.themeAccentColor;
    return Column(
      children: [
        SizedBox.square(
          key: ShareCardCanvas.ringKey,
          dimension: 170,
          child: CustomPaint(
            painter: ShareProgressRingPainter(
              fraction: data.completionFraction,
              accent: accent,
            ),
            child: Center(
              child: SizedBox(
                width: 112,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FitText(
                      data.completionLabelDe,
                      alignment: Alignment.center,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _FitText(
                      data.isComplete ? 'KOMPLETT' : 'ENTDECKT',
                      alignment: Alignment.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _RankPill(data: data),
      ],
    );
  }
}

class _SpotHero extends StatelessWidget {
  const _SpotHero({required this.data});

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final accent = data.themeAccentColor;
    return Container(
      key: ShareCardCanvas.spotCardKey,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: .65), width: 1.4),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF00D1829), Color(0xF0050912)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  child: _SpotBadge(
                    label: (data.spotCategoryDe ?? 'Fundort').toUpperCase(),
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                data.isVaultSpot ? 'TRESOR-CODE' : 'FUNDORT',
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data.spotTitle ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              height: 1.08,
              letterSpacing: -.3,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.place_rounded, size: 14, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  data.spotDistrictDe ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .38),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: .5)),
            ),
            child: Row(
              children: [
                Icon(
                  data.isVaultSpot
                      ? Icons.lock_open_rounded
                      : Icons.my_location_rounded,
                  size: 15,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FitText(
                    data.spotReadoutDe ?? 'KOORD. –',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _RankPill(data: data, compact: true),
        ],
      ),
    );
  }
}

class _SpotBadge extends StatelessWidget {
  const _SpotBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: .7)),
        ),
        child: _FitText(
          label,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
          ),
        ),
      );
}

class _RankPill extends StatelessWidget {
  const _RankPill({required this.data, this.compact = false});

  final ShareCardData data;
  final bool compact;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 4 : 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _amber.withValues(alpha: .8)),
            gradient: LinearGradient(
              colors: [
                _amber.withValues(alpha: .22),
                data.themeAccentColor.withValues(alpha: .12),
              ],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.military_tech_rounded,
                size: compact ? 12 : 14,
                color: _amber,
              ),
              const SizedBox(width: 6),
              Text(
                data.rankPillDe,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: compact ? 9 : 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
      );
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.data});

  static const _icons = [
    Icons.track_changes_rounded,
    Icons.military_tech_rounded,
    Icons.location_city_rounded,
    Icons.local_fire_department_rounded,
  ];

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final kpis = data.kpis;
    Widget row(int start) => Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = start; index < start + 2; index++) ...[
                if (index > start) const SizedBox(width: 8),
                Expanded(
                  child: _KpiTile(
                    kpi: kpis[index],
                    icon: _icons[index],
                    accent: data.themeAccentColor,
                    streakDays: index == 3 ? data.huntStreakDays : null,
                  ),
                ),
              ],
            ],
          ),
        );
    return Column(
      children: [row(0), const SizedBox(height: 8), row(2)],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.kpi,
    required this.icon,
    required this.accent,
    this.streakDays,
  });

  final ShareCardKpi kpi;
  final IconData icon;
  final Color accent;

  /// Renders a seven-day streak meter when the KPI has no second line.
  final int? streakDays;

  @override
  Widget build(BuildContext context) {
    final secondary = kpi.secondaryDe;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: .3)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xE6101B2E), Color(0xE6070C18)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 11, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: _FitText(
                  kpi.labelDe,
                  style: TextStyle(
                    color: accent,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
          ),
          _FitText(
            kpi.primaryDe,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          if (secondary != null)
            _FitText(
              secondary,
              style: const TextStyle(
                color: _muted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            _StreakMeter(days: streakDays ?? 0, accent: accent),
        ],
      ),
    );
  }
}

class _StreakMeter extends StatelessWidget {
  const _StreakMeter({required this.days, required this.accent});

  static const _segments = 7;

  final int days;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final lit = days.clamp(0, _segments).toInt();
    return SizedBox(
      height: 8,
      child: Row(
        children: [
          for (var index = 0; index < _segments; index++) ...[
            if (index > 0) const SizedBox(width: 3),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: index < lit
                      ? (index == lit - 1 ? _amber : accent)
                      : Colors.white.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.accent, required this.masked});

  final bool masked;
  final Color accent;

  @override
  Widget build(BuildContext context) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: _night.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white.withValues(alpha: .16)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  masked ? AppConfig.appName : AppConfig.creator,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .72),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Single-line text that scales down instead of overflowing.
class _FitText extends StatelessWidget {
  const _FitText(
    this.text, {
    required this.style,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle style;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );
}

/// Night-sea backdrop with accent bloom, tactical grid and coast contours.
/// Glows are radial gradients; nothing here uses a blur.
class ShareCardBackdropPainter extends CustomPainter {
  const ShareCardBackdropPainter({required this.accent});

  static const _gridStep = 24.0;

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF040812), Color(0xFF0A1322), Color(0xFF03060D)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.3),
          radius: .9,
          colors: [
            accent.withValues(alpha: .26),
            accent.withValues(alpha: .07),
            accent.withValues(alpha: 0),
          ],
          stops: const [0, .42, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.95, .7),
          radius: .85,
          colors: [
            _violet.withValues(alpha: .16),
            _violet.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .035)
      ..strokeWidth = .6;
    for (var index = 1; index * _gridStep < size.width; index++) {
      final x = index * _gridStep;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var index = 1; index * _gridStep < size.height; index++) {
      final y = index * _gridStep;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = accent.withValues(alpha: .1);
    for (var index = 0; index < 4; index++) {
      final y = size.height * (.62 + index * .05);
      canvas.drawPath(
        Path()
          ..moveTo(-10, y)
          ..cubicTo(
            size.width * .25,
            y - 26 + index * 4,
            size.width * .55,
            y + 30 - index * 3,
            size.width + 10,
            y - 8,
          ),
        contour,
      );
    }

    // Corner brackets frame the content band, never the safe zones.
    final frame = Rect.fromLTRB(
      12,
      ShareCardLayout.contentBand.top - 2,
      size.width - 12,
      ShareCardLayout.contentBand.bottom + 2,
    );
    const arm = 18.0;
    final brackets = Path()
      ..moveTo(frame.left, frame.top + arm)
      ..lineTo(frame.left, frame.top)
      ..lineTo(frame.left + arm, frame.top)
      ..moveTo(frame.right - arm, frame.top)
      ..lineTo(frame.right, frame.top)
      ..lineTo(frame.right, frame.top + arm)
      ..moveTo(frame.right, frame.bottom - arm)
      ..lineTo(frame.right, frame.bottom)
      ..lineTo(frame.right - arm, frame.bottom)
      ..moveTo(frame.left + arm, frame.bottom)
      ..lineTo(frame.left, frame.bottom)
      ..lineTo(frame.left, frame.bottom - arm);
    canvas.drawPath(
      brackets,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: .45),
    );
  }

  @override
  bool shouldRepaint(covariant ShareCardBackdropPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

/// Hexagonal ATLAS 030 emblem with a peak chevron.
class AtlasEmblemPainter extends CustomPainter {
  const AtlasEmblemPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1.5;
    Path hexagon(double r) {
      final path = Path();
      for (var index = 0; index < 6; index++) {
        final angle = -math.pi / 2 + index * math.pi / 3;
        final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
        if (index == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      return path..close();
    }

    canvas.drawPath(
      hexagon(radius),
      Paint()..color = accent.withValues(alpha: .16),
    );
    canvas.drawPath(
      hexagon(radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..color = accent,
    );
    canvas.drawPath(
      hexagon(radius * .62),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = accent.withValues(alpha: .45),
    );
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _ink;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - radius * .42, center.dy + radius * .34)
        ..lineTo(center.dx, center.dy - radius * .46)
        ..lineTo(center.dx + radius * .42, center.dy + radius * .34),
      ink,
    );
    canvas.drawLine(
      Offset(center.dx - radius * .2, center.dy + radius * .06),
      Offset(center.dx + radius * .2, center.dy + radius * .06),
      ink..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      center + Offset(0, radius * .64),
      1.8,
      Paint()..color = _amber,
    );
  }

  @override
  bool shouldRepaint(covariant AtlasEmblemPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

/// Completion ring with a layered stroke glow (no blur filters).
class ShareProgressRingPainter extends CustomPainter {
  const ShareProgressRingPainter({
    required this.fraction,
    required this.accent,
  });

  static const strokeWidth = 12.0;
  static const _glowLayers = [(30.0, .06), (22.0, .1), (16.0, .18)];

  final double fraction;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 18;
    if (radius <= 0) return;
    final tick = Paint()
      ..color = Colors.white.withValues(alpha: .14)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < 60; index++) {
      final angle = -math.pi / 2 + index * math.pi / 30;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (radius + 11),
        center + direction * (radius + (index % 5 == 0 ? 17 : 14)),
        tick,
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = Colors.white.withValues(alpha: .08),
    );
    final value = fraction.isFinite ? fraction.clamp(0.0, 1.0).toDouble() : 0.0;
    if (value <= 0) return;
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    const start = -math.pi / 2;
    final sweep = math.pi * 2 * value;
    Paint arc(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    for (final (width, alpha) in _glowLayers) {
      canvas.drawArc(
        arcRect,
        start,
        sweep,
        false,
        arc(width, accent.withValues(alpha: alpha)),
      );
    }
    canvas.drawArc(arcRect, start, sweep, false, arc(strokeWidth, accent));
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      arc(3, Colors.white.withValues(alpha: .55)),
    );
    final tip = center +
        Offset(math.cos(start + sweep), math.sin(start + sweep)) * radius;
    canvas.drawCircle(tip, 4.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant ShareProgressRingPainter oldDelegate) =>
      fraction != oldDelegate.fraction || accent != oldDelegate.accent;
}
