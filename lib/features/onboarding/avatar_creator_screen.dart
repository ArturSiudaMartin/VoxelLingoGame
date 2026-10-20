import 'package:flutter/material.dart';

import '../../data/models/avatar.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/readable_text.dart';
import '../../widgets/voxel_ui.dart';

/// Build-your-character step.
///
/// Every choice repaints the same sprite from parts, so the preview is the
/// real thing rather than a mock-up — what you see here is exactly what walks
/// around the world.
class AvatarCreatorScreen extends StatefulWidget {
  const AvatarCreatorScreen({
    super.key,
    required this.initial,
    required this.playerName,
    required this.onDone,
  });

  final AvatarConfig initial;

  /// Shown on the tag above the head.
  final String playerName;

  final void Function(AvatarConfig) onDone;

  @override
  State<AvatarCreatorScreen> createState() => _AvatarCreatorScreenState();
}

class _AvatarCreatorScreenState extends State<AvatarCreatorScreen> {
  late AvatarConfig _config = widget.initial;

  @override
  Widget build(BuildContext context) {
    final layout = Layout.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(24, layout.s(14), 24, layout.s(6)),
              child: ReadableText(
                'Make your character',
                style: TextStyle(
                  fontSize: layout.s(24),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: AvatarStagePanel(
                child: AvatarSprite(
                  config: _config,
                  // A share of the screen: on a short phone the preview gives
                  // way so the colour pickers stay reachable.
                  height: layout.heightFraction(0.22, min: 110, max: 190),
                  nameTag: widget.playerName,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                children: [
                  _ChoiceRow<AvatarGender>(
                    label: 'Body',
                    values: AvatarGender.values,
                    selected: _config.gender,
                    labelFor: (g) => g.label,
                    onPick: (g) => setState(() => _config = _config.copyWith(gender: g)),
                  ),
                  _SwatchRow<HairColour>(
                    label: 'Hair',
                    values: HairColour.values,
                    selected: _config.hair,
                    colourFor: (h) => h.colour,
                    labelFor: (h) => h.label,
                    onPick: (h) => setState(() => _config = _config.copyWith(hair: h)),
                  ),
                  _SwatchRow<ClothColour>(
                    label: 'T-shirt',
                    values: ClothColour.values,
                    selected: _config.shirt,
                    colourFor: (c) => c.colour,
                    labelFor: (c) => c.label,
                    onPick: (c) => setState(() => _config = _config.copyWith(shirt: c)),
                  ),
                  _SwatchRow<ClothColour>(
                    label: 'Trousers',
                    values: ClothColour.values,
                    selected: _config.trousers,
                    colourFor: (c) => c.colour,
                    labelFor: (c) => c.label,
                    onPick: (c) =>
                        setState(() => _config = _config.copyWith(trousers: c)),
                  ),
                  _SwatchRow<ClothColour>(
                    label: 'Shoes',
                    values: ClothColour.values,
                    selected: _config.shoes,
                    colourFor: (c) => c.colour,
                    labelFor: (c) => c.label,
                    onPick: (c) => setState(() => _config = _config.copyWith(shoes: c)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
              child: VoxelButton(
                label: "That's me",
                onPressed: () => widget.onDone(_config),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Row of text options, used for body shape.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.labelFor,
    required this.onPick,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) labelFor;
  final void Function(T) onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final value in values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: VoxelButton(
                      label: labelFor(value),
                      compact: true,
                      color: value == selected ? Palette.lemon : Palette.white,
                      onPressed: () => onPick(value),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Row of colour swatches.
class _SwatchRow<T> extends StatelessWidget {
  const _SwatchRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.colourFor,
    required this.labelFor,
    required this.onPick,
  });

  final String label;
  final List<T> values;
  final T selected;
  final Color Function(T) colourFor;
  final String Function(T) labelFor;
  final void Function(T) onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final value in values)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Semantics(
                    label: '$label ${labelFor(value)}',
                    selected: value == selected,
                    button: true,
                    child: GestureDetector(
                      onTap: () => onPick(value),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: colourFor(value),
                          borderRadius: BorderRadius.circular(AppTheme.radius),
                          border: Border.all(
                            color: Palette.ink,
                            width: value == selected ? 5 : 2,
                          ),
                          boxShadow: value == selected
                              ? AppTheme.blockShadow(dx: 3, dy: 3)
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
        fontSize: 12,
        color: Palette.inkSoft,
      ),
    );
  }
}
