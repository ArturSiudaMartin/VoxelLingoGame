import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/data/models/world.dart';
import 'package:voxel_lingo/features/street/street_layout.dart';

void main() {
  final world = WorldDef.fromJson(
    jsonDecode(File('assets/content/es/world.json').readAsStringSync()),
  );

  for (final city in world.cities) {
    group(city.name, () {
      final layout = StreetLayout.forCity(city);

      test('stops follow the authored order down the street', () {
        expect(layout.stops.map((s) => s.station.id), city.stations.map((s) => s.id));
        for (var i = 1; i < layout.stops.length; i++) {
          expect(layout.stops[i].z, greaterThan(layout.stops[i - 1].z));
        }
        expect(layout.length, greaterThan(layout.stops.last.z));
      });

      test('stops without a set side alternate', () {
        for (var i = 1; i < layout.stops.length; i++) {
          if (city.stations[i].side != null) continue;
          expect(layout.stops[i].side, isNot(layout.stops[i - 1].side));
        }
      });

      test('no ordinary building stands in a landmark square', () {
        for (final stop in layout.stops) {
          if (stop.landmarkArt == null) continue;
          final (from, to) = stop.plazaSpan;
          for (final building in layout.buildings) {
            if (building.side != stop.side) continue;
            final overlaps = building.far > from && building.near < to;
            expect(overlaps, isFalse,
                reason: '${stop.station.id}: building ${building.near}..${building.far}');
          }
        }
      });

      test('buildings on each side do not overlap', () {
        for (final side in StreetSide.values) {
          final row = layout.buildings.where((b) => b.side == side).toList()
            ..sort((a, b) => a.near.compareTo(b.near));
          for (var i = 1; i < row.length; i++) {
            expect(row[i].near, greaterThanOrEqualTo(row[i - 1].far - 1e-9));
          }
        }
      });

      test('the same city always builds the same street', () {
        final again = StreetLayout.forCity(city);
        expect(again.buildings.length, layout.buildings.length);
        expect(again.buildings.first.height, layout.buildings.first.height);
      });
    });
  }

  group('reach', () {
    final layout = StreetLayout.forCity(world.city('madrid')!);
    final first = layout.stops.first;

    test('a stop is in reach just before and just after it', () {
      expect(layout.stopInReach(first.z - 5)?.station.id, first.station.id);
      expect(layout.stopInReach(first.z + 1)?.station.id, first.station.id);
    });

    test('nobody is in reach halfway between stops', () {
      expect(layout.stopInReach(first.z + StreetLayout.stopSpacing / 2), isNull);
    });

    test('arrival is just before the next person to meet', () {
      final next = layout.stops[3];
      final z = layout.arrivalZ(next.station);
      expect(z, lessThan(next.z));
      expect(layout.stopInReach(z), isNull);
      expect(layout.arrivalZ(null), 0);
    });
  });

  test('the camera shrinks things with distance', () {
    final camera = StreetCamera(viewport: const Size(390, 700), cameraZ: 0);
    expect(camera.scaleAt(10), closeTo(camera.scaleAt(20) * 2, 1e-9));
    final near = camera.project(0, 0, 5);
    final far = camera.project(0, 0, 50);
    expect(far.dy, lessThan(near.dy));
    expect(far.dy, greaterThan(camera.horizon));
  });
}
