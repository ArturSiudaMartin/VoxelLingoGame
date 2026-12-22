import 'package:flutter/material.dart';
import '../../engine/conversation_engine.dart';
import '../../theme/app_theme.dart';
import '../../theme/layout.dart';
import '../../theme/palette.dart';
import '../../widgets/mic_button.dart';
import '../../widgets/teaching_cues.dart';
import '../../widgets/voxel_ui.dart';

/// Your side: what you just said, a hint when you want one, and the mic.
class LearnerControls extends StatelessWidget {
  const LearnerControls({super.key, 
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
