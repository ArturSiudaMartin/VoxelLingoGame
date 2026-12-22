import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import 'street_layout.dart';
import 'street_look.dart';

/// Quest tracker: who's next and how far, plus the whole street as a row
/// of dots you can tap to travel to.
class QuestTracker extends StatelessWidget {
  const QuestTracker({super.key, 
    required this.street,
    required this.playerZ,
    required this.looks,
    required this.objective,
    required this.streetName,
    required this.cityName,
    required this.onStopTap,
  });

  final StreetLayout street;
  final double playerZ;
  final Map<String, StopLook> looks;
  final StreetStop? objective;
  final String streetName;
  final String cityName;
  final void Function(StreetStop) onStopTap;

  @override
  Widget build(BuildContext context) {
    final done = street.stops
        .where((s) => looks[s.station.id]?.done ?? false)
        .length;
    final next = objective;
    final distance = next == null
        ? null
        : (StreetLayout.standZ(next) - playerZ).round();
    final nextName = next == null ? null : looks[next.station.id]?.name;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
      decoration: BoxDecoration(
        color: Palette.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow(lift: 0.6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$cityName · $streetName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Text(
                '$done/${street.stops.length}',
                style: const TextStyle(
                  color: Palette.inkSoft,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Icon(
                next == null ? Icons.celebration_rounded : Icons.flag_rounded,
                size: 15,
                color: Palette.peachDeep,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  next == null
                      ? 'Everyone met on this street!'
                      : distance!.abs() <= 3
                      ? '$nextName is right here'
                      : '$nextName · ${distance.abs()} m ${distance > 0 ? 'ahead' : 'behind'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.inkSoft,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 26,
            child: LayoutBuilder(
              builder: (context, c) => _RouteDots(
                width: c.maxWidth,
                street: street,
                playerZ: playerZ,
                looks: looks,
                objectiveId: next?.station.id,
                onStopTap: onStopTap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteDots extends StatelessWidget {
  const _RouteDots({
    required this.width,
    required this.street,
    required this.playerZ,
    required this.looks,
    required this.objectiveId,
    required this.onStopTap,
  });

  final double width;
  final StreetLayout street;
  final double playerZ;
  final Map<String, StopLook> looks;
  final String? objectiveId;
  final void Function(StreetStop) onStopTap;

  static const double _inset = 10;

  double _xFor(double z) =>
      _inset + (width - _inset * 2) * (z / street.length).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: _inset,
          right: _inset,
          top: 11,
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: Palette.gray,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        // Walked so far.
        Positioned(
          left: _inset,
          top: 11,
          child: Container(
            width: (_xFor(playerZ) - _inset).clamp(0.0, width),
            height: 4,
            decoration: BoxDecoration(
              color: Palette.lemon,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        for (final stop in street.stops)
          Positioned(
            left: _xFor(stop.z) - 13,
            top: 0,
            child: Semantics(
              button: true,
              label:
                  'Walk to ${looks[stop.station.id]?.name ?? stop.station.name}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onStopTap(stop),
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: Center(child: _dot(stop)),
                ),
              ),
            ),
          ),
        // You are here.
        Positioned(
          left: _xFor(playerZ) - 7,
          top: 6,
          child: IgnorePointer(
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: Palette.ink,
                shape: BoxShape.circle,
                border: Border.all(color: Palette.white, width: 2.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dot(StreetStop stop) {
    final look = looks[stop.station.id];
    final isNext = stop.station.id == objectiveId;
    final done = look?.done ?? false;
    final locked = look?.locked ?? false;
    final size = isNext ? 14.0 : 10.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? Palette.lemonShade
            : isNext
            ? Palette.peachDeep
            : locked
            ? Palette.lilac
            : Palette.white,
        border: Border.all(
          color: done || isNext ? Palette.white : Palette.grayShade,
          width: 2,
        ),
      ),
    );
  }
}
