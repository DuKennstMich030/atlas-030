import 'dart:math' as math;

import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/models/atlas_safehouse.dart';
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';

import 'atlas_cartography.dart';
import 'atlas_map_palette.dart';
import 'map_geometry.dart';

class AtlasGeometryCache {
  List<AtlasPin>? _pins;
  AtlasSafehouse? _safehouse;
  String? _selectedPinId;
  Set<String> _radarPinIds = const {};
  List<AtlasMapPoint> _points = const [];
  final _cartography = <Size, AtlasCartography>{};
  final _text = <(String, TextStyle, double), TextPainter>{};
  final _clusters = <int, List<AtlasMapCluster>>{};
  List<AtlasMapPoint>? _clusterSource;
  String? _clusterSelection;
  List<AtlasMapGridLabel>? _gridLabels;
  List<AtlasMapLabel> _labels = const [];
  (List<AtlasMapPoint>, Size, double, Offset, Size?)? _labelKey;

  AtlasCartography resolveCartography(Size size) {
    if (!_cartography.containsKey(size) && _cartography.length >= 4) {
      _cartography.remove(_cartography.keys.first);
    }
    return _cartography.putIfAbsent(size, () => AtlasCartography(size));
  }

  List<AtlasMapPoint> resolvePoints({
    required List<AtlasPin> pins,
    required AtlasSafehouse? safehouse,
    required String? selectedPinId,
    required Set<String> radarPinIds,
  }) {
    if (listEquals(_pins, pins) &&
        identical(_safehouse, safehouse) &&
        _selectedPinId == selectedPinId &&
        setEquals(_radarPinIds, radarPinIds)) {
      return _points;
    }
    _pins = pins;
    _safehouse = safehouse;
    _selectedPinId = selectedPinId;
    _radarPinIds = Set.unmodifiable(radarPinIds);
    return _points = List.unmodifiable([
      for (final pin in pins)
        projectAtlasPin(
          pin,
          isPrimary: pin.id == selectedPinId || radarPinIds.contains(pin.id),
          isRadar: radarPinIds.contains(pin.id),
        ),
      if (safehouse != null) projectAtlasSafehouse(safehouse),
    ]);
  }

  List<AtlasMapCluster> resolveClusters(
    List<AtlasMapPoint> points, {
    required int zoomBucket,
  }) {
    if (_clusterSelection != _selectedPinId || !_sameClusterGeometry(points)) {
      _clearClusters();
      _clusterSelection = _selectedPinId;
    }
    _clusterSource = points;
    return _clusters.putIfAbsent(
      zoomBucket,
      () => clusterAtlasMapPoints(points, zoomBucket: zoomBucket, selectedPinId: _selectedPinId),
    );
  }

  bool _sameClusterGeometry(List<AtlasMapPoint> points) {
    final previous = _clusterSource;
    if (identical(previous, points)) return true;
    if (previous == null || previous.length != points.length) return false;
    for (var index = 0; index < points.length; index++) {
      final a = previous[index];
      final b = points[index];
      if (a.id != b.id || a.x != b.x || a.y != b.y ||
          a.kind != b.kind || a.category != b.category) {
        return false;
      }
    }
    return true;
  }

  void _clearClusters() {
    for (final clusters in _clusters.values) {
      for (final cluster in clusters) {
        cluster.labelPainter.dispose();
      }
    }
    _clusters.clear();
  }

  List<AtlasMapGridLabel> resolveGridLabels() =>
      _gridLabels ??= List.unmodifiable([
        for (var column = 0; column < 5; column++)
          for (var row = 0; row < 5; row++)
            AtlasMapGridLabel(
              text: '${'GHIJK'[column]}${row + 8}',
              x: (column + .08) / 5,
              y: (row + .07) / 5,
              textPainter: _layout(
                '${'GHIJK'[column]}${row + 8}',
                const TextStyle(
                  color: Color(0xB09BC5E8),
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .5,
                ),
                40,
              ),
            ),
      ]);

