import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/models/dialogue.dart';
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
                          child: _MissionCard(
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
                      builder: (context, constraints) => _Stage(
                        height: constraints.maxHeight,
                        speaker: speaker,
                        cues: lastAvatarLine.cues,
                        speaking: speaking,
                      ),
                    ),
                  ),

                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: layout.s(14)),
                    child: _DialogueBox(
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

                  _YouArea(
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

/// What you're here to do, and how far through it you are — the quest
/// tracker from an adventure game, in one line.
class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.title,
    required this.place,
    required this.planned,
    required this.answered,
  });

  final String title;
  final String? place;
  final int planned;
  final int answered;

  @override
  Widget build(BuildContext context) {
    final dots = planned.clamp(1, 8);
    final filled = (answered / planned * dots).round().clamp(0, dots);
    return Semantics(
      label: 'Mission: $title. $answered of $planned answers.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
        decoration: BoxDecoration(
          color: Palette.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppTheme.softShadow(lift: 0.6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.flag_rounded,
                  size: 15,
                  color: Palette.peachDeep,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title.isEmpty ? (place ?? 'Conversation') : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < dots; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      height: 6,
                      margin: EdgeInsets.only(right: i == dots - 1 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: i < filled ? Palette.lemonShade : Palette.gray,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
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

/// The person you're talking to, with any teaching cue floating by them.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.height,
    required this.speaker,
    required this.cues,
    required this.speaking,
  });

  final double height;
  final NpcDef? speaker;
  final List<TeachingCue> cues;
  final bool speaking;

  @override
  Widget build(BuildContext context) {
    final nameBadge = _firstCue(cues, CueType.nameBadge);
    final iconCue = _firstCue(cues, CueType.icon);
    final spriteHeight = (height * 0.86).clamp(80.0, 420.0);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        // Ground shadow.
        Positioned(
          bottom: 2,
          child: Container(
            width: spriteHeight * 0.55,
            height: spriteHeight * 0.07,
            decoration: BoxDecoration(
              color: Palette.shadow,
              borderRadius: BorderRadius.circular(spriteHeight),
            ),
          ),
        ),
        _Breathing(
          enabled: !reduceMotion,
          speaking: speaking,
          child: VoxelSprite(
            spriteKey: speaker?.sprite ?? 'civilian',
            assetKey: speaker?.assetKey,
            height: spriteHeight,
          ),
        ),
        if (speaking)
          Positioned(
            top: height - spriteHeight + spriteHeight * 0.08,
            right: 0,
            left: spriteHeight * 0.55,
            child: const Center(child: _SoundArcs()),
          ),
        if (nameBadge != null)
          Positioned(
            top: (height - spriteHeight - 8).clamp(0.0, height),
            child: NameBadge(name: nameBadge.badgeText ?? speaker?.name ?? ''),
          ),
        if (iconCue?.icon != null)
          Positioned(
            left: 24,
            top: height * 0.22,
            child: CueIconBubble(iconKey: iconCue!.icon!),
          ),
      ],
    );
  }
}

/// Idle breathing, and a livelier bob while talking — a still sprite reads
/// as a cardboard cut-out.
class _Breathing extends StatefulWidget {
  const _Breathing({
    required this.child,
    required this.speaking,
    required this.enabled,
  });

  final Widget child;
  final bool speaking;
  final bool enabled;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _c.repeat();
  }

  @override
  void didUpdateWidget(_Breathing old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !_c.isAnimating) _c.repeat();
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 2 * 3.14159265;
        final breathe = 1 + 0.012 * _sin(t);
        final bob = widget.speaking ? -3.0 * _sin(t * 4).abs() : 0.0;
        return Transform.translate(
          offset: Offset(0, bob),
          child: Transform.scale(
            scaleY: breathe,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        );
      },
    );
  }

  static double _sin(double x) {
    // Cheap enough and avoids importing dart:math for one call.
    x = x % (2 * 3.14159265);
    if (x > 3.14159265) return -_sin(x - 3.14159265);
    return 16 *
        x *
        (3.14159265 - x) /
        (5 * 3.14159265 * 3.14159265 - 4 * x * (3.14159265 - x));
  }
}

