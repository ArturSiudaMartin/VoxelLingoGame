import 'package:flutter/material.dart';

/// The transition for stepping into a place — a station's conversation, a
/// saved transcript, a city — and back out again.
///
/// The app's other motion is small and physical (the objective arrow bobs,
/// the mic pulses, the speaking avatar lifts), so this is the same idea at
/// screen scale: the new screen fades in while settling from very slightly
/// too large, as if you'd walked through the door and your eyes adjusted.
/// Popping plays it backwards, so leaving feels like leaving rather than
/// like the app switching tabs.
///
/// NPC sprites are [Hero]-tagged by NPC id on both sides (see
/// [npcHeroTag]), so the person you walked up to in the street glides into
/// place as the one talking to you.
class BuildingRoute<T> extends PageRouteBuilder<T> {
  BuildingRoute({required WidgetBuilder builder, super.settings})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionDuration: enterDuration,
          reverseTransitionDuration: exitDuration,
          transitionsBuilder: _transition,
        );

  static const Duration enterDuration = Duration(milliseconds: 340);
  static const Duration exitDuration = Duration(milliseconds: 280);

  static Widget _transition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final eased = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: eased,
      child: ScaleTransition(
        scale: Tween<double>(begin: 1.06, end: 1.0).animate(eased),
        child: child,
      ),
    );
  }
}

/// Hero tag for an NPC's sprite. One per person per route: a city draws
/// each NPC once, and the conversation draws whoever is speaking.
Object npcHeroTag(String npcId) => 'npc-$npcId';