  List<AtlasMapLabel> resolveLabels(
    List<AtlasMapPoint> points,
    Size size, {
    required double scale,
    Offset viewportOffset = Offset.zero,
    Size? viewportSize,
  }) {
    if (size.width <= 4 || size.height <= 4) return const [];
    final key = (points, size, scale, viewportOffset, viewportSize);
    if (_labelKey == key) return _labels;
    _labelKey = key;
    final screen = size * scale;
    final viewport = viewportSize;
    final blocked = <Rect>[
      if (viewport != null) ...atlasMapHudExclusions(viewport),
    ];

    AtlasMapLabel? build(String id, String text, Offset anchor, AtlasMapLabelKind kind,
        {bool secondary = false}) {
      final style = switch (kind) {
        AtlasMapLabelKind.place => TextStyle(
            color: secondary ? AtlasMapPalette.text : AtlasMapPalette.accent,
            fontSize: secondary ? 11 : 12,
            fontWeight: FontWeight.w700,
          ),
        AtlasMapLabelKind.district => const TextStyle(
            color: AtlasMapPalette.text,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: .8,
          ),
        AtlasMapLabelKind.water => const TextStyle(
            color: AtlasMapPalette.muted,
            fontSize: 9,
            fontStyle: FontStyle.italic,
            letterSpacing: 1.1,
          ),
      };
      final padX = kind == AtlasMapLabelKind.water ? 2 : 6;
      final padY = kind == AtlasMapLabelKind.water ? 2 : 4;
      final painter = _layout(text, style, math.max(1.0, math.min(140.0, size.width * .42 - 12)));
      final width = painter.width + padX * 2;
      final height = painter.height + padY * 2;
      final place = kind == AtlasMapLabelKind.place;
      final pin = Offset(anchor.dx * screen.width, anchor.dy * screen.height);
      double left;
      double top;
      if (place && viewport != null) {
        // Zoomed pin labels are placed in viewport space: inside the screen
        // edges and clear of HUD controls and district banners.
        final onScreen = pin + viewportOffset;
        if (!(Offset.zero & viewport).contains(onScreen)) return null;
        Rect? chosen;
        for (final candidate in [
          Offset(onScreen.dx + 11, onScreen.dy - height - 4),
          Offset(onScreen.dx + 11, onScreen.dy + 4),
          Offset(onScreen.dx - width - 11, onScreen.dy - height - 4),
          Offset(onScreen.dx - width - 11, onScreen.dy + 4),
        ]) {
          final rect = Rect.fromLTWH(
            clampAtlasLabelLeft(candidate.dx, width, viewport.width),
            candidate.dy.clamp(2.0, math.max(2.0, viewport.height - height - 2)).toDouble(),
            width,
            height,
          );
          if (!blocked.any(rect.overlaps)) {
            chosen = rect;
            break;
          }
        }
        if (chosen == null) return null;
        left = chosen.left - viewportOffset.dx;
        top = chosen.top - viewportOffset.dy;
      } else {
        final x = pin.dx + (place ? 11 : -width / 2);
        final y = pin.dy - (place ? height + 4 : height / 2);
        left = x.clamp(2.0, math.max(2.0, screen.width - width - 2)).toDouble();
        top = y.clamp(2.0, math.max(2.0, screen.height - height - 2)).toDouble();
      }
      return AtlasMapLabel(
        pointId: id,
        text: text,
        left: left / scale,
        top: top / scale,
        width: width,
        height: height,
        secondary: secondary,
        kind: kind,
        textPainter: painter,
      );
    }

    final districts = [
      for (final district in atlasDistrictAnchors.entries)
        build('district:${district.key}', district.key, district.value, AtlasMapLabelKind.district)!,
    ];
    for (final district in districts) {
      blocked.add(Rect.fromLTWH(
        district.left * scale + viewportOffset.dx,
        district.top * scale + viewportOffset.dy,
        district.width,
        district.height,
      ));
    }

    final labels = <AtlasMapLabel>[];
    void addPoint(AtlasMapPoint point) {
      final label = build(
        point.id, point.label, Offset(point.x, point.y), AtlasMapLabelKind.place,
        secondary: !point.isPrimary,
      );
      if (label != null) labels.add(label);
    }

    if (scale >= 1.80) {
      for (final point in points.where((point) => point.id == _selectedPinId)) {
        addPoint(point);
      }
    }
    labels.addAll(districts);
    if (scale >= 1.80) {
      for (final point in points.where((point) => point.isPrimary && point.id != _selectedPinId)) {
        addPoint(point);
      }
      for (final point in points.where((point) => !point.isPrimary)) {
        addPoint(point);
      }
    }
    labels.add(build('water:north', 'NÖRDLICHE SEE', const Offset(.53, .05), AtlasMapLabelKind.water)!);
    labels.add(build('water:south', 'OFFENE SEE', const Offset(.38, .96), AtlasMapLabelKind.water)!);
    final indices = suppressAtlasLabelCollisions(
      [
        for (final label in labels)
          Rect.fromLTWH(label.left * scale, label.top * scale, label.width, label.height),
      ],
      priorityOrder: List.generate(labels.length, (index) => index),
    );
    return _labels = List.unmodifiable(indices.map((index) => labels[index]));
  }

  TextPainter _layout(String text, TextStyle style, double width) =>
      _text.putIfAbsent((text, style, width), () => TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            ellipsis: '…',
          )..layout(maxWidth: width));

  void dispose() {
    _clearClusters();
    for (final painter in _text.values) {
      painter.dispose();
    }
    _text.clear();
    _cartography.clear();
  }
}
