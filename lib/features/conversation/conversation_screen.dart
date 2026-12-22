import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/models/world.dart';
import '../../engine/conversation_engine.dart';
import '../../services/progression_service.dart';
import '../../services/service_locator.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/backgrounds/scene_backdrop.dart';
import '../../widgets/mic_button.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_ui.dart';
import 'chat_log.dart';
import 'conversation_result_sheet.dart';
import 'mission_card.dart';
import 'conversation_stage.dart';
import 'dialogue_box.dart';
import 'learner_controls.dart';

class ConversationOutcome {
  const ConversationOutcome({
    required this.accuracy,
    required this.turns,
    required this.reward,
  });

  final double accuracy;
  final int turns;
  final ProgressionReward reward;
}

/// Talking to someone.
///
/// Laid out like a scene from an adventure game rather than a form: you're
/// standing in the place where they are, they fill the middle of the screen,
/// what they say arrives in a dialogue box under them, and your controls sit
/// at your thumb. Text stays opt-in — with subtitles off the box shows their
/// voice as a moving wave and you can peek at a single line if you're stuck.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.conversationId,
    this.stationId,
    this.onFinished,
  });

  final String conversationId;

  /// Null for the intro conversation, which isn't attached to a street stop.
  final String? stationId;

  /// When set, the screen reports its outcome here instead of popping. Used by
  /// the onboarding flow, which hosts the intro conversation inline.
  final void Function(ConversationOutcome)? onFinished;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  ConversationEngine? _engine;
  bool _resultShown = false;
  String? _loadError;

  /// Whether the suggestion card is open.
  bool _hintOpen = false;

  /// Transcript length at which the learner peeked at the text, so "show
  /// text" covers one line and then quietly closes again.
  int? _peekedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    final session = context.read<Session>();
    final services = context.read<Services>();
    final conversation = services.content.conversation(
      session.language,
      widget.conversationId,
    );

    if (conversation == null) {
      setState(
        () => _loadError =
            'Conversation "${widget.conversationId}" is missing from content.',
      );
      return;
    }

    final engine = ConversationEngine(
      conversation: conversation,
      world: session.world,
      level: session.level,
      settings: session.settings,
      languageTag: session.language.bcp47,
      tts: services.tts,
      stt: services.stt,
      judge: services.judge,
    )..addListener(_onEngineChanged);

    setState(() => _engine = engine);
    await engine.start();
  }

  EnginePhase? _lastPhase;

  void _onEngineChanged() {
    if (!mounted) return;
    final engine = _engine!;
    // A small tick when it becomes your turn: you can look away while they
    // talk and still know when to answer.
    if (engine.phase == EnginePhase.awaitingUser &&
        _lastPhase == EnginePhase.avatarSpeaking) {
      HapticFeedback.lightImpact();
    }
    if (engine.phase == EnginePhase.avatarSpeaking &&
        _lastPhase != EnginePhase.avatarSpeaking) {
      _hintOpen = false;
    }
    _lastPhase = engine.phase;
    setState(() {});
    if (engine.isFinished && !_resultShown) {
      _resultShown = true;
      _finish(engine);
    }
  }

  Future<void> _finish(ConversationEngine engine) async {
    final session = context.read<Session>();

    final history = session.services.history;
    final profile = session.profile;
    if (history != null && profile != null) {
      await history.save(
        userId: profile.id,
        stationId: widget.stationId ?? widget.conversationId,
        entries: engine.transcript,
        accuracy: engine.accuracy,
      );
    }

    final reward = await session.completeStation(
      stationId: widget.stationId ?? widget.conversationId,
      accuracy: engine.accuracy,
      turnsTaken: engine.turnsTaken,
      awardedCosmeticId: engine.awardedCosmeticId,
    );

    if (!mounted) return;
    await showConversationResult(
      context,
      accuracy: engine.accuracy,
      reward: reward,
      speakerName: engine.primarySpeaker?.name,
      hintsUsed: engine.hintsUsed,
    );
    if (!mounted) return;
    final outcome = ConversationOutcome(
      accuracy: engine.accuracy,
      turns: engine.turnsTaken,
      reward: reward,
    );
    final report = widget.onFinished;
    if (report != null) {
      report(outcome);
    } else {
      Navigator.of(context).pop(outcome);
    }
  }

  @override
  void dispose() {
    _engine?.removeListener(_onEngineChanged);
    _engine?.dispose();
    super.dispose();
  }

  Future<void> _typeAnswer() async {
    final engine = _engine;
    if (engine == null) return;
    final typed = await showTypeAnswerSheet(
      context,
      suggestion: _hintOpen ? engine.suggestion : null,
    );
    if (typed != null && typed.trim().isNotEmpty) {
      await engine.submitUtterance(typed);
    }
  }

  void _openLog(ConversationEngine engine, Session session, Services services) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Palette.ink.withValues(alpha: 0.25),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, controller) => Container(
          decoration: BoxDecoration(
            color: Palette.cream,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: AppTheme.softShadow(lift: 1.4),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Palette.grayShade,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Row(
                  children: [
                    Icon(Icons.forum_rounded, color: Palette.inkSoft, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'So far',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tap a word to translate it',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Palette.inkSoft,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ChatLog(
                  entries: engine.transcript,
                  scrollController: controller,
                  showEnglishGloss: session.settings.showMotherTongueClues,
                  translate: (word) =>
                      services.content.translate(session.language, word),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final services = context.read<Services>();
    final layout = Layout.of(context);
    final engine = _engine;

    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Conversation')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_loadError!, textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final station = widget.stationId == null
        ? null
        : session.world.station(widget.stationId!);
    final city = _cityOf(session.world, widget.stationId);
    final backdrop = SceneBackdrop(
      landmark: station?.landmark?.sprite,
      prop: station?.landmark == null
          ? (station?.prop ?? (station == null ? 'fountain' : null))
          : null,
      theme: city?.theme ?? 'plaza',
    );

    if (engine == null) {
      return Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: backdrop),
            const Center(child: CircularProgressIndicator()),
          ],
        ),
      );
    }

    final lastAvatarLine = engine.transcript.lastWhere(
      (e) => !e.isUser,
      orElse: () =>
          const TranscriptEntry(speakerName: '', text: '', isUser: false),
    );
    final lastUserLine = engine.transcript.lastWhere(
      (e) => e.isUser,
      orElse: () =>
          const TranscriptEntry(speakerName: '', text: '', isUser: true),
    );
    final speaker = engine.currentNode == null
        ? engine.primarySpeaker
        : engine.speakerFor(engine.currentNode!.line.speakerId);
    final speaking = engine.phase == EnginePhase.avatarSpeaking;
    final showText =
        session.settings.showSubtitles || _peekedAt == engine.transcript.length;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: backdrop),
          SafeArea(
            child: ReadableWidth(
              maxWidth: 680,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      layout.s(14),
                      layout.s(8),
                      layout.s(14),
                      0,
                    ),
                    child: Row(
                      children: [
                        if (widget.onFinished == null)
                          RoundIconButton(
                            icon: Icons.close_rounded,
                            tooltip: 'Leave conversation',
                            onPressed: () => Navigator.of(context).maybePop(),
                          )
                        else
                          const SizedBox(width: 44),
                        const SizedBox(width: 10),
                        Expanded(
                          child: MissionCard(
                            title: engine.conversation.title,
                            place: station?.name,
                            planned: engine.plannedTurns,
                            answered: engine.turnsAnswered,
                          ),
                        ),
                        const SizedBox(width: 10),
                        RoundIconButton(
                          icon: Icons.replay_rounded,
                          tooltip: 'Say that again',
                          onPressed: speaking ? null : engine.replayCurrentLine,
                        ),
                      ],
                    ),
                  ),

                  // The person, standing in their place.
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => ConversationStage(
                        height: constraints.maxHeight,
                        speaker: speaker,
                        cues: lastAvatarLine.cues,
                        speaking: speaking,
                      ),
                    ),
                  ),

                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: layout.s(14)),
                    child: DialogueBox(
                      name: speaker?.name ?? lastAvatarLine.speakerName,
                      entry: lastAvatarLine,
                      speaking: speaking,
                      yourTurn: engine.phase == EnginePhase.awaitingUser,
                      listening: engine.phase == EnginePhase.listening,
                      showText: showText,
                      showEnglish: session.settings.showMotherTongueClues,
                      canPeek: !session.settings.showSubtitles,
                      onPeek: () =>
                          setState(() => _peekedAt = engine.transcript.length),
                    ),
                  ),

                  LearnerControls(
                    engine: engine,
                    layout: layout,
                    lastUserLine: lastUserLine.text.isEmpty
                        ? null
                        : lastUserLine,
                    hintOpen: _hintOpen,
                    onHint: () {
                      if (!_hintOpen) engine.noteHintShown();
                      setState(() => _hintOpen = !_hintOpen);
                    },
                    onType: _typeAnswer,
                    onLog: () => _openLog(engine, session, services),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static CityDef? _cityOf(WorldDef world, String? stationId) {
    if (stationId == null) return null;
    for (final city in world.cities) {
      if (city.stations.any((s) => s.id == stationId)) return city;
    }
    return null;
  }
}
