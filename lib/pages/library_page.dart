import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart' as common;
import '../widgets/import_playlist_sheet.dart';
import '../widgets/playlist_dialogs.dart';
import '../widgets/song_tile.dart';
import 'device_tab.dart';
import 'playlist_page.dart';
import '../widgets/backup_sheet.dart';
import 'history_page.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 3,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your library',
                      style: tt.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Play history',
                    icon: const Icon(Icons.history_rounded),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryPage(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Backup & restore',
                    icon: const Icon(Icons.backup_rounded),
                    onPressed: () => showBackupSheet(context),
                  ),
                ],
              ),
            ),
            const TabBar(
              tabs: [
                Tab(text: 'Favorites'),
                Tab(text: 'Playlists'),
                Tab(text: 'Device'),
              ],
            ),
            const Expanded(
              child: TabBarView(
                children: [_FavoritesTab(), _PlaylistsTab(), DeviceTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────── Favorites ─────────────

class _FavoritesTab extends StatelessWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: userLibrary,
      builder: (context, _) {
        final favs = userLibrary.favorites;
        if (favs.isEmpty) {
          return const common.EmptyState(
            icon: Icons.favorite_border_rounded,
            title: 'No favorites yet',
            subtitle: 'Tap the heart next to any song and it will be saved here.',
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  FilledButton.icon(
                    onPressed: () => playback.playFrom(favs, 0, syncKey: 'fav'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play all'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => playback.playShuffled(favs, syncKey: 'fav'),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Shuffle'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                itemCount: favs.length,
                onReorder: userLibrary.reorderFavorites,
                itemBuilder: (context, i) {
                  final s = favs[i];
                  return SongTile(
                    key: ValueKey(s.id),
                    song: s,
                    onTap: () => playback.playFrom(favs, i, syncKey: 'fav'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SongMenuButton(
                          s,
                          removeLabel: 'Remove from favorites',
                          onRemove: () => userLibrary.toggleFav(s),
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
        );
      },
    );
  }
}

// ───────────── Playlists ─────────────

class _PlaylistsTab extends StatelessWidget {
  const _PlaylistsTab();

  Future<void> _create(BuildContext context) async {
    final name = await promptPlaylistName(context);
    if (name == null || name.trim().isEmpty) return;
    userLibrary.createPlaylist(name);
  }

  Future<void> _import(BuildContext context) async {
    final p = await showImportPlaylistSheet(context);
    if (p == null || !context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlaylistPage(playlist: p)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: userLibrary,
      builder: (context, _) {
        final lists = userLibrary.playlists;
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _create(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New playlist'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _import(context),
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Import from YouTube'),
                  ),
                ],
              ),
            ),
            if (lists.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: common.EmptyState(
                  icon: Icons.queue_music_rounded,
                  title: 'No playlists yet',
                  subtitle:
                      'Create a playlist, then add songs from the ⋮ menu of any song.',
                ),
              ),
            for (final p in lists)
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                leading: SizedBox(
                  width: 56,
                  height: 56,
                  child: p.songs.isEmpty
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.queue_music_rounded,
                            color: cs.onPrimaryContainer,
                          ),
                        )
                      : common.SongThumb(p.songs.first.thumb, radius: 12),
                ),
                title: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text('${p.songs.length} songs'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaylistPage(playlist: p),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}