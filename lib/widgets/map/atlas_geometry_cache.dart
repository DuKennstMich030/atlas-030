import 'dart:math' as math;

import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/material.dart';

import 'atlas_map_palette.dart';
import 'map_geometry.dart';

class AtlasGeometryCache {
  List<AtlasPin>? _source;
  AtlasSafehouse? _safehouse;
  String? _selectedPinId;
  Set<String> _radarPinIds = const {};
  List<AtlasMapPoint> _points = const [];
  final Map<String, _CachedPinGeometry> _projectedPins = {};
  final Map<Size, List<Path>> _landmassesBySize = {};
  final Map<Size, List<Path>> _highwaysBySize = {};
  final Map<Size, List<Path>> _bathymetryBySize = {};
  final Map<Size, List<Path>> _bridgesBySize = {};
  final Map<Size, List<Path>> _portStructuresBySize = {};
  final Map<Size, List<Path>> _buildingsBySize = {};
  final Map<_TextLayoutKey, TextPainter> _textPainters = {};
  List<AtlasMapLabel> _labels = const [];
  List<AtlasMapPoint>? _labelSource;
  Size? _labelSize;
  double? _labelScale;
  List<AtlasMapCluster> _clusters = const [];
  List<AtlasMapPoint>? _clusterSource;
  int? _clusterBucket;
  List<AtlasMapGridLabel>? _gridLabels;

  List<AtlasMapPoint> resolvePoints({
    required List<AtlasPin> pins,
    required AtlasSafehouse? safehouse,
    required String? selectedPinId,
    required Set<String> radarPinIds,
  }) {
    final samePins = _source != null &&
        _source!.length == pins.length &&
        _hasSameOrderAndIdentity(_source!, pins);
    final sameRadar = _sameSet(_radarPinIds, radarPinIds);
    if (samePins &&
        identical(_safehouse, safehouse) &&
        _selectedPinId == selectedPinId &&
        sameRadar) {
      _source = pins;
      return _points;
    }

    _source = pins;
    _safehouse = safehouse;
    _selectedPinId = selectedPinId;
    _radarPinIds = Set<String>.unmodifiable(radarPinIds);
    final points = <AtlasMapPoint>[];
    for (final pin in pins) {
      final cached = _projectedPins[pin.id];
      final projected = cached != null && identical(cached.pin, pin)
          ? cached.point
          : projectAtlasPin(pin, isPrimary: false);
      _projectedPins[pin.id] = _CachedPinGeometry(pin, projected);
      points.add(
        AtlasMapPoint(
          id: projected.id,
          label: projected.label,
          category: projected.category,
          district: projected.district,
          x: projected.x,
          y: projected.y,
          kind: AtlasMapPointKind.pin,
          isPrimary: pin.id == selectedPinId || radarPinIds.contains(pin.id),
          isRadar: radarPinIds.contains(pin.id),
        ),
      );
    }
    if (safehouse != null) points.add(projectAtlasSafehouse(safehouse));
    _points = List<AtlasMapPoint>.unmodifiable(points);
    return _points;
  }

  bool _hasSameOrderAndIdentity(
    List<AtlasPin> previous,
    List<AtlasPin> current,
  ) {
    for (var index = 0; index < previous.length; index++) {
      if (!identical(previous[index], current[index])) return false;
    }
    return true;
  }

  bool _sameSet(Set<String> first, Set<String> second) {
    if (first.length != second.length) return false;
    return first.containsAll(second);
  }

  List<Path> resolveLandmasses(Size size) {
    final cached = _landmassesBySize[size];
    if (cached != null) return cached;

    final landmasses = List<Path>.unmodifiable(
      _islandCurves.map((curves) => _buildIsland(curves, size)),
    );
    if (_landmassesBySize.length >= 4) _landmassesBySize.clear();
    _landmassesBySize[size] = landmasses;
    return landmasses;
  }

  List<Path> resolveHighways(Size size) {
    final cached = _highwaysBySize[size];
    if (cached != null) return cached;

    final highways = List<Path>.unmodifiable(
      _highwayCurves.map((curves) => _buildLine(curves, size)),
    );
    if (_highwaysBySize.length >= 4) _highwaysBySize.clear();
    _highwaysBySize[size] = highways;
    return highways;
  }

  List<Path> resolveBathymetry(Size size) {
    final cached = _bathymetryBySize[size];
    if (cached != null) return cached;
    final paths = List<Path>.unmodifiable(
      _bathymetryContours.map((contour) => _buildContour(contour, size)),
    );
    _cacheGeometry(_bathymetryBySize, size, paths);
    return paths;
  }

