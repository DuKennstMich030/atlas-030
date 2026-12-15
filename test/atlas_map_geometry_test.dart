import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/widgets/map/map_geometry.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pin = AtlasPin(
    id: 'shore',
    title: 'Shore',
    district: 'North',
    category: 'Landmark',
    x: 0.25,
    y: 0.75,
    chapterMin: 1,
    missable: false,
    tip: '',
  );

  test('projects normalized catalog coordinates without changing scale', () {
    final point = projectAtlasPin(pin, isPrimary: false);

    expect(point.x, 0.25);
    expect(point.y, 0.75);
  });

  test('finds nearest point and keeps the 44px radius screen-sized', () {
    const point = AtlasMapPoint(
      id: 'center',
      label: 'Center',
      category: 'Landmark',
      x: 0.5,
      y: 0.5,
      kind: AtlasMapPointKind.pin,
    );
    final hit = nearestAtlasMapPoint(
      const [point],
      const Offset(522, 500),
      const Size(1000, 1000),
    );

    expect(hit, isNotNull);
    expect(
      isAtlasMapHitWithinTouchTarget(hit!, scale: 2),
      isTrue,
    );

    final outside = nearestAtlasMapPoint(
      const [point],
      const       Offset(523, 500),
      const Size(1000, 1000),
    )!;
    expect(isAtlasMapHitWithinTouchTarget(outside, scale: 2), isFalse);
  });
}
