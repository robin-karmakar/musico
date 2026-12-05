import 'package:flutter/material.dart';

import '../app_state.dart';
import '../controllers/local_library.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

class DeviceTab extends StatefulWidget {
  const DeviceTab({super.key});

  @override
  State<DeviceTab> createState() => _DeviceTabState();
}

class _DeviceTabState extends State<DeviceTab> {
  int _view = 0; // 0 songs, 1 albums, 2 artists
  String _query = '';

  @override
  void initState() {
    super.initState();
    localLibrary.check();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localLibrary,
      builder: (context, _) {
        if (!localLibrary.granted) return const _PermissionPrompt();

        if (localLibrary.loading && localLibrary.songs.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (localLibrary.songs.isEmpty) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              EmptyState(
                icon: Icons.folder_off_rounded,
                title: 'No music found',
                subtitle:
                    localLibrary.error ??
                    'There are no music files on this phone yet.',
              ),
              FilledButton.tonal(
                onPressed: localLibrary.scan,
                child: const Text('Scan again'),
              ),
            ],
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Songs')),
                    ButtonSegment(value: 1, label: Text('Albums')),
                    ButtonSegment(value: 2, label: Text('Artists')),
                  ],
                  selected: {_view},
                  onSelectionChanged: (s) => setState(() => _view = s.first),
                ),
              ),
            ),
            Expanded(
              child: switch (_view) {
                0 => _songsView(),
                1 => RefreshIndicator(
                  onRefresh: localLibrary.scan,
                  child: _GroupList(groups: localLibrary.albums, isAlbum: true),
                ),
                _ => RefreshIndicator(
                  onRefresh: localLibrary.scan,
                  child: _GroupList(
                    groups: localLibrary.artists,
                    isAlbum: false,
                  ),
                ),
              },
            ),
          ],
        );
      },
    );
  }

  Widget _songsView() {
    final q = _query.trim().toLowerCase();
    final all = localLibrary.songs;
    final filtering = q.isNotEmpty;
    final list = filtering
        ? all
              .where(
                (s) =>
                    s.title.toLowerCase().contains(q) ||
                    s.author.toLowerCase().contains(q) ||
                    s.album.toLowerCase().contains(q),
              )
              .toList()
        : all;

    // With the search on, the list is only part of the songs, so the queue
    // does not follow the user's order then.
    final String? sync = filtering ? null : 'dev';

    Widget trailing(int i, {required bool handle}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FavButton(list[i]),
        SongMenuButton(list[i]),
        if (handle)
          ReorderableDragStartListener(
            index: i,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.drag_handle_rounded),
            ),
          ),
      ],
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search your songs',
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 4, 4),
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: () => playback.playFrom(list, 0, syncKey: sync),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Play all'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => playback.playShuffled(list, syncKey: sync),
                  icon: const Icon(Icons.shuffle_rounded),
                  label: const Text('Shuffle'),
                ),
                const Spacer(),
                Text('${list.length} songs'),
                PopupMenuButton<String>(
                  tooltip: 'Order',
                  onSelected: (v) {
                    if (v == 'az') localLibrary.resetOrder();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'az',
                      child: Text('Sort A–Z (reset my order)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (filtering && list.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Clear the search to reorder songs.',
                style: TextStyle(fontSize: 12, color: Color(0xFFAAAAAA)),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: localLibrary.scan,
            child: filtering
                ? ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: list.length,
                    itemBuilder: (context, i) => SongTile(
                      song: list[i],
                      onTap: () => playback.playFrom(list, i),
                      trailing: trailing(i, handle: false),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: list.length,
                    onReorder: localLibrary.reorderSongs,
                    itemBuilder: (context, i) => SongTile(
                      key: ValueKey(list[i].id),
                      song: list[i],
                      onTap: () => playback.playFrom(list, i, syncKey: 'dev'),
                      trailing: trailing(i, handle: true),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _PermissionPrompt extends StatelessWidget {
  const _PermissionPrompt();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const EmptyState(
          icon: Icons.library_music_rounded,
          title: 'Play the music on your phone',
          subtitle:
              'MUSICO needs permission to read the music files on this phone. '
              'If you denied it before, allow it in Settings → Apps → MUSICO → Permissions.',
        ),
        FilledButton(
          onPressed: localLibrary.requestAccess,
          child: const Text('Allow access'),
        ),
      ],
    );
  }
}

class _GroupList extends StatelessWidget {
  const _GroupList({required this.groups, required this.isAlbum});

  final List<LocalGroup> groups;
  final bool isAlbum;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final g = groups[i];
        final count = '${g.songs.length} songs';
        return ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          leading: SongThumb(
            g.songs.first.squareThumb,
            width: 56,
            height: 56,
            radius: isAlbum ? 6 : 28,
          ),
          title: Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            g.subtitle.isEmpty ? count : '${g.subtitle} • $count',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => LocalGroupPage(group: g)),
          ),
        );
      },
    );
  }
}

/// The songs of one album or artist.
class LocalGroupPage extends StatelessWidget {
  const LocalGroupPage({super.key, required this.group});

  final LocalGroup group;

  @override
  Widget build(BuildContext context) {
    final songs = group.songs;
    return Scaffold(
      appBar: AppBar(title: Text(group.title)),
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: () => playback.playFrom(songs, 0),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Play all'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => playback.playShuffled(songs),
                  icon: const Icon(Icons.shuffle_rounded),
                  label: const Text('Shuffle'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: songs.length,
              itemBuilder: (context, i) => SongTile(
                song: songs[i],
                onTap: () => playback.playFrom(songs, i),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
