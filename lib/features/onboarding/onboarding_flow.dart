import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';
import '../../services/placement_scorer.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/backgrounds/country_backdrop.dart';
import '../../widgets/backgrounds/globe_background.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_flag.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';
import '../conversation/conversation_screen.dart';
import 'avatar_creator_screen.dart';
import 'placement_exam_screen.dart';

enum _Step { language, avatar, examOffer, exam, result, intro }

/// Language choice -> character -> placement check (or skip) -> the first
/// conversation.
///
/// Held in one widget because the steps share state and always run in order.
/// The flow ends by setting `placementTaken` and `introCompleted` on the
/// profile, at which point the root router sends the learner to the map.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late _Step _step;
  PlacementOutcome? _examResult;

  @override
  void initState() {
    super.initState();
    // Resume mid-onboarding if the app was closed partway.
    final profile = context.read<Session>().requireProfile;
    if (!profile.avatarChosen) {
      _step = _Step.language;
    } else {
      _step = profile.placementTaken ? _Step.intro : _Step.examOffer;
    }
  }

  Future<void> _chooseLanguage(LearningLanguage language) async {
    await context.read<Session>().updateProfile(
      (p) => p.copyWith(language: language),
    );
    if (mounted) setState(() => _step = _Step.avatar);
  }

  Future<void> _chooseAvatar(AvatarConfig config) async {
    await context.read<Session>().updateProfile(
      (p) => p.copyWith(avatar: config, avatarChosen: true),
    );
    if (mounted) setState(() => _step = _Step.examOffer);
  }

  Future<void> _skipExam() async {
    const level = ProficiencyLevel.beginner;
    await context.read<Session>().updateProfile(
      (p) => p.copyWith(
        level: level,
        placementTaken: true,
        settings: p.settings.copyWith(speechPace: level.defaultSpeechPace),
      ),
    );
    if (mounted) setState(() => _step = _Step.intro);
  }

  Future<void> _onExamFinished(PlacementOutcome result) async {
    // Level onto the profile, band breakdown into progress — one call so the
    // two can't disagree.
    await context.read<Session>().recordPlacement(result);
    if (!mounted) return;
    setState(() {
      _examResult = result;
      _step = _Step.result;
    });
  }

  Future<void> _afterResult() async {
    final level = context.read<Session>().level;
    // Beginner and A1 get walked through the basics; A2 and above go
    // straight to the map.
    if (level.isBeginnerPaced) {
      setState(() => _step = _Step.intro);
    } else {
      await _completeIntro();
    }
  }

  Future<void> _completeIntro() async {
    await context.read<Session>().updateProfile(
      (p) => p.copyWith(introCompleted: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();

    final Widget page = switch (_step) {
      // Before a language is picked there's no country to show, so the globe
      // stands in — and it doubles as the menu of what's available.
      _Step.language => GlobeBackground(
        child: _LanguageStep(onChoose: _chooseLanguage),
      ),
      // From here on the chosen country is the backdrop.
      _Step.avatar => CountryBackdrop(
        countryId: session.language.countryId,

        child: AvatarCreatorScreen(
          initial: session.avatar,
          playerName: session.requireProfile.displayName,
          onDone: _chooseAvatar,
        ),
      ),
      _Step.examOffer => CountryBackdrop(
        countryId: session.language.countryId,

        child: _ExamOfferStep(
          onTake: () => setState(() => _step = _Step.exam),
          onSkip: _skipExam,
        ),
      ),
      _Step.exam => CountryBackdrop(
        countryId: session.language.countryId,
        child: PlacementExamScreen(onFinished: _onExamFinished),
      ),
      _Step.result => CountryBackdrop(
        countryId: session.language.countryId,

        child: _ResultStep(result: _examResult!, onContinue: _afterResult),
      ),
      _Step.intro => _IntroStep(onCompleted: _completeIntro),
    };

    // Steps cross-fade rather than snapping.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      child: KeyedSubtree(key: ValueKey(_step), child: page),
    );
  }
}

class _LanguageStep extends StatelessWidget {
  const _LanguageStep({required this.onChoose});

