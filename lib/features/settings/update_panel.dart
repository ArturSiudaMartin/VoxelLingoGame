import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/update/app_updater.dart';
import '../../theme/palette.dart';
import '../../widgets/voxel_ui.dart';

/// The "App updates" card in Settings: checks once when opened, offers a
/// small update to fetch and install in place, and points a big one at the
/// release page instead.
class UpdatePanel extends StatefulWidget {
  const UpdatePanel({super.key, required this.updater});

  final AppUpdater updater;

  @override
  State<UpdatePanel> createState() => _UpdatePanelState();
}

class _UpdatePanelState extends State<UpdatePanel> {
  UpdateCheck? _check;
  bool _checking = false;

  /// Download progress from 0 to 1; null when not downloading.
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check = widget.updater.lastCheck;
    if (_check == null) _runCheck();
  }

  Future<void> _runCheck() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final result = await widget.updater.check();
    if (!mounted) return;
    setState(() {
      _check = result;
      _checking = false;
    });
  }

  Future<void> _update(AvailableUpdate update) async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      final path = await widget.updater.download(
        update,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0, 1));
        },
      );
      if (!mounted) return;
      setState(() => _progress = null);
      // Android takes it from here: it asks to confirm (and, the first time,
      // to allow installs from this app), then restarts into the new build.
      await widget.updater.install(path);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error =
            "The update didn't download properly. Try again on a steadier connection.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final check = _check;
    return VoxelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_checking && check == null)
            const _Line(
              title: 'Checking for updates…',
              icon: Icons.sync_rounded,
            )
          else
            ...switch (check) {
              UpToDate(:final installed) => [
                _Line(
                  title: "You're up to date",
                  subtitle:
                      'Version ${installed.version} (build ${installed.build})',
                  icon: Icons.check_circle_rounded,
                  iconColor: Palette.green,
                ),
              ],
              UpdateFound(:final installed, :final update) => _found(
                installed,
                update,
              ),
              CheckFailed(:final message) => [
                _Line(
                  title: 'No answer from the update server',
                  subtitle: message,
                  icon: Icons.cloud_off_rounded,
                ),
              ],
              null => const [],
            },
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: Palette.peachDeep, fontSize: 13),
            ),
          ],
          if (_progress == null) ...[
            const SizedBox(height: 12),
            VoxelButton(
              label: _checking ? 'Checking…' : 'Check for updates',
              materialIcon: Icons.refresh_rounded,
              color: Palette.grayLit,
              compact: true,
              onPressed: _checking ? null : _runCheck,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _found(InstalledApp installed, AvailableUpdate update) {
    final notes = update.notes
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .take(4)
        .join('\n');
    return [
      _Line(
        title: 'Version ${update.version} is ready',
        subtitle:
            'You have ${installed.version} · download ${update.sizeLabel}',
        icon: Icons.system_update_rounded,
        iconColor: Palette.ocean,
      ),
      if (notes.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          notes,
          style: const TextStyle(
            color: Palette.inkSoft,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (_progress != null) ...[
        Text(
          'Downloading… ${((_progress ?? 0) * 100).round()}%',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: _progress, minHeight: 10),
        ),
      ] else if (update.fitsInApp)
        VoxelButton(
          label: 'Update now',
          materialIcon: Icons.download_rounded,
          onPressed: () => _update(update),
        )
      else ...[
        Text(
          update.sha256 == null
              ? "This update can't be checked here, so get it from the release page:"
              : 'This update is too big to fetch in the app. Get it on Wi-Fi from the release page:',
          style: const TextStyle(color: Palette.inkSoft, fontSize: 13),
        ),
        const SizedBox(height: 8),
        VoxelButton(
          label: 'Copy the download link',
          materialIcon: Icons.link_rounded,
          color: Palette.lemonLit,
          compact: true,
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            await Clipboard.setData(
              ClipboardData(text: update.pageUrl.toString()),
            );
            messenger.showSnackBar(
              const SnackBar(
                content: Text('Link copied — paste it into your browser.'),
              ),
            );
          },
        ),
      ],
    ];
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    required this.icon,
    this.subtitle,
    this.iconColor,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: iconColor ?? Palette.inkSoft, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(color: Palette.inkSoft, fontSize: 13),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
