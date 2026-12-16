import 'package:atlas_030/models/atlas_pin.dart';
import 'package:atlas_030/widgets/map/atlas_geometry_cache.dart';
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
      const Offset(523, 500),
      const Size(1000, 1000),
    )!;
    expect(isAtlasMapHitWithinTouchTarget(outside, scale: 2), isFalse);
  });

  test('uses discrete zoom buckets and merges nearby map pins', () {
    final points = [
      const AtlasMapPoint(
        id: 'one',
        label: 'One',
        category: 'landmark',
        x: .20,
        y: .30,
        kind: AtlasMapPointKind.pin,
      ),
      const AtlasMapPoint(
        id: 'two',
        label: 'Two',
        category: 'intel',
        x: .22,
        y: .31,
        kind: AtlasMapPointKind.pin,
      ),
      const AtlasMapPoint(
        id: 'three',
        label: 'Three',
        category: 'stash',
        x: .16,
        y: .30,
        kind: AtlasMapPointKind.pin,
      ),
    ];

    final cache = AtlasGeometryCache();
    addTearDown(cache.dispose);
    final overview = cache.resolveClusters(points, zoomBucket: 0);
    final intermediate = cache.resolveClusters(points, zoomBucket: 1);
    expect(overview.single.count, 3);
    expect(intermediate.single.count, 2);
    expect(cache.resolveClusters(points, zoomBucket: 2), isEmpty);
    expect(cache.resolveClusters(points, zoomBucket: 0), same(overview));
    expect(cache.resolveClusters(points, zoomBucket: 1), same(intermediate));
  });

  test('world coordinate projection is shared and reversible', () {
    final coordinate = projectAtlasWorldCoordinate(
      const Offset(.2382857143, .4268571429),
    );

    expect(coordinate.formatted, '-3664, 1024');
    expect(coordinate.toNormalized().dx, closeTo(.2382857143, .0001));
    expect(coordinate.toNormalized().dy, closeTo(.4268571429, .0001));
  });
}
