import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../art/avatar_parts.dart' show AvatarPose;
import '../../data/models/world.dart';
import '../../widgets/joystick.dart';
import 'city_view_model.dart';

/// The player's position, heading and walk cycle inside one city.
///
/// Pulled out of the screen so the rules — a released stick stops you dead,
/// a stalled frame can't teleport you, you face the way you last walked —
/// can be tested without a widget tree. The screen calls [tick] once per
/// frame and redraws only when it returns true.
class PlayerController extends ChangeNotifier {
  PlayerController({required this.geometry, Offset? start})
      : _position = start ?? geometry.spawn;

  final CityGeometry geometry;

  /// World pixels per second at a full push. See [joystickStep].
  static const double speed = 680;

  /// How long a push takes to reach full speed. Short enough that movement
  /// feels immediate, long enough that a tap doesn't jerk the camera. Release
  /// is deliberately *not* eased: the stick coming back to centre stops the
  /// player the same frame, which is what "no sliding" means in practice.
  static const double rampSeconds = 0.07;

  /// Anything longer than this between frames is treated as a hitch, not as
  /// time the player should have been walking for.
  static const Duration maxFrame = Duration(milliseconds: 33);

  Offset _position;

  /// Raw stick vector, magnitude 0..1.
  Offset _input = Offset.zero;

  /// The vector actually driving movement: [_input] eased in on push, snapped
  /// to zero on release.
  Offset _drive = Offset.zero;

  /// Unit vector of the last direction walked. Starts facing right, which is
  /// the way every sprite is drawn.
  Offset _facing = const Offset(1, 0);

  double _walkPhase = 0;
  bool _frozen = false;

  Offset get position => _position;

  Offset get facing => _facing;

  bool get facingLeft => _facing.dx < 0;

  bool get isMoving => _drive != Offset.zero;

  /// Radians through the current step cycle; drives the bob and the leg
  /// frames.
  double get walkPhase => _walkPhase;

  /// Frozen while a sheet or the map is open. Also drops any held input, so
  /// a stick that was pushed when the sheet opened can't carry the player
  /// off the moment it closes.
  bool get frozen => _frozen;

  set frozen(bool value) {
    _frozen = value;
    if (value) {
      _input = Offset.zero;
      _stop();
    }
  }

  /// Feeds the joystick. [Offset.zero] means released.
  void setInput(Offset vector) {
    if (vector == Offset.zero) {
      _input = Offset.zero;
      _drive = Offset.zero;
      return;
    }
    final magnitude = vector.distance;
    if (!magnitude.isFinite || magnitude == 0) {
      _input = Offset.zero;
      _drive = Offset.zero;
      return;
    }
    _input = magnitude > 1 ? vector / magnitude : vector;
  }

  /// How far the sprite lifts off its baseline this frame. |sin| so it only
  /// ever rises, giving two footfalls per cycle.
  double get walkBob => isMoving ? 3.2 * math.sin(_walkPhase).abs() : 0;

  /// Two stride frames with a contact frame between them: A, contact, B,
  /// contact. Combined with the bob this reads as walking rather than a
  /// sprite gliding across the ground.
  AvatarPose get pose {
    if (!isMoving) return AvatarPose.idle;
    final quarter = ((_walkPhase / math.pi) % 2.0);
    if (quarter < 0.5) return AvatarPose.strideA;
    if (quarter < 1.0) return AvatarPose.idle;
    if (quarter < 1.5) return AvatarPose.strideB;
    return AvatarPose.idle;
  }

  /// Advances one frame. Returns true if anything visible changed.
  bool tick(Duration delta) {
    if (_frozen || _input == Offset.zero) {
      return _stop();
    }

    final clamped = delta > maxFrame ? maxFrame : delta;
    final seconds = clamped.inMicroseconds / Duration.microsecondsPerSecond;
    if (seconds <= 0) return false;

    // Exponential approach: fast at first, settling exactly on the input.
    final k = 1 - math.exp(-seconds / rampSeconds);
    _drive += (_input - _drive) * k;
    if ((_drive - _input).distance < 0.02) _drive = _input;

    final step = joystickStep(_drive, clamped, speed: speed);
    _position = geometry.resolveMove(_position, step);
    _facing = _input / _input.distance;
    _walkPhase += seconds * (7 + 9 * _drive.distance.clamp(0.0, 1.0));
    return true;
  }

  /// Drops to a standing pose. Returns true if that was a change.
  bool _stop() {
    final changed = _drive != Offset.zero || _walkPhase != 0;
    _drive = Offset.zero;
    _walkPhase = 0;
    return changed;
  }

  /// The station the player could talk to right now: close enough, unlocked,
  /// and roughly in front of them. Standing with your back to someone doesn't
  /// count — but standing right next to them does, whichever way you face,
  /// so the prompt never feels like it's being withheld on a technicality.
  StationDef? stationInReach(
    bool Function(StationDef) unlocked, {
    double radius = 92,
    double hugRadius = 44,
    double coneCosine = 0.25,
  }) {
    StationDef? nearest;
    var best = radius;
    for (final station in geometry.city.stations) {
      if (!unlocked(station)) continue;
      final toNpc = geometry.stationPosition(station) - _position;
      final distance = toNpc.distance;
      if (distance >= best) continue;
      if (distance > hugRadius) {
        final dot = (toNpc / distance).dx * _facing.dx +
            (toNpc / distance).dy * _facing.dy;
        if (dot < coneCosine) continue;
      }
      best = distance;
      nearest = station;
    }
    return nearest;
  }

  /// Teleports, e.g. when the city geometry is rebuilt for a new viewport.
  void moveTo(Offset position) {
    _position = position;
  }
}
