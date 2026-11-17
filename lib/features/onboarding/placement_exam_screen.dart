import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/dialogue.dart';
import '../../data/models/exam.dart';
import '../../services/placement_scorer.dart';
import '../../services/service_locator.dart';
import '../../services/speech/speech_provider.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/mic_button.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';

/// Mixed-format placement test: written multiple choice, listening
/// comprehension, and spoken response — the last judged by the same local
/// fuzzy matcher the conversations use, so a learner is measured the same way
/// they'll be assessed in play.
///
/// The screen only collects answers. Turning them into a level is
/// [PlacementScorer]'s job, band by band against the course content.
class PlacementExamScreen extends StatefulWidget {
  const PlacementExamScreen({super.key, required this.onFinished});

  final void Function(PlacementOutcome) onFinished;

  @override
  State<PlacementExamScreen> createState() => _PlacementExamScreenState();
}

class _PlacementExamScreenState extends State<PlacementExamScreen> {
  int _index = 0;
  final List<PlacementAnswer> _answers = [];
  bool _listening = false;
  bool _busy = false;
  String _spokenSoFar = '';
  int? _chosenOption;

  late final ExamBank _bank;
  late final Services _services;
  late final Session _session;

  @override
  void initState() {
    super.initState();
    _services = context.read<Services>();
    _session = context.read<Session>();
    _bank = _services.content.exam(_session.language);
    WidgetsBinding.instance.addPostFrameCallback((_) => _playPromptIfNeeded());
  }

  ExamQuestion get _question => _bank.questions[_index];

  Future<void> _playPromptIfNeeded() async {
    final audio = _question.audioText;
    if (audio == null || audio.isEmpty) return;
    if (_question.type == ExamQuestionType.spoken) return;
    await _speak(audio);
  }

  Future<void> _speak(String text) async {
    setState(() => _busy = true);
    await _services.tts.speak(
      SpeechRequest(
        text: text,
        languageTag: _session.language.bcp47,
        characterId: 'examiner',
        rateScale: _session.settings.speechPace,
      ),
    );
    if (mounted) setState(() => _busy = false);
  }

  void _answerMultipleChoice(int option) {
    setState(() => _chosenOption = option);
    final correct = option == _question.correctIndex;
    _advance(correct ? 1 : 0);
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _services.stt.stop();
      setState(() => _listening = false);
      _gradeSpoken(_spokenSoFar);
      return;
    }

    final available = await _services.stt.init();
    if (!available) {
      if (!mounted) return;
      final typed = await showTypeAnswerSheet(context);
      if (typed != null) _gradeSpoken(typed);
      return;
    }

    setState(() {
      _listening = true;
      _spokenSoFar = '';
    });

    await _services.stt.listen(
      languageTag: _session.language.bcp47,
      onResult: (result) {
        if (!mounted) return;
        setState(() => _spokenSoFar = result.transcript);
        if (result.isFinal) {
          setState(() => _listening = false);
          _gradeSpoken(result.transcript);
        }
      },
    );
  }

  /// Reuses the conversation judge so spoken grading is consistent with play.
  void _gradeSpoken(String said) {
    if (said.trim().isEmpty) {
      _advance(0);
      return;
    }
    final result = _services.judge.judge(
      transcript: said,
      options: [
        ExpectedResponse(
          id: _question.id,
          accept: _question.accept,
          requireAny: _question.requireAny,
          nextNodeId: '_',
        ),
      ],
    );
    _advance(PlacementScorer.creditFor(result));
  }

  /// Records [credit] (0..1) for the current question and moves on.
  Future<void> _advance(double credit) async {
    _answers.add(PlacementAnswer(question: _question, credit: credit));

    // Short beat so a tapped option visibly registers before moving on.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;

    if (_index + 1 >= _bank.questions.length) {
      _finish();
      return;
    }

    setState(() {
      _index++;
      _chosenOption = null;
      _spokenSoFar = '';
    });
    await _playPromptIfNeeded();
  }

  /// Also reached by "Finish early": whatever wasn't answered scores
  /// nothing, which is what a learner who bails on the harder items
  /// deserves to be placed on.
  void _finish() {
    final outcome = const PlacementScorer().score(
      bank: _bank,
      answers: _answers,
      courseCeiling: _services.content.courseCeiling(_session.language),
    );
    widget.onFinished(outcome);
  }

  @override
  void dispose() {
    _services.stt.cancel();
    _services.tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final question = _question;
    final progress = (_index + 1) / _bank.questions.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ReadableWidth(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    // Flexible: with a large system font this and the button
                    // beside it can't both have their natural width.
                    Flexible(
                      child: Text(
                        'Question ${_index + 1} of ${_bank.questions.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: const Text(
                        'Finish early',
                        style: TextStyle(
                          color: Palette.inkSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: Palette.white,
                    color: Palette.lemon,
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _QuestionPrompt(
                          question: question,
                          busy: _busy,
                          onReplay: question.audioText == null
                              ? null
                              : () => _speak(question.audioText!),
                        ),
                        const SizedBox(height: 24),
                        if (question.type == ExamQuestionType.spoken)
                          _SpokenAnswer(
                            listening: _listening,
                            transcript: _spokenSoFar,
                            onTap: _toggleMic,
                            onType: () async {
                              final typed = await showTypeAnswerSheet(context);
                              if (typed != null) _gradeSpoken(typed);
                            },
                          )
                        else
                          ...List.generate(question.options.length, (i) {
                            final chosen = _chosenOption == i;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: VoxelButton(
                                label: question.options[i],
                                color: chosen ? Palette.lemon : Palette.white,
                                onPressed: _chosenOption == null
                                    ? () => _answerMultipleChoice(i)
                                    : null,
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionPrompt extends StatelessWidget {
  const _QuestionPrompt({
    required this.question,
    required this.busy,
    required this.onReplay,
  });

  final ExamQuestion question;
  final bool busy;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    return VoxelPanel(
      child: Column(
        children: [
          if (question.icon != null) ...[
            VoxelIcon(iconKey: question.icon!, size: 56),
            const SizedBox(height: 12),
          ],
          if (question.type == ExamQuestionType.listening) ...[
            const Text(
              'Listen',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            VoxelButton(
              label: busy ? 'Playing...' : 'Play again',
              materialIcon: Icons.volume_up_rounded,
              expand: false,
              compact: true,
              onPressed: busy ? null : onReplay,
            ),
          ],
          if (question.prompt != null) ...[
            const SizedBox(height: 12),
            Text(
              question.prompt!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
          ],
          if (question.promptEnglish != null) ...[
            const SizedBox(height: 6),
            Text(
              question.promptEnglish!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Palette.inkSoft,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SpokenAnswer extends StatelessWidget {
  const _SpokenAnswer({
    required this.listening,
    required this.transcript,
    required this.onTap,
    required this.onType,
  });

  final bool listening;
  final String transcript;
  final VoidCallback onTap;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: Center(
            child: Text(
              transcript,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Palette.inkSoft,
              ),
            ),
          ),
        ),
        MicButton(
          state: listening ? MicState.listening : MicState.idle,
          onTap: onTap,
        ),
        TextButton.icon(
          onPressed: onType,
          icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
          label: const Text('Type instead'),
          style: TextButton.styleFrom(foregroundColor: Palette.inkSoft),
        ),
      ],
    );
  }
}