  List<Path> resolveBridges(Size size) => _resolvePaths(
        _bridgesBySize,
        size,
        _bridgeCurves,
      );

  List<Path> resolvePortStructures(Size size) => _resolvePaths(
        _portStructuresBySize,
        size,
        _portStructureCurves,
      );

  List<Path> resolveBuildings(Size size) {
    final cached = _buildingsBySize[size];
    if (cached != null) return cached;
    final paths = List<Path>.unmodifiable(
      _buildingFootprints.map(
        (footprint) => _buildFootprint(footprint, size),
      ),
    );
    _cacheGeometry(_buildingsBySize, size, paths);
    return paths;
  }

  List<AtlasMapLabel> resolveLabels(
    List<AtlasMapPoint> points,
    Size size, {
    required double scale,
  }) {
    if (!identical(_labelSource, points) ||
        _labelSize != size ||
        _labelScale != scale) {
      _labelSource = points;
      _labelSize = size;
      _labelScale = scale;
      _labels = _layoutLabels(points, size, scale);
    }
    return _labels;
  }

  List<AtlasMapCluster> resolveClusters(
    List<AtlasMapPoint> points, {
    required int zoomBucket,
  }) {
    if (!identical(_clusterSource, points) || _clusterBucket != zoomBucket) {
      for (final cluster in _clusters) {
        cluster.labelPainter.dispose();
      }
      _clusterSource = points;
      _clusterBucket = zoomBucket;
      _clusters = clusterAtlasMapPoints(points, zoomBucket: zoomBucket);
    }
    return _clusters;
  }

  List<AtlasMapGridLabel> resolveGridLabels() =>
      _gridLabels ??= List.unmodifiable([
        for (var column = 0; column < 5; column++)
          for (var row = 0; row < 5; row++)
            AtlasMapGridLabel(
              text: '${'GHIJK'[column]}${row + 8}',
              x: (column + .5) / 5,
              y: (row + .5) / 5,
              textPainter: _textPainterFor(
                '${'GHIJK'[column]}${row + 8}',
                const TextStyle(
                  color: Color(0x779BC5E8),
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .5,
                ),
                40,
              ),
            ),
      ]);

  void dispose() {
    for (final painter in _textPainters.values) {
      painter.dispose();
    }
    _textPainters.clear();
    for (final cluster in _clusters) {
      cluster.labelPainter.dispose();
    }
    _clusters = const [];
  }

  List<AtlasMapLabel> _layoutLabels(
    List<AtlasMapPoint> points,
    Size size,
    double scale,
  ) {
    if (size.width <= 4 || size.height <= 4) return const [];

    final candidates = <AtlasMapLabel>[];
    for (final waterLabel in _waterLabels) {
      final label = _makeLabel(
        pointId: waterLabel.id,
        text: waterLabel.text,
        anchor: waterLabel.anchor,
        kind: AtlasMapLabelKind.water,
        secondary: false,
        size: size,
        scale: scale,
      );
      if (label != null) candidates.add(label);
    }

    final districtPoints = <String, List<AtlasMapPoint>>{};
    for (final point in points) {
      if (point.kind == AtlasMapPointKind.pin) {
        districtPoints.putIfAbsent(point.district, () => []).add(point);
      }
    }
    final districts = <AtlasMapPoint>[];
    for (final entry in districtPoints.entries) {
      final group = entry.value;
      final anchor = Offset(
        group.map((point) => point.x).reduce((a, b) => a + b) / group.length,
        group.map((point) => point.y).reduce((a, b) => a + b) / group.length,
      );
      districts.add(
        AtlasMapPoint(
          id: 'district:${entry.key}',
          label: entry.key.toUpperCase(),
          category: '',
          x: anchor.dx,
          y: anchor.dy,
          kind: AtlasMapPointKind.pin,
        ),
      );
    }

    final primaryPoints = points.where((point) => point.isPrimary).toList()
      ..sort((first, second) {
        final firstSelected = first.id == _selectedPinId;
        final secondSelected = second.id == _selectedPinId;
        if (firstSelected != secondSelected) return firstSelected ? -1 : 1;
        return first.id.compareTo(second.id);
      });
    final ordinaryPoints = points.where((point) => !point.isPrimary).toList();
    if (scale >= 1.85) {
      for (final point in [...primaryPoints, ...ordinaryPoints]) {
        final label = _makeLabel(
          pointId: point.id,
          text: point.label,
          anchor: Offset(point.x, point.y),
          kind: AtlasMapLabelKind.place,
          secondary: !point.isPrimary,
          size: size,
          scale: scale,
        );
        if (label != null) candidates.add(label);
      }
    }

    for (final point in districts) {
      final label = _makeLabel(
        pointId: point.id,
        text: point.label,
        anchor: Offset(point.x, point.y),
        kind: AtlasMapLabelKind.district,
        secondary: false,
        size: size,
        scale: scale,
      );
      if (label != null) candidates.add(label);
    }

    final collisionRects = candidates
        .map((label) => Rect.fromLTWH(
              label.left * scale,
              label.top * scale,
              label.width,
              label.height,
            ))
        .toList(growable: false);
    final visibleIndices = suppressAtlasLabelCollisions(
      collisionRects,
      priorityOrder: List.generate(candidates.length, (index) => index),
    ).toSet();
    return List<AtlasMapLabel>.unmodifiable([
      for (var index = 0; index < candidates.length; index++)
        if (visibleIndices.contains(index)) candidates[index],
    ]);
  }

