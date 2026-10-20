import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/dialogue.dart';
import '../../engine/conversation_engine.dart';
import '../../services/progression_service.dart';
import '../../services/service_locator.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/building_route.dart' show npcHeroTag;
import '../../widgets/dotted_surface.dart';
import '../../widgets/mic_button.dart';
import '../../widgets/teaching_cues.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';
import 'chat_log.dart';
import 'conversation_result_sheet.dart';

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

/// The focused talking screen.
///
/// Chrome is deliberately thin: a back button, a replay button, and the mic.
/// Captions and English clues only appear if the learner switched them on in
/// settings — by default this screen is a face, a voice and a microphone.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.conversationId,
    this.stationId,
    this.onFinished,
  });

  final String conversationId;

  /// Null for the intro conversation, which isn't attached to a map station.
  final String? stationId;

  /// When set, the screen reports its outcome here instead of popping. Used by
  /// the onboarding flow, which hosts the intro conversation inline rather
  /// than pushing it onto a navigator.
  final void Function(ConversationOutcome)? onFinished;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  ConversationEngine? _engine;
  bool _resultShown = false;
  String? _loadError;

  /// The chat log starts closed: this is an audio-first app, and a wall of
  /// text on screen invites reading instead of listening. The learner opens it
  /// when they want it.
  bool _logOpen = false;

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
      setState(() => _loadError =
          'Conversation "${widget.conversationId}" is missing from content.');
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

  void _onEngineChanged() {
    if (!mounted) return;
    setState(() {});
    final engine = _engine;
    if (engine != null && engine.isFinished && !_resultShown) {
      _resultShown = true;
      _finish(engine);
    }
  }

  Future<void> _finish(ConversationEngine engine) async {
    final session = context.read<Session>();

    // Keep what was actually said, so it can be read back from the station
    // sheet later.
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
      // The intro conversation is recorded under its own id so badges can
      // reference it exactly like any station.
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
    final typed = await showTypeAnswerSheet(context);
    if (typed != null && typed.trim().isNotEmpty) {
      await engine.submitUtterance(typed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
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

    if (engine == null) {
      return const Scaffold(
        backgroundColor: Palette.gray,
        body: Center(child: CircularProgressIndicator(color: Palette.ink)),
      );
    }

    final lastAvatarLine = engine.transcript.lastWhere(
      (e) => !e.isUser,
      orElse: () => const TranscriptEntry(
        speakerName: '',
        text: '',
        isUser: false,
      ),
    );
    final lastUserLine = engine.transcript.where((e) => e.isUser).isEmpty
        ? null
        : engine.transcript.lastWhere((e) => e.isUser);

    final speaker = engine.currentNode == null
        ? engine.primarySpeaker
        : engine.speakerFor(engine.currentNode!.line.speakerId);

    final services = context.read<Services>();

    return DottedScaffold(
      body: Stack(
        children: [
          SafeArea(
        child: Column(
          children: [
            _TopBar(
              // The intro conversation is hosted inline with nothing to go
              // back to, so it has no exit.
              onBack: widget.onFinished != null
                  ? null
                  : () => Navigator.of(context).maybePop(),
              onReplay: engine.phase == EnginePhase.avatarSpeaking
                  ? null
                  : engine.replayCurrentLine,
            ),
            // The avatar takes whatever height is left over, rather than a
            // fixed block: with subtitles and clues both on, a short screen
            // would otherwise overflow.
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stageHeight =
                      (constraints.maxHeight * 0.62).clamp(120.0, 260.0);
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _AvatarStage(
                            height: stageHeight,
                            spriteKey: speaker?.sprite ?? 'civilian',
                            assetKey: speaker?.assetKey,
                            heroTag: speaker == null ? null : npcHeroTag(speaker.id),
                            speakerName: speaker?.name ?? '',
                            cues: lastAvatarLine.cues,
                            speaking: engine.phase == EnginePhase.avatarSpeaking,
                          ),
                          const SizedBox(height: 18),
                          // Only the current line here; the full history lives
                          // in the chat log behind the speech-bubble button.
                          if (session.settings.showSubtitles &&
                              !_logOpen &&
                              lastAvatarLine.text.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 22),
                              child: VoxelPanel(
                                color: lastAvatarLine.isCorrection
                                    ? Palette.lemon
                                    : Palette.white,
                                child: Column(
                                  children: [
                                    HighlightedCaption(
                                      text: lastAvatarLine.text,
                                      highlight: lastAvatarLine.highlightWord,
                                    ),
                                    if (session.settings.showMotherTongueClues &&
                                        lastAvatarLine.english != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        lastAvatarLine.english!,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontStyle: FontStyle.italic,
                                          color: Palette.inkSoft,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            _UserArea(
              engine: engine,
              lastUserLine: lastUserLine,
              showSubtitles: session.settings.showSubtitles,
              onType: _typeAnswer,
              layout: layout,
            ),
          ],
        ),
          ),

          // The log slides up over the lower half, leaving the avatar visible
          // so the learner never loses who they're talking to.
          if (_logOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: layout.size.height * 0.55,
              child: SafeArea(
                top: false,
                child: Container(
                  margin: EdgeInsets.fromLTRB(10, 0, 10, layout.s(78)),
                  decoration: BoxDecoration(
                    color: Palette.cream,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    border: Border.all(color: Palette.ink, width: AppTheme.outline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ChatLog(
                    entries: engine.transcript,
                    showEnglishGloss: session.settings.showMotherTongueClues,
                    translate: (word) =>
                        services.content.translate(session.language, word),
                  ),
                ),
              ),
            ),

          Positioned(
            right: layout.s(16),
            bottom: layout.s(16),
            child: SafeArea(
              top: false,
              child: ChatLogToggle(
                open: _logOpen,
                size: layout.s(56),
                onPressed: () => setState(() => _logOpen = !_logOpen),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack, required this.onReplay});

  final VoidCallback? onBack;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.close_rounded, color: Palette.ink),
              tooltip: 'Leave conversation',
            ),
          const Spacer(),
          IconButton(
            onPressed: onReplay,
            icon: const Icon(Icons.replay_rounded, color: Palette.ink),
            tooltip: 'Say that again',
          ),
        ],
      ),
    );
  }
}

TeachingCue? _firstCue(List<TeachingCue> cues, CueType type) {
  for (final cue in cues) {
    if (cue.type == type) return cue;
  }
  return null;
}

/// The avatar plus any visual teaching cue floating around them.
class _AvatarStage extends StatelessWidget {
  const _AvatarStage({
    required this.height,
    required this.spriteKey,
    required this.assetKey,
    required this.speakerName,
    required this.cues,
    required this.speaking,
    this.heroTag,
  });

  final double height;
  final String spriteKey;
  final String? assetKey;
  final String speakerName;
  final List<TeachingCue> cues;
  final bool speaking;

  /// Links this sprite to the same person's sprite in the city, so entering
  /// a station flies them from the street onto the stage. Null when there is
  /// no route transition to fly across (the inline intro).
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final nameBadge = _firstCue(cues, CueType.nameBadge);
    final iconCue = _firstCue(cues, CueType.icon);

    Widget sprite = VoxelSprite(
      spriteKey: spriteKey,
      assetKey: assetKey,
      height: height * 0.81,
    );
    if (heroTag != null) sprite = Hero(tag: heroTag!, child: sprite);

    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // A subtle bob while talking, so a static sprite feels alive.
          TweenAnimationBuilder<double>(
            key: ValueKey(speaking),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 400),
            builder: (context, t, child) => Transform.translate(
              offset: Offset(0, speaking ? -3 * t : 0),
              child: child,
            ),
            child: sprite,
          ),
          if (nameBadge != null)
            Positioned(
              top: 0,
              child: NameBadge(name: nameBadge.badgeText ?? speakerName),
            ),
          if (iconCue?.icon != null)
            Positioned(
              // Placed off the stage's own height so the cue keeps its
              // position relative to the avatar on any screen.
              right: height * 0.09,
              top: height * 0.16,
              child: CueIconBubble(iconKey: iconCue!.icon!),
            ),
        ],
      ),
    );
  }
}

/// Everything below the avatar: what the learner said, and the mic.
class _UserArea extends StatelessWidget {
  const _UserArea({
    required this.engine,
    required this.lastUserLine,
    required this.showSubtitles,
    required this.onType,
    required this.layout,
  });

  final ConversationEngine engine;
  final TranscriptEntry? lastUserLine;
  final bool showSubtitles;
  final VoidCallback onType;
  final Layout layout;

  MicState get _micState {
    if (!engine.micAvailable) return MicState.disabled;
    switch (engine.phase) {
      case EnginePhase.listening:
        return MicState.listening;
      case EnginePhase.awaitingUser:
        return MicState.idle;
      case EnginePhase.avatarSpeaking:
      case EnginePhase.thinking:
      case EnginePhase.idle:
      case EnginePhase.finished:
        return MicState.busy;
    }
  }

  String get _hint {
    if (!engine.micAvailable) return 'Microphone unavailable — tap to type';
    switch (engine.phase) {
      case EnginePhase.listening:
        return 'Listening...';
      case EnginePhase.awaitingUser:
        return 'Your turn';
      case EnginePhase.avatarSpeaking:
        return '';
      case EnginePhase.thinking:
        return '...';
      case EnginePhase.idle:
      case EnginePhase.finished:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = engine.partialTranscript;
    final shown = live.isNotEmpty ? live : (lastUserLine?.text ?? '');

    return Padding(
      padding: EdgeInsets.fromLTRB(layout.s(20), 0, layout.s(20), layout.s(12)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The learner's own words, echoed back with their slip glowing.
          SizedBox(
            height: layout.s(54),
            child: (showSubtitles || live.isNotEmpty) && shown.isNotEmpty
                ? Center(
                    child: HighlightedCaption(
                      text: shown,
                      highlight: live.isEmpty ? lastUserLine?.highlightWord : null,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Palette.inkSoft,
                      ),
                    ),
                  )
                : null,
          ),
          Text(
            _hint,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Palette.inkSoft,
              letterSpacing: 0.4,
            ),
          ),
          MicButton(
            size: layout.s(96),
            state: _micState,
            onTap: () {
              if (!engine.micAvailable) {
                onType();
              } else if (engine.phase == EnginePhase.listening) {
                engine.stopListening();
              } else if (engine.phase == EnginePhase.awaitingUser) {
                engine.beginListening();
              }
            },
          ),
          TextButton.icon(
            onPressed: engine.phase == EnginePhase.awaitingUser ||
                    engine.phase == EnginePhase.listening
                ? onType
                : null,
            icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
            label: const Text('Type instead'),
            style: TextButton.styleFrom(foregroundColor: Palette.inkSoft),
          ),
        ],
      ),
    );
  }
}
