import 'dart:math' as math;

/// The player's body on the street: position, speed and where they're
/// heading. Pure maths, no widgets, so the feel of walking can be tuned and
/// tested on its own.
///
/// Walking used to be a switch: hold the button and you were instantly at
/// full speed, let go and you stopped dead, and you could only ever go
/// forward. This gives the body weight instead:
///  * it speeds up and slows down smoothly ([accel], [brake]),
///  * it walks both ways,
///  * it can travel by itself to a point ([travelTo]) and arrive gently,
///  * and when you let go near someone it drifts the last few steps to
///    stand in front of them ([magnetTo]), so stopping is never fiddly.
class StreetWalker {
  StreetWalker({required this.length, double start = 0})
      : z = start.clamp(0.0, length);

  /// Where the street ends, in metres.
  final double length;

  /// Where the player is standing.
  double z;

  /// Metres per second; negative is walking back towards the start.
  double velocity = 0;

  /// Total distance walked. Drives the stride, so feet move exactly as far
  /// as the body does instead of sliding.
  double distance = 0;

  /// -1, 0 or 1: which way the learner is holding.
  int input = 0;

  /// A point being walked to by itself. Null when under the learner's
  /// control.
  double? target;

  /// Top speeds. Auto-travel is a brisk walk; long trips go faster so
  /// crossing a whole street never feels like a chore.
  static const double walkSpeed = 6.0;
  static const double backSpeed = 4.0;
  static const double travelSpeed = 9.0;
  static const double longTravelSpeed = 16.0;

  /// m/s². Speeding up is a little slower than stopping, like a person.
  static const double accel = 12.0;
  static const double brake = 18.0;

  bool get isMoving => velocity.abs() > 0.05;

  bool get isTravelling => target != null;

  /// Hold to walk. Taking control cancels any trip in progress.
  void hold(int direction) {
    input = direction.sign;
    if (input != 0) target = null;
  }

  void release() => input = 0;

  /// Walk to [destination] without further input, arriving at rest.
  void travelTo(double destination) {
    target = destination.clamp(0.0, length);
    input = 0;
  }

  /// When the learner lets go within [radius] of [standAt], finish the walk
  /// for them. Returns whether it took over.
  bool magnetTo(double standAt, {double radius = 7}) {
    if (input != 0 || target != null) return false;
    if ((standAt - z).abs() > radius || (standAt - z).abs() < 0.15) return false;
    target = standAt;
    return true;
  }

  void stop() {
    velocity = 0;
    input = 0;
    target = null;
  }

  /// Advances by [dt] seconds.
  void update(double dt) {
    if (dt <= 0) return;
    dt = math.min(dt, 0.05); // a dropped frame shouldn't teleport anyone

    final goal = target;
    double desired;
    if (goal != null) {
      final remaining = goal - z;
      final top = remaining.abs() > 40 ? longTravelSpeed : travelSpeed;
      // The speed from which braking at [brake] stops exactly on the goal.
      final arrive = math.sqrt(2 * brake * remaining.abs()) * 0.9;
      desired = remaining.sign * math.min(top, arrive);
      if (remaining.abs() < 0.05) {
        distance += remaining.abs();
        z = goal;
        velocity = 0;
        target = null;
        return;
      }
    } else {
      desired = input > 0 ? walkSpeed : (input < 0 ? -backSpeed : 0);
    }

    final rate = desired.abs() > velocity.abs() && desired.sign != -velocity.sign ? accel : brake;
    final delta = desired - velocity;
    final step = rate * dt;
    velocity += delta.abs() <= step ? delta : step * delta.sign;

    final before = z;
    z = (z + velocity * dt).clamp(0.0, length);
    if (z == 0 || z == length) {
      if ((z == 0 && velocity < 0) || (z == length && velocity > 0)) velocity = 0;
    }
    if (goal != null && (before - goal).sign != (z - goal).sign && z != goal) {
      // Overshot by rounding: land on it.
      z = goal;
      velocity = 0;
      target = null;
    }
    distance += (z - before).abs();
  }
}