  AtlasMapLabel? _makeLabel({
    required String pointId,
    required String text,
    required Offset anchor,
    required AtlasMapLabelKind kind,
    required bool secondary,
    required Size size,
    required double scale,
  }) {
    final style = switch (kind) {
      AtlasMapLabelKind.place => TextStyle(
          color: secondary ? AtlasMapPalette.text : AtlasMapPalette.accent,
          fontSize: secondary ? 11 : 12,
          fontWeight: FontWeight.w700,
        ),
      AtlasMapLabelKind.district => const TextStyle(
          color: AtlasMapPalette.text,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      AtlasMapLabelKind.water => const TextStyle(
          color: AtlasMapPalette.text,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
          letterSpacing: 1.2,
        ),
    };
    final safeScale = scale.clamp(0.85, 6).toDouble();
    final screenWidth = size.width * safeScale;
    final screenHeight = size.height * safeScale;
    final maxWidth = math
        .max(1.0, math.min(kind == AtlasMapLabelKind.water ? 110.0 : 140.0, size.width - 16))
        .toDouble();
    final textPainter = _textPainterFor(text, style, maxWidth);
    final paddingX = kind == AtlasMapLabelKind.water ? 2.0 : 6.0;
    final paddingY = kind == AtlasMapLabelKind.water ? 2.0 : 4.0;
    final width = math.min(
      textPainter.width + paddingX * 2,
      screenWidth - 4,
    ).toDouble();
    final height = math.min(
      textPainter.height + paddingY * 2,
      screenHeight - 4,
    ).toDouble();
    final centered = kind != AtlasMapLabelKind.place;
    final xOffset = anchor.dx * screenWidth +
        (centered ? -width / 2 : 13);
    final yOffset = anchor.dy * screenHeight +
        (centered ? -height / 2 : -height - 4);
    final left = xOffset
        .clamp(2.0, math.max(2.0, screenWidth - width - 2).toDouble())
        .toDouble();
    final top = yOffset
        .clamp(2.0, math.max(2.0, screenHeight - height - 2).toDouble())
        .toDouble();
    return AtlasMapLabel(
      pointId: pointId,
      text: text,
      left: left / safeScale,
      top: top / safeScale,
      width: width,
      height: height,
      secondary: secondary,
      kind: kind,
      textPainter: textPainter,
    );
  }

  List<Path> _resolvePaths(
    Map<Size, List<Path>> cache,
    Size size,
    List<List<Offset>> curves,
  ) {
    final cached = cache[size];
    if (cached != null) return cached;
    final paths = List<Path>.unmodifiable(
      curves.map((curve) => _buildLine(curve, size)),
    );
    _cacheGeometry(cache, size, paths);
    return paths;
  }

  void _cacheGeometry(
    Map<Size, List<Path>> cache,
    Size size,
    List<Path> paths,
  ) {
    if (cache.length >= 4) cache.clear();
    cache[size] = paths;
  }

  TextPainter _textPainterFor(
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    final key = (text: text, style: style, maxWidth: maxWidth);
    return _textPainters.putIfAbsent(key, () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      return painter;
    });
  }
}

class _CachedPinGeometry {
  const _CachedPinGeometry(this.pin, this.point);

  final AtlasPin pin;
  final AtlasMapPoint point;
}

typedef _TextLayoutKey = ({
  String text,
  TextStyle style,
  double maxWidth,
});

class _WaterLabel {
  const _WaterLabel(this.id, this.text, this.anchor);

  final String id;
  final String text;
  final Offset anchor;
}

