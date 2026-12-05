import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../controllers/playlist_import.dart';
import '../models/song.dart';

/// Opens the import sheet. Returns the new playlist, or null if cancelled.
Future<Playlist?> showImportPlaylistSheet(BuildContext context) {
  return showModalBottomSheet<Playlist>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => const _ImportSheet(),
  );
}

class _ImportSheet extends StatefulWidget {
  const _ImportSheet();

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  final _ctrl = TextEditingController();
  ImportJob? _job;
  bool _loading = false;
  int _count = 0;
  String? _error;

  @override
  void dispose() {
    _job?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      setState(() {
        _ctrl.text = text;
        _error = null;
      });
    }
  }

  Future<void> _start() async {
    final link = _ctrl.text.trim();
    if (link.isEmpty) {
      setState(() => _error = 'Paste a YouTube playlist link first.');
      return;
    }
    FocusScope.of(context).unfocus();

    final job = ImportJob();
    _job = job;
    setState(() {
      _loading = true;
      _error = null;
      _count = 0;
    });

    try {
      final r = await importYoutubePlaylist(
        link,
        job: job,
        onProgress: (n) {
          if (mounted) setState(() => _count = n);
        },
      );
      if (!mounted) return;
      if (r == null) {
        setState(() => _loading = false); // cancelled
        return;
      }
      var msg = 'Imported ${r.imported} songs into "${r.playlist.name}"';
      if (r.incomplete) msg += ' (not all songs could be loaded)';
      showMessage(msg);
      Navigator.pop(context, r.playlist);
    } on ImportException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  void _cancel() {
    if (_loading) {
      _job?.cancel();
      setState(() => _loading = false);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Import from YouTube',
                style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Paste the link of a public or unlisted YouTube playlist. '
                'Its songs will be copied into a new playlist in this app '
                '(up to $maxImportSongs songs).',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                enabled: !_loading,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _start(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  hintText: 'https://www.youtube.com/playlist?list=...',
                  errorText: _error,
                  errorMaxLines: 3,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Paste',
                    icon: const Icon(Icons.content_paste_rounded),
                    onPressed: _loading ? null : _paste,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(
                  _count == 0
                      ? 'Opening playlist...'
                      : 'Loaded $_count songs...',
                  style: tt.bodySmall,
                ),
                const SizedBox(height: 12),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: _cancel, child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _loading ? null : _start,
                    icon: const Icon(Icons.playlist_add_rounded),
                    label: const Text('Import'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}