import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';
import '../../services/placement_scorer.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/backgrounds/country_backdrop.dart';
import '../../widgets/backgrounds/globe_background.dart';
import '../../widgets/readable_text.dart';
import '../../widgets/voxel_flag.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';
import '../conversation/conversation_screen.dart';
import 'avatar_creator_screen.dart';
import 'placement_exam_screen.dart';

enum _Step { language, avatar, examOffer, exam, result, intro }

/// Language choice -> placement exam (or skip) -> beginner intro conversation.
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
    await context.read<Session>().updateProfile((p) => p.copyWith(language: language));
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
            settings: p.settings.copyWith(speechRate: level.defaultSpeechRate),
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
    await context.read<Session>().updateProfile((p) => p.copyWith(introCompleted: true));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();

    switch (_step) {
      // Before a language is picked there's no country to show, so the globe
      // stands in — and it doubles as the menu of what's available.
      case _Step.language:
        return GlobeBackground(child: _LanguageStep(onChoose: _chooseLanguage));

      // From here on the chosen country is the backdrop.
      case _Step.avatar:
        return CountryBackdrop(
          child: AvatarCreatorScreen(
            initial: session.avatar,
            playerName: session.requireProfile.displayName,
            onDone: _chooseAvatar,
          ),
        );
      case _Step.examOffer:
        return CountryBackdrop(
          child: _ExamOfferStep(
            onTake: () => setState(() => _step = _Step.exam),
            onSkip: _skipExam,
          ),
        );
      case _Step.exam:
        return CountryBackdrop(
          child: PlacementExamScreen(onFinished: _onExamFinished),
        );
      case _Step.result:
        return CountryBackdrop(
          child: _ResultStep(result: _examResult!, onContinue: _afterResult),
        );
      case _Step.intro:
        return _IntroStep(onCompleted: _completeIntro);
    }
  }
}

class _LanguageStep extends StatelessWidget {
  const _LanguageStep({required this.onChoose});

  final void Function(LearningLanguage) onChoose;

  @override
  Widget build(BuildContext context) {
    // Transparent: the globe behind is the background.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              // Sits directly on the globe, which is dark in places and light
              // in others, so it carries its own halo rather than relying on
              // a single ink colour.
              const ReadableText(
                'What are you here to speak?',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              for (final language in LearningLanguage.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: VoxelPanel(
                    // Nearly opaque: the flag and the smaller country line
                    // need a steady surface, not the globe showing through.
                    color: readableSurface,
                    onTap: () => onChoose(language),
                    child: LanguageFlagRow(
                      countryId: language.countryId,
                      languageName: language.englishName,
                      countryName: language.countryName,
                    ),
                  ),
                ),
              const Spacer(),
            ],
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Center(child: VoxelSprite(spriteKey: 'greeter_sol', height: 150)),
              const SizedBox(height: 24),
              const ReadableText(
                'Where should we start?',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              const VoxelPanel(
                color: readableSurface,
                child: Text(
                  'A quick 5 minute check — listening, choosing and speaking. '
                  'Or skip it and start from the very beginning.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Palette.inkSoft, height: 1.4),
                ),
              ),
              const Spacer(),
              VoxelButton(label: 'Take the quick check', onPressed: onTake),
              const SizedBox(height: 12),
              VoxelButton(
                label: "I'm a complete beginner",
                color: Palette.white,
                onPressed: onSkip,
              ),
              const SizedBox(height: 20),
            ],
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              VoxelPanel(
                child: Column(
                  children: [
                    const VoxelIcon(iconKey: 'star', size: 54),
                    const SizedBox(height: 14),
                    Text(
                      result.level.label,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      result.level.cefrHint,
                      style: const TextStyle(color: Palette.inkSoft),
                    ),
                    if (bands.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      // One chip per band the check covered: what was
                      // passed, what wasn't. The level above is the
                      // conclusion; this is the working.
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
                          ? "We'll start with the basics — hello, your name, "
                              'your age. No reading needed.'
                          : "You've got the basics. Conversations will move at "
                              'a normal pace.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.4),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              VoxelButton(
                label: beginnerPaced ? 'Meet your first avatar' : 'Go to the map',
                onPressed: onContinue,
              ),
              const SizedBox(height: 20),
            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: passed ? Palette.lemon : Palette.grayShade,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Palette.ink, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              passed ? Icons.check_rounded : Icons.remove_rounded,
              size: 16,
              color: Palette.ink,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hosts the opening conversation. It runs on the ordinary conversation
/// engine — the brief is explicit that the intro is a normal scripted chat,
/// not a bespoke tutorial system.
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