const _waterLabels = <_WaterLabel>[
  _WaterLabel('water:north', 'NÖRDLICHE SEE', Offset(.53, .08)),
  _WaterLabel('water:south', 'OFFENE SEE', Offset(.50, .94)),
];

const _islandCurves = <List<Offset>>[
  [
    Offset(.05, .43),
    Offset(.08, .31),
    Offset(.18, .28),
    Offset(.23, .36),
    Offset(.27, .42),
    Offset(.24, .51),
    Offset(.19, .54),
    Offset(.12, .57),
    Offset(.07, .54),
    Offset(.04, .50),
    Offset(.05, .43),
  ],
  [
    Offset(.26, .31),
    Offset(.29, .23),
    Offset(.34, .18),
    Offset(.39, .21),
    Offset(.43, .24),
    Offset(.42, .31),
    Offset(.39, .35),
    Offset(.37, .39),
    Offset(.34, .45),
    Offset(.34, .54),
    Offset(.37, .61),
    Offset(.38, .69),
    Offset(.36, .76),
    Offset(.31, .73),
    Offset(.30, .65),
    Offset(.29, .57),
    Offset(.27, .50),
    Offset(.24, .42),
    Offset(.26, .31),
  ],
  [
    Offset(.42, .22),
    Offset(.45, .17),
    Offset(.50, .15),
    Offset(.55, .18),
    Offset(.61, .19),
    Offset(.65, .23),
    Offset(.66, .29),
    Offset(.62, .32),
    Offset(.58, .34),
    Offset(.54, .31),
    Offset(.50, .32),
    Offset(.47, .35),
    Offset(.43, .33),
    Offset(.40, .28),
    Offset(.42, .22),
  ],
  [
    Offset(.48, .39),
    Offset(.53, .36),
    Offset(.60, .38),
    Offset(.64, .43),
    Offset(.70, .48),
    Offset(.72, .57),
    Offset(.68, .62),
    Offset(.64, .66),
    Offset(.62, .72),
    Offset(.65, .78),
    Offset(.62, .84),
    Offset(.58, .82),
    Offset(.55, .78),
    Offset(.58, .71),
    Offset(.55, .67),
    Offset(.51, .64),
    Offset(.49, .60),
    Offset(.50, .55),
    Offset(.46, .52),
    Offset(.43, .49),
    Offset(.43, .45),
    Offset(.45, .41),
    Offset(.48, .39),
  ],
  [
    Offset(.70, .30),
    Offset(.74, .26),
    Offset(.79, .29),
    Offset(.82, .33),
    Offset(.85, .37),
    Offset(.83, .42),
    Offset(.79, .43),
    Offset(.75, .40),
    Offset(.71, .38),
    Offset(.68, .34),
    Offset(.70, .30),
  ],
  [
    Offset(.76, .55),
    Offset(.80, .50),
    Offset(.85, .51),
    Offset(.88, .55),
    Offset(.92, .58),
    Offset(.91, .64),
    Offset(.87, .66),
    Offset(.83, .64),
    Offset(.79, .62),
    Offset(.75, .59),
    Offset(.76, .55),
  ],
  [
    Offset(.08, .67),
    Offset(.13, .59),
    Offset(.26, .59),
    Offset(.32, .65),
    Offset(.36, .72),
    Offset(.34, .82),
    Offset(.27, .87),
    Offset(.20, .91),
    Offset(.12, .87),
    Offset(.05, .80),
    Offset(.05, .72),
    Offset(.06, .69),
    Offset(.08, .67),
  ],
  [
    Offset(.78, .12),
    Offset(.84, .05),
    Offset(.92, .07),
    Offset(.96, .15),
    Offset(.99, .23),
    Offset(.95, .34),
    Offset(.92, .42),
    Offset(.89, .47),
    Offset(.82, .45),
    Offset(.78, .39),
    Offset(.74, .31),
    Offset(.76, .18),
    Offset(.78, .12),
  ],
];

Path _buildIsland(List<Offset> curves, Size size) {
  final path = Path()
    ..moveTo(curves.first.dx * size.width, curves.first.dy * size.height);
  for (var index = 1; index + 1 < curves.length; index += 2) {
    path.quadraticBezierTo(
      curves[index].dx * size.width,
      curves[index].dy * size.height,
      curves[index + 1].dx * size.width,
      curves[index + 1].dy * size.height,
    );
  }
  return path..close();
}

Path _buildLine(List<Offset> curves, Size size) {
  final path = Path()
    ..moveTo(curves.first.dx * size.width, curves.first.dy * size.height);
  for (var index = 1; index + 1 < curves.length; index += 2) {
    path.quadraticBezierTo(
      curves[index].dx * size.width,
      curves[index].dy * size.height,
      curves[index + 1].dx * size.width,
      curves[index + 1].dy * size.height,
    );
  }
  return path;
}