/// Little sound arcs by a speaker's head.
class _SoundArcs extends StatefulWidget {
  const _SoundArcs();

  @override
  State<_SoundArcs> createState() => _SoundArcsState();
}

class _SoundArcsState extends State<_SoundArcs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: const Size(36, 36),
        painter: _ArcsPainter(_c.value),
      ),
    );
  }
}

class _ArcsPainter extends CustomPainter {
  _ArcsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final phase = (t + i / 3) % 1;
      final r = 6 + phase * 16;
      final paint = Paint()
        ..color = Palette.ink.withValues(alpha: (1 - phase) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(0, size.height / 2), radius: r),
        -0.7,
        1.4,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcsPainter old) => old.t != t;
}

/// What they said, game-style: a name tab and a soft box under the stage.
class _DialogueBox extends StatelessWidget {
  const _DialogueBox({
    required this.name,
    required this.entry,
    required this.speaking,
    required this.yourTurn,
    required this.listening,
    required this.showText,
    required this.showEnglish,
    required this.canPeek,
    required this.onPeek,
  });

  final String name;
  final TranscriptEntry entry;
  final bool speaking;
  final bool yourTurn;
  final bool listening;
  final bool showText;
  final bool showEnglish;
  final bool canPeek;
  final VoidCallback onPeek;

