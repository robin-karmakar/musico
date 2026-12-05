import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/song.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_dialogs.dart';
import '../widgets/song_tile.dart';

class PlaylistPage extends StatelessWidget {
  const PlaylistPage({super.key, required this.playlist});

  final Playlist playlist;

  Future<void> _rename(BuildContext context) async {
    final name = await promptPlaylistName(
      context,
      title: 'Rename playlist',
      initial: playlist.name,
      action: 'Save',
    );
    if (name == null) return;
    userLibrary.renamePlaylist(playlist, name);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text(
          '"${playlist.name}" will be deleted. The songs themselves are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    userLibrary.deletePlaylist(playlist);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: userLibrary,
      builder: (context, _) {
        if (!userLibrary.playlists.contains(playlist)) {
          return const Scaffold(); // deleted
        }
        final songs = playlist.songs;
        return Scaffold(
          appBar: AppBar(
            title: Text(playlist.name),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'rename') _rename(context);
                  if (v == 'delete') _delete(context);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
                ],
              ),
            ],
          ),
          bottomNavigationBar: const SafeArea(child: MiniPlayer()),
          body: songs.isEmpty
              ? const EmptyState(
                  icon: Icons.queue_music_rounded,
                  title: 'This playlist is empty',
                  subtitle:
                      'Open the ⋮ menu on any song and choose "Add to playlist".',
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        children: [
                          FilledButton.icon(
                            onPressed: () =>
                                playback.playPlaylist(playlist, 0, shuffle: false),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play all'),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: () =>
                                playback.playPlaylistShuffled(playlist),
                            icon: const Icon(Icons.shuffle_rounded),
                            label: const Text('Shuffle'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        itemCount: songs.length,
                        onReorder: (o, n) =>
                            userLibrary.reorderPlaylist(playlist, o, n),
                        itemBuilder: (context, i) {
                          final s = songs[i];
                          return SongTile(
                            key: ValueKey(s.id),
                            song: s,
                            // Plays in this order, inside this playlist.
                            onTap: () => playback.playPlaylist(
                              playlist,
                              i,
                              shuffle: false,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SongMenuButton(
                                  s,
                                  removeLabel: 'Remove from playlist',
                                  onRemove: () =>
                                      userLibrary.removeFromPlaylist(playlist, s),
                                ),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Icon(Icons.drag_handle_rounded),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}