import 'package:flutter/material.dart';

import '../services/backup_service.dart';

void showBackupSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _BackupSheet(),
  );
}

class _BackupSheet extends StatefulWidget {
  const _BackupSheet();

  @override
  State<_BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<_BackupSheet> {
  bool _busy = false;
  String? _message;
  DateTime? _last;

  @override
  void initState() {
    super.initState();
    BackupService.lastBackup().then((d) {
      if (mounted) setState(() => _last = d);
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final ok = await BackupService.save();
    final last = await BackupService.lastBackup();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _last = last;
      _message = ok ? 'Backup saved.' : 'Backup was not saved.';
    });
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final r = await BackupService.restore();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = r == null
          ? 'No file chosen.'
          : r.error ??
              'Restored: ${r.favorites} new favorites, ${r.playlists} new playlists.';
    });
  }

  String _lastText() {
    final d = _last;
    if (d == null) return 'No backup saved yet.';
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Last backup: ${d.day}/${d.month}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Backup & restore',
              style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your playlists, favorites and play history are stored only on '
              'this phone, so they are lost if you delete the app. Save a '
              'backup file (to Downloads or Google Drive) and restore it '
              'after reinstalling.',
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(_lastText(), style: tt.bodySmall),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text('Save backup file'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _restore,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restore from backup file'),
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(_message!, style: tt.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}