const _highwayCurves = <List<Offset>>[
  [
    Offset(.08, .73),
    Offset(.13, .68),
    Offset(.19, .72),
    Offset(.25, .79),
    Offset(.33, .77),
  ],
  [
    Offset(.24, .52),
    Offset(.31, .46),
    Offset(.39, .50),
    Offset(.47, .44),
    Offset(.56, .47),
    Offset(.62, .50),
    Offset(.68, .47),
  ],
  [
    Offset(.43, .28),
    Offset(.50, .23),
    Offset(.57, .29),
    Offset(.66, .32),
    Offset(.74, .29),
    Offset(.81, .25),
    Offset(.90, .32),
  ],
  [
    Offset(.66, .72),
    Offset(.73, .67),
    Offset(.80, .70),
    Offset(.87, .64),
    Offset(.94, .61),
  ],
];

const _bathymetryContours = <({Offset center, double radiusX, double radiusY})>[
  (center: Offset(.29, .45), radiusX: .13, radiusY: .18),
  (center: Offset(.29, .45), radiusX: .18, radiusY: .24),
  (center: Offset(.29, .45), radiusX: .23, radiusY: .30),
  (center: Offset(.57, .51), radiusX: .13, radiusY: .20),
  (center: Offset(.57, .51), radiusX: .18, radiusY: .26),
  (center: Offset(.57, .51), radiusX: .23, radiusY: .32),
  (center: Offset(.82, .37), radiusX: .12, radiusY: .16),
  (center: Offset(.82, .37), radiusX: .17, radiusY: .22),
  (center: Offset(.82, .37), radiusX: .22, radiusY: .28),
];

const _bridgeCurves = <List<Offset>>[
  [Offset(.34, .48), Offset(.37, .47), Offset(.40, .49), Offset(.44, .48)],
  [Offset(.61, .57), Offset(.65, .56), Offset(.69, .58), Offset(.73, .57)],
];

const _portStructureCurves = <List<Offset>>[
  [
    Offset(.08, .74),
    Offset(.11, .73),
    Offset(.17, .76),
    Offset(.17, .80),
    Offset(.12, .80),
    Offset(.08, .74),
  ],
  [
    Offset(.65, .70),
    Offset(.68, .69),
    Offset(.74, .71),
    Offset(.75, .75),
    Offset(.70, .77),
    Offset(.65, .70),
  ],
  [
    Offset(.78, .27),
    Offset(.88, .27),
    Offset(.89, .30),
    Offset(.78, .30),
    Offset(.78, .27),
  ],
];

const _buildingFootprints = <List<Offset>>[
  [Offset(.12, .72), Offset(.14, .72), Offset(.14, .74), Offset(.12, .74)],
  [Offset(.16, .69), Offset(.18, .69), Offset(.18, .71), Offset(.16, .71)],
  [Offset(.20, .73), Offset(.23, .73), Offset(.23, .75), Offset(.20, .75)],
  [Offset(.25, .77), Offset(.27, .77), Offset(.27, .79), Offset(.25, .79)],
  [Offset(.29, .42), Offset(.32, .42), Offset(.32, .44), Offset(.29, .44)],
  [Offset(.34, .46), Offset(.36, .46), Offset(.36, .48), Offset(.34, .48)],
  [Offset(.39, .43), Offset(.42, .43), Offset(.42, .45), Offset(.39, .45)],
  [Offset(.43, .47), Offset(.45, .47), Offset(.45, .49), Offset(.43, .49)],
  [Offset(.70, .64), Offset(.73, .64), Offset(.73, .66), Offset(.70, .66)],
  [Offset(.75, .68), Offset(.78, .68), Offset(.78, .70), Offset(.75, .70)],
  [Offset(.81, .63), Offset(.84, .63), Offset(.84, .65), Offset(.81, .65)],
  [Offset(.84, .71), Offset(.87, .71), Offset(.87, .73), Offset(.84, .73)],
];

Path _buildFootprint(List<Offset> points, Size size) {
  final path = Path()
    ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx * size.width, point.dy * size.height);
  }
  return path..close();
}

Path _buildContour(
  ({Offset center, double radiusX, double radiusY}) contour,
  Size size,
) =>
    Path()
      ..addOval(Rect.fromCenter(
        center: Offset(
          contour.center.dx * size.width,
          contour.center.dy * size.height,
        ),
        width: contour.radiusX * size.width,
        height: contour.radiusY * size.height,
      ));
