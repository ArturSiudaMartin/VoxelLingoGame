import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/user_profile.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/dotted_surface.dart';
import '../../widgets/voxel_ui.dart';

/// Text support is off by default and lives entirely here — the brief wants an
/// audio-first app where written help is a deliberate choice, not a default.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final settings = session.settings;

    return DottedScaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            VoxelPanel(
              child: Column(
                children: [
                  _ToggleRow(
                    title: 'Subtitles',
                    subtitle: 'Show what is being said, in the target language',
                    value: settings.showSubtitles,
                    onChanged: (v) => session.updateSettings(
                      (s) => s.copyWith(showSubtitles: v),
                    ),
                  ),
                  const Divider(color: Palette.gray, thickness: 2, height: 24),
                  _ToggleRow(
                    title: 'English clues',
                    subtitle: 'Add an English hint under the subtitles',
                    value: settings.showMotherTongueClues,
                    // Pointless without subtitles to sit under.
                    enabled: settings.showSubtitles,
                    onChanged: (v) => session.updateSettings(
                      (s) => s.copyWith(showMotherTongueClues: v),
                    ),
                  ),
                  const Divider(color: Palette.gray, thickness: 2, height: 24),
                  _ToggleRow(
                    title: 'Open the mic automatically',
                    subtitle: 'Start listening as soon as the avatar stops',
                    value: settings.autoListen,
                    onChanged: (v) => session.updateSettings(
                      (s) => s.copyWith(autoListen: v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            VoxelPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Speaking speed',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  Text(
                    _speedLabel(settings.speechPace),
                    style: const TextStyle(color: Palette.inkSoft, fontSize: 13),
                  ),
                  Slider(
                    value: settings.speechPace,
                    min: AppSettings.minPace,
                    max: AppSettings.maxPace,
                    divisions: 8,
                    activeColor: Palette.ink,
                    inactiveColor: Palette.grayShade,
                    onChanged: (v) =>
                        session.updateSettings((s) => s.copyWith(speechPace: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            VoxelPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Language',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Switching keeps your account but starts a separate world.',
                    style: TextStyle(color: Palette.inkSoft, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final language in LearningLanguage.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: VoxelButton(
                            label: language.englishName,
                            expand: false,
                            compact: true,
                            color: session.language == language
                                ? Palette.lemon
                                : Palette.white,
                            onPressed: session.language == language
                                ? null
                                : () => _switchLanguage(context, language),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _speedLabel(double rate) {
    if (rate <= 0.33) return 'Very slow — every word separated';
    if (rate <= 0.45) return 'Slow — learner pace';
    if (rate <= 0.58) return 'Natural';
    return 'Fast';
  }

  Future<void> _switchLanguage(
    BuildContext context,
    LearningLanguage language,
  ) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await session.updateProfile((p) => p.copyWith(language: language));
    } catch (e) {
      // German content isn't authored yet; say so plainly rather than
      // leaving the user on a broken map.
      messenger.showSnackBar(
        SnackBar(
          content: Text('${language.englishName} content is not available yet.'),
        ),
      );
      await session.updateProfile(
        (p) => p.copyWith(language: LearningLanguage.spanish),
      );
    }
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Palette.inkSoft, fontSize: 13),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: enabled ? onChanged : null,
            activeThumbColor: Palette.lemon,
            activeTrackColor: Palette.ink,
          ),
        ],
      ),
    );
  }
}
