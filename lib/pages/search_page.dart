import 'package:flutter/material.dart';
import '../services/link_intake.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/song_tile.dart';
import 'artist_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Rebuild when the field gains/loses focus (shows/hides suggestions).
    _focus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit(String q) {
    _focus.unfocus();
    // A pasted YouTube link plays directly instead of being searched.
    if (looksLikeYoutubeLink(q)) {
      handleSharedText(q);
      return;
    }
    searchState.search(q);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              'Search songs',
              style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onChanged: searchState.onQueryChanged,
              onSubmitted: _submit,
              decoration: InputDecoration(
                hintText: 'Song or artist name',
                filled: true,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _ctrl,
                  builder: (context, v, _) => v.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _ctrl.clear();
                            searchState.onQueryChanged('');
                            searchState.reset();
                          },
                        ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([searchState, userLibrary]),
              builder: (context, _) => _body(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    // 1. Suggestions while typing
    if (_focus.hasFocus && searchState.suggestions.isNotEmpty) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          for (final s in searchState.suggestions)
            ListTile(
              leading: const Icon(Icons.search_rounded),
              title: Text(s),
              trailing: IconButton(
                tooltip: 'Use this text',
                icon: const Icon(Icons.north_west_rounded),
                onPressed: () {
                  _ctrl.value = TextEditingValue(
                    text: s,
                    selection: TextSelection.collapsed(offset: s.length),
                  );
                  searchState.onQueryChanged(s);
                },
              ),
              onTap: () {
                _ctrl.text = s;
                _submit(s);
              },
            ),
        ],
      );
    }

    // 2. Loading
    if (searchState.searching) {
      return const Center(child: CircularProgressIndicator());
    }

    // 3. Nothing searched yet: recent searches or a hint
    if (!searchState.searched) {
      if (userLibrary.recents.isEmpty) {
        return const EmptyState(
          icon: Icons.library_music_rounded,
          title: 'Find your favorite songs',
          subtitle:
              'Search by song or artist name, then tap a song to play it. Similar songs will show up under the player.',
        );
      }
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent searches',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: userLibrary.clearRecents,
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          for (final q in userLibrary.recents)
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: Text(q),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => userLibrary.removeRecent(q),
              ),
              onTap: () {
                _ctrl.text = q;
                _submit(q);
              },
            ),
        ],
      );
    }

    // 4. No results
    if (searchState.results.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No results found',
        subtitle: 'Try a different name or spelling.',
      );
    }

    // 5. Results (first row = artists found in these results)
    final results = searchState.results;
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: results.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _artistsRow(context);
        final s = results[i - 1];
        return SongTile(
          song: s,
          // Plays this song, then similar songs (suggestions) follow.
          // To play the whole result list in order instead, use:
          //   playback.playFrom(results, i - 1)
          onTap: () => playback.playSingle(s),
        );
      },
    );
  }

  /// Distinct uploaders found in the results, as tappable chips.
  Widget _artistsRow(BuildContext context) {
    final byChannel = <String, dynamic>{};
    for (final s in searchState.results) {
      if (s.channelId.isNotEmpty) byChannel.putIfAbsent(s.channelId, () => s);
    }
    final artists = byChannel.values.take(8).toList();
    if (artists.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              'Artists',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: artists.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final song = artists[i];
                return ActionChip(
                  avatar: const Icon(Icons.person_rounded, size: 18),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      song.author as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onPressed: () => openArtist(context, song),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}