  final void Function(LearningLanguage) onChoose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ReadableWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'What are you here to speak?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'You can add another language later.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Palette.inkSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                for (final language in LearningLanguage.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Opacity(
                      opacity: language.isAvailable ? 1 : 0.55,
                      child: VoxelPanel(
                        onTap: language.isAvailable
                            ? () => onChoose(language)
                            : null,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: LanguageFlagRow(
                          countryId: language.countryId,
                          languageName: language.englishName,
                          countryName: language.isAvailable
                              ? language.countryName
                              : '${language.countryName} · Coming soon',
                          enabled: language.isAvailable,
                        ),
                      ),
                    ),
                  ),
                // The globe fills the rest of the screen below.
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExamOfferStep extends StatelessWidget {
  const _ExamOfferStep({required this.onTake, required this.onSkip});

  final VoidCallback onTake;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ReadableWidth(
          child: LayoutBuilder(
            // On short phones the greeter shrinks and the page scrolls, so
            // both buttons always stay reachable.
            builder: (context, outer) {
              final panel = VoxelPanel(
                radius: 26,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Where should we start?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'A quick 5-minute check (listening, choosing and speaking) '
                      'finds the right pace for you. Or start from the very beginning.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Palette.inkSoft, height: 1.45),
                    ),
                    const SizedBox(height: 18),
                    VoxelButton(
                      label: 'Take the quick check',
                      materialIcon: Icons.timer_outlined,
                      onPressed: onTake,
                    ),
                    const SizedBox(height: 10),
                    VoxelButton(
                      label: "I'm a complete beginner",
                      color: Palette.grayLit,
                      onPressed: onSkip,
                    ),
                  ],
                ),
              );
              final sprite = session.world.greeterSprite;
              if (outer.maxHeight < 600) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: VoxelSprite(spriteKey: sprite, height: 110),
                      ),
                      const SizedBox(height: 12),
                      panel,
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) => Center(
                          child: VoxelSprite(
                            spriteKey: sprite,
                            height: (c.maxHeight * 0.85).clamp(100.0, 260.0),
                          ),
                        ),
                      ),
                    ),
                    panel,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ResultStep extends StatelessWidget {
  const _ResultStep({required this.result, required this.onContinue});

  final PlacementOutcome result;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final beginnerPaced = result.level.isBeginnerPaced;
    final bands = result.bands.keys.toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ReadableWidth(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: VoxelPanel(
                radius: 26,
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Palette.lemonLit,
                        shape: BoxShape.circle,
                      ),
                      child: const VoxelIcon(iconKey: 'star', size: 48),
                    ),
                    const SizedBox(height: 12),
                    const SectionLabel('Your starting level'),
                    Text(
                      result.level.label,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      result.level.cefrHint,
                      style: const TextStyle(color: Palette.inkSoft),
                    ),
                    if (bands.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      // One chip per band the check covered: the level above
                      // is the conclusion; this is the working.
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final band in bands)
                            _BandChip(
                              label: band.label,
                              passed: result.passed(band),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      beginnerPaced
                          ? "We'll start with the basics: hello, your name, your age. "
                                'No reading needed.'
                          : "You've got the basics. Conversations will move at a natural pace.",
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.45),
                    ),
                    const SizedBox(height: 20),
                    VoxelButton(
                      label: beginnerPaced
                          ? 'Meet your first person'
                          : 'Go to the map',
                      onPressed: onContinue,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BandChip extends StatelessWidget {
  const _BandChip({required this.label, required this.passed});

  final String label;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label ${passed ? 'passed' : 'not yet'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: passed ? Palette.lemonLit : Palette.grayLit,
          borderRadius: BorderRadius.circular(999),
          boxShadow: AppTheme.softShadow(lift: 0.3),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              passed
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: passed ? Palette.lemonShade : Palette.inkSoft,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hosts the opening conversation on the ordinary conversation engine —
/// the intro is a normal scripted chat, not a bespoke tutorial system.
///
/// Rendered inline rather than pushed, so there's nothing to back out to and
/// the flow can react directly when it finishes.
class _IntroStep extends StatelessWidget {
  const _IntroStep({required this.onCompleted});

  final Future<void> Function() onCompleted;

  @override
  Widget build(BuildContext context) {
    final introId = context.watch<Session>().world.introConversationId;
    return ConversationScreen(
      key: ValueKey(introId),
      conversationId: introId,
      onFinished: (_) => onCompleted(),
    );
  }
}
