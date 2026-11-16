import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/features/street/street_walker.dart';

/// How walking down a street feels: momentum, both directions, travelling
/// to a person by itself, and stopping in front of them.
void main() {
  void run(StreetWalker w, double seconds, {double dt = 1 / 60}) {
    for (var t = 0.0; t < seconds; t += dt) {
      w.update(dt);
    }
  }

  test('speeds up gradually rather than jumping to full speed', () {
    final w = StreetWalker(length: 500)..hold(1);
    w.update(1 / 60);
    expect(w.velocity, greaterThan(0));
    expect(w.velocity, lessThan(StreetWalker.walkSpeed));
    run(w, 2);
    expect(w.velocity, closeTo(StreetWalker.walkSpeed, 0.01));
  });

  test('eases to a stop when let go', () {
    final w = StreetWalker(length: 500)..hold(1);
    run(w, 2);
    w.release();
    w.update(1 / 60);
    expect(w.velocity, greaterThan(0), reason: 'not a dead stop');
    run(w, 1);
    expect(w.velocity, 0);
    expect(w.isMoving, isFalse);
  });

  test('walks backwards, slower than forwards', () {
    final w = StreetWalker(length: 500, start: 100)..hold(-1);
    run(w, 2);
    expect(w.z, lessThan(100));
    expect(w.velocity, closeTo(-StreetWalker.backSpeed, 0.01));
  });

  test('never leaves the street', () {
    final back = StreetWalker(length: 50, start: 1)..hold(-1);
    run(back, 3);
    expect(back.z, 0);
    expect(back.velocity, 0);

    final on = StreetWalker(length: 50, start: 45)..hold(1);
    run(on, 5);
    expect(on.z, 50);
    expect(on.velocity, 0);
  });

  test('travels to a point and arrives exactly, at rest', () {
    for (final target in [3.0, 17.5, 60.0, 240.0]) {
      final w = StreetWalker(length: 500)..travelTo(target);
      run(w, 30);
      expect(w.z, target, reason: 'target $target');
      expect(w.velocity, 0);
      expect(w.isTravelling, isFalse);
    }
  });

  test('travels backwards too', () {
    final w = StreetWalker(length: 500, start: 200)..travelTo(120);
    run(w, 30);
    expect(w.z, 120);
  });

  test('long trips go faster than short ones', () {
    final short = StreetWalker(length: 500)..travelTo(20);
    final long = StreetWalker(length: 500)..travelTo(300);
    var shortTop = 0.0, longTop = 0.0;
    for (var i = 0; i < 600; i++) {
      short.update(1 / 60);
      long.update(1 / 60);
      shortTop = shortTop > short.velocity ? shortTop : short.velocity;
      longTop = longTop > long.velocity ? longTop : long.velocity;
    }
    expect(longTop, greaterThan(shortTop));
  });

  test('taking control cancels a trip', () {
    final w = StreetWalker(length: 500)..travelTo(300);
    run(w, 1);
    w.hold(-1);
    expect(w.isTravelling, isFalse);
  });

  test('magnet finishes a walk only when close and idle', () {
    final w = StreetWalker(length: 500, start: 95);
    expect(w.magnetTo(100), isTrue);
    run(w, 5);
    expect(w.z, 100);

    final far = StreetWalker(length: 500, start: 50);
    expect(far.magnetTo(100), isFalse);

    final busy = StreetWalker(length: 500, start: 98)..hold(1);
    expect(busy.magnetTo(100), isFalse);
  });

  test('stride distance matches the ground covered', () {
    final w = StreetWalker(length: 500)..travelTo(80);
    run(w, 30);
    expect(w.distance, closeTo(80, 1e-6));
  });

  test('a dropped frame does not teleport', () {
    final w = StreetWalker(length: 500)..hold(1);
    run(w, 2);
    final before = w.z;
    w.update(2.0); // a two-second hitch
    expect(w.z - before, lessThan(1));
  });
}
