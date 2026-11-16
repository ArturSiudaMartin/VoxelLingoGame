import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/avatar.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_ui.dart';

/// Build-your-character step.
///
/// Every choice repaints the same sprite from parts, so the preview is the
/// real thing — what you see here is exactly what walks down the street.
/// The preview stands on a little spotlight; the choices sit together on one
/// card, so nothing floats loose over the map behind.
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

  void _set(AvatarConfig config) {
    HapticFeedback.selectionClick();
    setState(() => _config = config);
  }

  @override
  Widget build(BuildContext context) {
    final layout = Layout.of(context);
    final wide = Breakpoints.isSpacious(context);

    final preview = _Spotlight(
      child: AvatarSprite(
        config: _config,
        height: wide ? 300 : layout.heightFraction(0.24, min: 120, max: 230),
        nameTag: widget.playerName,
      ),
    );

    final choices = VoxelPanel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      radius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Group(
            label: 'Body',
            child: Row(
              children: [
                for (final g in AvatarGender.values)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: g == AvatarGender.values.last ? 0 : 8),
                      child: _Chip(
                        label: g.label,
                        selected: g == _config.gender,
                        onTap: () => _set(_config.copyWith(gender: g)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _Group(
            label: 'Hair',
            child: _Swatches<HairColour>(
              values: HairColour.values,
              selected: _config.hair,
              colourFor: (h) => h.colour,
              labelFor: (h) => 'Hair ${h.label}',
              onPick: (h) => _set(_config.copyWith(hair: h)),
            ),
          ),
          _Group(
            label: 'Top',
            child: _Swatches<ClothColour>(
              values: ClothColour.values,
              selected: _config.shirt,
              colourFor: (c) => c.colour,
              labelFor: (c) => 'Top ${c.label}',
              onPick: (c) => _set(_config.copyWith(shirt: c)),
            ),
          ),
          _Group(
            label: 'Trousers',
            child: _Swatches<ClothColour>(
              values: ClothColour.values,
              selected: _config.trousers,
              colourFor: (c) => c.colour,
              labelFor: (c) => 'Trousers ${c.label}',
              onPick: (c) => _set(_config.copyWith(trousers: c)),
            ),
          ),
          _Group(
            label: 'Shoes',
            child: _Swatches<ClothColour>(
              values: ClothColour.values,
              selected: _config.shoes,
              colourFor: (c) => c.colour,
              labelFor: (c) => 'Shoes ${c.label}',
              onPick: (c) => _set(_config.copyWith(shoes: c)),
            ),
          ),
        ],
      ),
    );

    final cta = VoxelButton(
      label: "That's me",
      materialIcon: Icons.check_rounded,
      onPressed: () => widget.onDone(_config),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [const _Title(), const SizedBox(height: 24), preview],
                    ),
                  ),
                  SizedBox(
                    width: 460,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(children: [choices, const SizedBox(height: 16), cta]),
                      ),
                    ),
                  ),
                ],
              )
            : ReadableWidth(
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: layout.s(10)),
                      child: const _Title(),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        children: [Center(child: preview), const SizedBox(height: 14), choices],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: cta,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Text('Make your character', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        SizedBox(height: 2),
        Text(
          'This is who people will meet on the street.',
          style: TextStyle(color: Palette.inkSoft, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// A soft disc of light for the character to stand on.
class _Spotlight extends StatelessWidget {
  const _Spotlight({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Positioned(
          bottom: 0,
          child: Container(
            width: 190,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              gradient: RadialGradient(
                colors: [Palette.lemon.withValues(alpha: 0.75), Palette.lemon.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [SectionLabel(label), const SizedBox(height: 8), child],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? Palette.lemon : Palette.grayLit,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? Palette.lemonShade : Palette.line, width: 1.5),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
      ),
    );
  }
}

/// Round colour swatches that wrap on narrow screens instead of overflowing.
class _Swatches<T> extends StatelessWidget {
  const _Swatches({
    required this.values,
    required this.selected,
    required this.colourFor,
    required this.labelFor,
    required this.onPick,
  });

  final List<T> values;
  final T selected;
  final Color Function(T) colourFor;
  final String Function(T) labelFor;
  final void Function(T) onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        for (final value in values)
          Semantics(
            label: labelFor(value),
            selected: value == selected,
            button: true,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => onPick(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                padding: EdgeInsets.all(value == selected ? 4 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Palette.white,
                  border: Border.all(
                    color: value == selected ? Palette.lemonShade : Palette.line,
                    width: value == selected ? 2.5 : 1.5,
                  ),
                  boxShadow: value == selected ? AppTheme.softShadow(lift: 0.5) : null,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colourFor(value),
                    border: Border.all(color: Palette.ink.withValues(alpha: 0.08)),
                  ),
                  child: value == selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: colourFor(value).computeLuminance() > 0.5 ? Palette.ink : Palette.white,
                        )
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
