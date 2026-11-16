import 'package:flutter/material.dart';

import '../../engine/conversation_engine.dart';
import '../../services/judging/text_normalizer.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';

/// The running transcript of a conversation.
///
/// Everything said so far, avatar and learner alike, as a chat history.
/// Tapping any word shows its English just above it. Lives in a pull-up
/// sheet during a conversation (the app is audio-first, so it's never in
/// the way by default) and full-screen when reading an old one back.
class ChatLog extends StatefulWidget {
  const ChatLog({
    super.key,
    required this.entries,
    required this.translate,
    this.showEnglishGloss = false,
    this.scrollController,
  });

  final List<TranscriptEntry> entries;

  /// Word -> English, or null when the word isn't in the glossary.
  final String? Function(String word) translate;

  /// Whether to show each line's whole-line English gloss underneath. Follows
  /// the learner's "English clues" setting.
  final bool showEnglishGloss;

  /// Supplied when the log lives in a draggable sheet, so dragging the list
  /// and dragging the sheet are one gesture.
  final ScrollController? scrollController;

  @override
  State<ChatLog> createState() => _ChatLogState();
}

class _ChatLogState extends State<ChatLog> {
  late final ScrollController _scroll = widget.scrollController ?? ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollToEnd(animate: false);
  }

  @override
  void didUpdateWidget(ChatLog old) {
    super.didUpdateWidget(old);
    if (widget.entries.length != old.entries.length) _scrollToEnd();
  }

  void _scrollToEnd({bool animate = true}) {
    // After the new bubble has been laid out, not before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(end, duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  @override
  void dispose() {
    if (widget.scrollController == null) _scroll.dispose();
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 6, bottom: 4),
            child: Text(
              entry.speakerName,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: Palette.inkSoft,
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                // Yours in butter on the right, theirs in white on the left:
                // the two sides read at a glance without any outlines.
                color: isUser
                    ? Palette.lemonLit
                    : (entry.isCorrection ? const Color(0xFFFFF4D2) : Palette.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 18),
                ),
                boxShadow: AppTheme.softShadow(lift: 0.4),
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
                        fontSize: 13,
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

  late List<String> _words = _split(widget.text);
  late String? _target = _norm(widget.highlight);

  @override
  void didUpdateWidget(TappableSentence old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _words = _split(widget.text);
      _open = null;
    }
    if (old.highlight != widget.highlight) _target = _norm(widget.highlight);
  }

  // Split on whitespace, keeping punctuation attached to its word — the
  // translation lookup normalises it away anyway.
  static List<String> _split(String text) =>
      text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  static String? _norm(String? word) => word == null ? null : TextNormalizer.normalize(word);

  @override
  Widget build(BuildContext context) {
    final style = widget.style ??
        const TextStyle(
          fontSize: 16.5,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: Palette.ink,
        );

    return Wrap(
      spacing: 5,
      runSpacing: 3,
      children: [
        for (var i = 0; i < _words.length; i++)
          _Word(
            word: _words[i],
            style: style,
            highlighted: _target != null && TextNormalizer.normalize(_words[i]) == _target,
            translation: _open == i ? widget.translate(_words[i]) : null,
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
        decorationColor: Palette.lemonShade,
        decorationThickness: 2.5,
        fontWeight: highlighted ? FontWeight.w800 : style.fontWeight,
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
                margin: const EdgeInsets.only(bottom: 3),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Palette.ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  translation ?? 'not in the glossary',
                  style: TextStyle(
                    color: translation == null ? Palette.grayShade : Palette.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontStyle: translation == null ? FontStyle.italic : null,
                  ),
                ),
              ),
            if (highlighted)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.highlight.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: label,
                ),
              )
            else
              label,
          ],
        ),
      ),
    );
  }
}
