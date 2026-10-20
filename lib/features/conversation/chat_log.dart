import 'package:flutter/material.dart';

import '../../engine/conversation_engine.dart';
import '../../services/judging/text_normalizer.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';

/// The running transcript of a conversation.
///
/// Everything said so far, avatar and learner alike, kept on screen like a
/// chat history rather than replaced each turn. Tapping any word shows its
/// English just above it.
///
/// Off by default and toggled by [ChatLogToggle] — the app is audio-first, and
/// a permanent wall of text would undo that. But once a learner is stuck,
/// being able to look back at what was actually said is the difference
/// between recovering and giving up.
class ChatLog extends StatefulWidget {
  const ChatLog({
    super.key,
    required this.entries,
    required this.translate,
    this.showEnglishGloss = false,
  });

  final List<TranscriptEntry> entries;

  /// Word -> English, or null when the word isn't in the glossary.
  final String? Function(String word) translate;

  /// Whether to show each line's whole-line English gloss underneath. Follows
  /// the learner's "English clues" setting.
  final bool showEnglishGloss;

  @override
  State<ChatLog> createState() => _ChatLogState();
}

class _ChatLogState extends State<ChatLog> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(ChatLog old) {
    super.didUpdateWidget(old);
    if (widget.entries.length != old.entries.length) _scrollToEnd();
  }

  void _scrollToEnd() {
    // After the new bubble has been laid out, not before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Nothing said yet.',
            style: TextStyle(color: Palette.inkSoft, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      itemCount: widget.entries.length,
      itemBuilder: (context, i) => _Bubble(
        entry: widget.entries[i],
        translate: widget.translate,
        showEnglishGloss: widget.showEnglishGloss,
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.entry,
    required this.translate,
    required this.showEnglishGloss,
  });

  final TranscriptEntry entry;
  final String? Function(String word) translate;
  final bool showEnglishGloss;

  @override
  Widget build(BuildContext context) {
    final isUser = entry.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 3),
            child: Text(
              entry.speakerName,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: Palette.inkSoft,
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.82,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                // The learner's own words sit on lemon, the avatar's on white,
                // so the two sides are distinguishable at a glance without
                // relying on alignment alone.
                color: isUser
                    ? Palette.lemon
                    : (entry.isCorrection ? Palette.lemonLit : Palette.white),
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: Palette.ink, width: 2.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TappableSentence(
                    text: entry.text,
                    highlight: entry.highlightWord,
                    translate: translate,
                  ),
                  if (showEnglishGloss && entry.english != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.english!,
                      style: const TextStyle(
                        fontSize: 12.5,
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
    );
  }
}

/// A sentence whose words can each be tapped for a translation.
///
/// Laid out with a [Wrap] of per-word widgets rather than a RichText, because
/// each word needs its own hit target and its own popup anchor — and a Wrap
/// keeps that working when the system font size is raised.
class TappableSentence extends StatefulWidget {
  const TappableSentence({
    super.key,
    required this.text,
    required this.translate,
    this.highlight,
    this.style,
  });

  final String text;
  final String? Function(String word) translate;

  /// Word to glow — the teaching cue, carried over from the captions.
  final String? highlight;

  final TextStyle? style;

  @override
  State<TappableSentence> createState() => _TappableSentenceState();
}

class _TappableSentenceState extends State<TappableSentence> {
  /// Index of the word whose translation is showing, if any.
  int? _open;

  bool _isHighlighted(String word) {
    final target = widget.highlight;
    if (target == null) return false;
    return TextNormalizer.normalize(word) == TextNormalizer.normalize(target);
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ??
        const TextStyle(
          fontSize: 17,
          height: 1.35,
          fontWeight: FontWeight.w700,
          color: Palette.ink,
        );

    // Split on whitespace, keeping punctuation attached to its word — the
    // translation lookup normalises it away anyway.
    final words = widget.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

    return Wrap(
      spacing: 5,
      runSpacing: 3,
      children: [
        for (var i = 0; i < words.length; i++)
          _Word(
            word: words[i],
            style: style,
            highlighted: _isHighlighted(words[i]),
            translation: _open == i ? widget.translate(words[i]) : null,
            showTranslation: _open == i,
            onTap: () => setState(() => _open = _open == i ? null : i),
          ),
      ],
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({
    required this.word,
    required this.style,
    required this.highlighted,
    required this.translation,
    required this.showTranslation,
    required this.onTap,
  });

  final String word;
  final TextStyle style;
  final bool highlighted;
  final String? translation;
  final bool showTranslation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      word,
      style: style.copyWith(
        decoration: showTranslation ? TextDecoration.underline : null,
        decorationColor: Palette.ink,
        decorationThickness: 2,
      ),
    );

    return Semantics(
      button: true,
      label: translation == null ? word : '$word, meaning $translation',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The translation sits directly above the word it belongs to.
            if (showTranslation)
              Container(
                margin: const EdgeInsets.only(bottom: 2),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Palette.ink,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  translation ?? 'no translation',
                  style: TextStyle(
                    color: translation == null ? Palette.grayShade : Palette.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontStyle: translation == null ? FontStyle.italic : null,
                  ),
                ),
              ),
            if (highlighted)
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Palette.highlight,
                  border: Border(
                    bottom: BorderSide(color: Palette.ink, width: 3),
                  ),
                ),
                child: label,
              )
            else
              label,
          ],
        ),
      ),
    );
  }
}

