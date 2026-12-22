import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/auth/auth_service.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_ui.dart';

/// The "Your progress" card in Settings: whether it's saved online, and the
/// buttons to start doing that or to delete the online copy.
class OnlinePanel extends StatefulWidget {
  const OnlinePanel({super.key});

  @override
  State<OnlinePanel> createState() => _OnlinePanelState();
}

class _OnlinePanelState extends State<OnlinePanel> {
  bool _busy = false;
  String? _message;

  Future<void> _run(Future<bool> Function() work, String done) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      if (await work()) message = done;
    } on AuthFailure catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _delete(Session session) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your online copy?'),
        content: const Text(
          'Your progress stays on this phone, but it can no longer be '
          'brought back on a new one. Google will ask you to confirm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _run(session.deleteOnlineCopy, 'Your online copy is deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final online = session.isSavedOnline;
    return VoxelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            online ? 'Saved online' : 'Only on this phone',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
          const SizedBox(height: 2),
          Text(
            online
                ? 'Sign in with ${session.services.cloud!.current!.email} on '
                      'a new phone to carry on from here.'
                : 'Connect Google to keep your progress if you lose or '
                      'change your phone.',
            style: const TextStyle(color: Palette.inkSoft, fontSize: 13),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
          VoxelButton(
            label: _busy
                ? 'One moment…'
                : online
                ? 'Delete online copy'
                : 'Connect Google',
            color: online ? Palette.grayLit : Palette.lemonLit,
            compact: true,
            onPressed: _busy
                ? null
                : online
                ? () => _delete(session)
                : () => _run(session.connectGoogle, 'Your progress is saved.'),
          ),
        ],
      ),
    );
  }
}