  @override
  Widget build(BuildContext context) {
    final correction = entry.isCorrection;
    final body = showText && entry.text.isNotEmpty
        ? Column(
            key: ValueKey('text-${entry.text}'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HighlightedCaption(
                text: entry.text,
                highlight: entry.highlightWord,
                textAlign: TextAlign.left,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: Palette.ink,
                ),
              ),
              if (showEnglish && entry.english != null) ...[
                const SizedBox(height: 6),
                Text(
                  entry.english!,
                  style: const TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Palette.inkSoft,
                  ),
                ),
              ],
            ],
          )
        : Row(
            key: ValueKey('wave-$speaking'),
            children: [
              VoiceWave(active: speaking),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  speaking
                      ? 'Listen…'
                      : listening
                      ? 'Speak now…'
                      : yourTurn
                      ? 'Your turn to answer'
                      : '…',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.inkSoft,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (canPeek && entry.text.isNotEmpty)
                TextButton.icon(
                  onPressed: onPeek,
                  icon: const Icon(Icons.visibility_rounded, size: 18),
                  label: const Text('Show text'),
                ),
            ],
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.fromLTRB(18, 22, 14, 16),
          decoration: BoxDecoration(
            color: correction ? Palette.lemonLit : Palette.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow(),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: body,
          ),
        ),
        // Name tab, sitting on the box's top edge.
        Positioned(
          top: -13,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Palette.lemon,
              borderRadius: BorderRadius.circular(999),
              boxShadow: AppTheme.softShadow(lift: 0.4),
            ),
            child: Text(
              name.isEmpty ? '…' : name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A row of soft bars that dance while someone talks and settle when they
/// stop: the picture of a voice, for when the words themselves are hidden.
class VoiceWave extends StatefulWidget {
  const VoiceWave({
    super.key,
    required this.active,
    this.color = Palette.lemonShade,
  });

  final bool active;
  final Color color;

  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(VoiceWave old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active && _c.isAnimating) {
      _c.animateTo(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: const Size(56, 30),
        painter: _WavePainter(_c.value, widget.active, widget.color),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.active, this.color);

  final double t;
  final bool active;
  final Color color;

  static const _shape = [0.45, 0.8, 0.6, 1.0, 0.55, 0.85, 0.4];

  @override
  void paint(Canvas canvas, Size size) {
    final n = _shape.length;
    final gap = size.width / n;
    final paint = Paint()
      ..color = color
      ..strokeWidth = gap * 0.55
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final wobble = active
          ? (0.55 + 0.45 * ((t * 2 + i * 0.37) % 1 - 0.5).abs() * 2)
          : 0.25;
      final h = (size.height - paint.strokeWidth) * _shape[i] * wobble;
      final x = gap * (i + 0.5);
      canvas.drawLine(
        Offset(x, size.height / 2 - h / 2),
        Offset(x, size.height / 2 + h / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.t != t || old.active != active;
}

/// Your side: what you just said, a hint when you want one, and the mic.
class _YouArea extends StatelessWidget {
  const _YouArea({
    required this.engine,
    required this.layout,
    required this.lastUserLine,
    required this.hintOpen,
    required this.onHint,
    required this.onType,
    required this.onLog,
  });

  final ConversationEngine engine;
  final Layout layout;
  final TranscriptEntry? lastUserLine;
  final bool hintOpen;
  final VoidCallback onHint;
  final VoidCallback onType;
  final VoidCallback onLog;

  MicState get _micState {
    if (!engine.micAvailable) return MicState.disabled;
    return switch (engine.phase) {
      EnginePhase.listening => MicState.listening,
      EnginePhase.awaitingUser => MicState.idle,
      EnginePhase.avatarSpeaking => MicState.speaking,
      EnginePhase.thinking => MicState.thinking,
      EnginePhase.idle || EnginePhase.finished => MicState.busy,
    };
  }

  @override
  Widget build(BuildContext context) {
    final live = engine.partialTranscript;
    final said = live.isNotEmpty ? live : lastUserLine?.text;
    final canAnswer =
        engine.phase == EnginePhase.awaitingUser ||
        engine.phase == EnginePhase.listening;
    final suggestion = engine.suggestion;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        layout.s(14),
        layout.s(10),
        layout.s(14),
        layout.s(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Your words, right-aligned like your half of a chat.
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: said == null || said.isEmpty
                ? const SizedBox(width: double.infinity)
                : Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10, left: 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: live.isNotEmpty
                            ? Palette.white
                            : Palette.lemonLit,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(18),
                          topRight: Radius.circular(18),
                          bottomLeft: Radius.circular(18),
                          bottomRight: Radius.circular(6),
                        ),
                        boxShadow: AppTheme.softShadow(lift: 0.5),
                      ),
                      child: HighlightedCaption(
                        text: said,
                        highlight: live.isEmpty
                            ? lastUserLine?.highlightWord
                            : null,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Palette.ink,
                        ),
                      ),
                    ),
                  ),
          ),

          // The suggestion card: what you could say, and a button to hear it.
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: hintOpen && suggestion != null && canAnswer
                ? Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    decoration: BoxDecoration(
                      color: Palette.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Palette.peach, width: 1.5),
                      boxShadow: AppTheme.softShadow(lift: 0.5),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_rounded,
                          color: Palette.peachDeep,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'You could say',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Palette.inkSoft,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              Text(
                                '«${_capitalise(suggestion)}»',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        RoundIconButton(
                          icon: Icons.volume_up_rounded,
                          tooltip: 'Hear it',
                          size: 40,
                          color: Palette.lemonLit,
                          onPressed: engine.speakSuggestion,
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),

          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _SideAction(
                icon: Icons.lightbulb_outline_rounded,
                label: 'Hint',
                active: hintOpen,
                onTap: canAnswer && suggestion != null ? onHint : null,
              ),
              Expanded(
                child: Center(
                  child: MicButton(
                    size: layout.s(84),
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
                ),
              ),
              _SideAction(
                icon: Icons.keyboard_rounded,
                label: 'Type',
                onTap: canAnswer ? onType : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: onLog,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 6, horizontal: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_arrow_up_rounded,
                    color: Palette.inkSoft,
                    size: 20,
                  ),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Conversation so far',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Palette.inkSoft,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _SideAction extends StatelessWidget {
  const _SideAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return SizedBox(
      width: 70,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoundIconButton(
              icon: icon,
              tooltip: label,
              showTooltip: false,
              size: 50,
              color: active ? Palette.peach : Palette.white,
              onPressed: onTap,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Palette.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