/// The button that opens and closes the log: two speech bubbles in a circle,
/// bottom right.
class ChatLogToggle extends StatelessWidget {
  const ChatLogToggle({
    super.key,
    required this.open,
    required this.onPressed,
    this.size = 56,
  });

  final bool open;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: open ? 'Hide the conversation text' : 'Show the conversation text',
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: open ? Palette.ink : Palette.lemon,
            shape: BoxShape.circle,
            border: Border.all(color: Palette.ink, width: AppTheme.outline),
            boxShadow: [
              BoxShadow(
                color: Palette.ink.withValues(alpha: 0.35),
                offset: const Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: CustomPaint(
            painter: _SpeechBubblesPainter(
              colour: open ? Palette.lemon : Palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Two overlapping speech bubbles, drawn rather than pulled from an icon font
/// so the shapes match the app's chunky outlined style.
class _SpeechBubblesPainter extends CustomPainter {
  const _SpeechBubblesPainter({required this.colour});

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 56;
    final fill = Paint()..color = colour;
    final knockout = Paint()..color = Colors.transparent;

    void bubble(Rect body, {required bool tailLeft}) {
      final rrect = RRect.fromRectAndRadius(body, Radius.circular(5 * unit));
      canvas.drawRRect(rrect, fill);
      // Tail: a small triangle under one bottom corner.
      final path = Path();
      final tailX = tailLeft ? body.left + 5 * unit : body.right - 5 * unit;
      path.moveTo(tailX, body.bottom - unit);
      path.lineTo(tailX + (tailLeft ? -4 : 4) * unit, body.bottom + 5 * unit);
      path.lineTo(tailX + (tailLeft ? 5 : -5) * unit, body.bottom - unit);
      path.close();
      canvas.drawPath(path, fill);
    }

    // Back bubble, up and to the right.
    bubble(
      Rect.fromLTWH(22 * unit, 12 * unit, 22 * unit, 15 * unit),
      tailLeft: false,
    );
    // A gap so the front bubble reads as a separate shape rather than a blob.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(Offset.zero & size, knockout);
    canvas.restore();

    // Front bubble, down and to the left, drawn over the first.
    bubble(
      Rect.fromLTWH(11 * unit, 24 * unit, 24 * unit, 16 * unit),
      tailLeft: true,
    );
  }

  @override
  bool shouldRepaint(_SpeechBubblesPainter old) => old.colour != colour;
}
