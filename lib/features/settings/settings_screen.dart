import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/user_profile.dart';
import '../../data/models/world.dart';
import '../../services/speech/speech_provider.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_ui.dart';
import 'online_panel.dart';
import 'update_panel.dart';

/// Text support is off by default and lives entirely here — the app is
/// audio-first, and written help is a choice, not a default.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// The slider's value while it's being dragged. Saved once on release —
  /// writing the profile to the database on every drag tick was dozens of
  /// writes per gesture.
  double? _draftPace;
  bool _sampling = false;

  Future<void> _sample(Session session, double pace) async {
    if (_sampling) return;
    setState(() => _sampling = true);
    try {
      await session.services.tts.speak(
        SpeechRequest(
          text: session.world.sampleLine,
          languageTag: session.language.bcp47,
          voice:
              session.world.npc(session.world.greeterId)?.voice ??
              const VoiceProfile(pitch: 1.2),
          characterId: session.world.greeterId,
          rateScale: pace,
        ),
      );
    } finally {
      if (mounted) setState(() => _sampling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final settings = session.settings;
    final pace = _draftPace ?? settings.speechPace;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ReadableWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const _Heading('Voices'),
              VoxelPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Speaking speed',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        Text(
                          _speedLabel(pace),
                          style: const TextStyle(
                            color: Palette.inkSoft,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: pace.clamp(
                        AppSettings.minPace,
                        AppSettings.maxPace,
                      ),
                      min: AppSettings.minPace,
                      max: AppSettings.maxPace,
                      divisions: 8,
                      label: '${(pace * 100).round()}%',
                      onChanged: (v) => setState(() => _draftPace = v),
                      onChangeEnd: (v) async {
                        await session.updateSettings(
                          (s) => s.copyWith(speechPace: v),
                        );
                        if (mounted) setState(() => _draftPace = null);
                      },
                    ),
                    VoxelButton(
                      label: _sampling ? 'Speaking…' : 'Hear a sample',
                      materialIcon: Icons.volume_up_rounded,
                      color: Palette.lemonLit,
                      compact: true,
                      onPressed: _sampling
                          ? null
                          : () => _sample(session, pace),
                    ),
                  ],
                ),
              ),
              const _Heading('Text help'),
              VoxelPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _ToggleRow(
                      title: 'Subtitles',
                      subtitle:
                          'Show what people say, in the language you are learning',
                      value: settings.showSubtitles,
                      onChanged: (v) => session.updateSettings(
                        (s) => s.copyWith(showSubtitles: v),
                      ),
                    ),
                    const Divider(height: 1),
                    _ToggleRow(
                      title: 'English clues',
                      subtitle: 'Add an English line under the subtitles',
                      value: settings.showMotherTongueClues,
                      // Pointless without subtitles to sit under.
                      enabled: settings.showSubtitles,
                      onChanged: (v) => session.updateSettings(
                        (s) => s.copyWith(showMotherTongueClues: v),
                      ),
                    ),
                  ],
                ),
              ),
              const _Heading('Talking'),
              VoxelPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: _ToggleRow(
                  title: 'Open the mic automatically',
                  subtitle: 'Start listening as soon as the other person stops',
                  value: settings.autoListen,
                  onChanged: (v) =>
                      session.updateSettings((s) => s.copyWith(autoListen: v)),
                ),
              ),
              const _Heading('Language'),
              VoxelPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Switching keeps your account but starts a separate world.',
                      style: TextStyle(color: Palette.inkSoft, fontSize: 13.5),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final language in LearningLanguage.values)
                          VoxelButton(
                            label: language.isAvailable
                                ? language.englishName
                                : '${language.englishName} · Coming soon',
                            expand: false,
                            compact: true,
                            color: session.language == language
                                ? Palette.lemon
                                : Palette.grayLit,
                            onPressed:
                                session.language == language ||
                                    !language.isAvailable
                                ? null
                                : () => _switchLanguage(context, language),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (session.services.cloud != null) ...[
                const _Heading('Your progress'),
                const OnlinePanel(),
              ],
              if (session.services.updater case final updater?) ...[
                const _Heading('App updates'),
                UpdatePanel(updater: updater),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _speedLabel(double pace) {
    if (pace < 0.85) return 'Slow and clear';
    if (pace < 0.95) return 'Relaxed';
    if (pace < 1.05) return 'Natural';
    return 'Quick';
  }

  Future<void> _switchLanguage(
    BuildContext context,
    LearningLanguage language,
  ) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await session.switchLanguage(language);
      // A language studied for the first time starts with its own
      // placement check; the root router shows it once Settings is gone.
      if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
    } catch (_) {
      // Content that fails to load leaves the learner where they were.
      messenger.showSnackBar(
        SnackBar(content: Text('${language.englishName} is coming soon.')),
      );
    }
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
      child: SectionLabel(text),
    );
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
      child: MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Palette.inkSoft,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(value: value, onChanged: enabled ? onChanged : null),
            ],
          ),
        ),
      ),
    );
  }
}
