import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/conversation_history.dart';
import '../../data/models/world.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../theme/app_theme.dart';
import '../../widgets/voxel_sprite.dart';
import '../../widgets/voxel_ui.dart';
import '../conversation/chat_log.dart';

enum StationChoice { talk, review, leave }

/// What the learner wants to do with this person.
///
/// A finished station offers a choice rather than just replaying: after a few
/// conversations the useful thing is often re-reading what was said, not
/// having it again.
Future<StationChoice?> showStationSheet({
  required BuildContext context,
  required StationDef station,
  required NpcDef npc,
  required bool alreadyDone,
}) {
  return showModalBottomSheet<StationChoice>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Palette.ink.withValues(alpha: 0.25),
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (context) => Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        color: Palette.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: AppTheme.softShadow(lift: 1.4),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                VoxelSprite(
                  spriteKey: npc.sprite,
                  assetKey: npc.assetKey,
                  height: 82,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        npc.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        station.name,
                        style: const TextStyle(color: Palette.inkSoft),
                      ),
                      if (npc.accentHint != null)
                        Text(
                          '${npc.accentHint} accent',
                          style: const TextStyle(
                            color: Palette.inkSoft,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            VoxelButton(
              label: alreadyDone ? 'Talk again' : 'Start talking',
              materialIcon: Icons.chat_bubble_rounded,
              onPressed: () => Navigator.of(context).pop(StationChoice.talk),
            ),
            if (alreadyDone) ...[
              const SizedBox(height: 10),
              VoxelButton(
                label: 'View past conversation',
                color: Palette.grayLit,
                materialIcon: Icons.history_rounded,
                onPressed: () => Navigator.of(context).pop(StationChoice.review),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(StationChoice.leave),
              child: const Text(
                'Not now',
                style: TextStyle(
                  color: Palette.inkSoft,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A saved conversation, read back.
///
/// Reuses the live chat log, so tapping a word still gives its English — the
/// point of coming back is usually to work out what a word meant.
class PastConversationScreen extends StatefulWidget {
  const PastConversationScreen({
    super.key,
    required this.station,
    required this.npc,
  });

  final StationDef station;
  final NpcDef npc;

  @override
  State<PastConversationScreen> createState() => _PastConversationScreenState();
}

class _PastConversationScreenState extends State<PastConversationScreen> {
  SavedConversation? _saved;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    final history = session.services.history;
    final profile = session.profile;

    if (history == null || profile == null) {
      setState(() => _loading = false);
      return;
    }

    final saved = await history.load(
      userId: profile.id,
      stationId: widget.station.id,
    );
    if (mounted) {
      setState(() {
        _saved = saved;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final saved = _saved;

    return Scaffold(
      appBar: AppBar(title: Text(widget.npc.name)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Palette.ink))
            : saved == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Text(
                        "This conversation wasn't saved.\nTalk to them again and "
                        "it will be kept from then on.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Palette.inkSoft,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                        child: Text(
                          '${(saved.accuracy * 100).round()}% understood · '
                          '${_when(saved.completedAt)}',
                          style: const TextStyle(
                            color: Palette.inkSoft,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ChatLog(
                          entries: saved.entries,
                          showEnglishGloss:
                              session.settings.showMotherTongueClues,
                          translate: (word) => session.services.content
                              .translate(session.language, word),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  String _when(DateTime at) {
    final days = DateTime.now().difference(at).inDays;
    if (days == 0) return 'today';
    if (days == 1) return 'yesterday';
    return '$days days ago';
  }
}
