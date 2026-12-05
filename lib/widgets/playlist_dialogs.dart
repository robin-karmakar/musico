import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/song.dart';

/// Asks for a playlist name. Returns null if cancelled.
Future<String?> promptPlaylistName(
  BuildContext context, {
  String title = 'New playlist',
  String initial = '',
  String action = 'Create',
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Playlist name'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, ctrl.text),
          child: Text(action),
        ),
      ],
    ),
  );
}

/// Bottom sheet: pick a playlist for [song] or create a new one.
void showAddToPlaylistSheet(BuildContext context, Song song) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: userLibrary,
      builder: (_, __) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Add to playlist',
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.add_rounded)),
                title: const Text('New playlist'),
                onTap: () async {
                  final name = await promptPlaylistName(sheetContext);
                  if (name == null || name.trim().isEmpty) return;
                  final p = userLibrary.createPlaylist(name);
                  userLibrary.addToPlaylist(p, song);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in userLibrary.playlists)
                      ListTile(
                        leading: const Icon(Icons.queue_music_rounded),
                        title: Text(p.name),
                        subtitle: Text('${p.songs.length} songs'),
                        trailing: p.songs.any((s) => s.id == song.id)
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () {
                          userLibrary.addToPlaylist(p, song);
                          Navigator.pop(sheetContext);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}