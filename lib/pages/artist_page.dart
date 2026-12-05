import 'package:flutter/material.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart'
    show ChannelId, PlaylistId, VideoId;

import '../app_state.dart';
import '../models/song.dart';
import '../widgets/art_theme.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

/// Opens the artist page for the channel that uploaded [song].
void openArtist(BuildContext context, Song song) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ArtistPage(
        name: song.author,
        channelId: song.channelId,
        fromSongId: song.id,
      ),
    ),
  );
}

class ArtistPage extends StatefulWidget {
  const ArtistPage({
    super.key,
    required this.name,
    required this.channelId,
    this.fromSongId,
  });

  final String name;

  /// May be empty for songs saved before this feature existed.
  final String channelId;
  final String? fromSongId;

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  String _name = '';
  String? _logo;
  List<Song>? _popular;
  List<Song>? _latest;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _load();
  }

  bool _isSong(Song s) => s.looksLikeSong;

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _popular = null;
      _latest = null;
    });
    try {
      var channelId = widget.channelId;
      if (channelId.isEmpty) {
        final songId = widget.fromSongId;
        if (songId == null) throw Exception('Unknown channel');
        final video = await youtube.videos.get(VideoId(songId));
        channelId = video.channelId.value;
      }

      final popularF = _loadPopular(channelId);
      final latestF = _loadLatest(channelId);
      _loadInfo(channelId); // fills in the picture and name when ready

      final popular = await popularF;
      final latest = await latestF;
      final seen = popular.map((s) => s.id).toSet();
      final latestOnly = latest.where((s) => !seen.contains(s.id)).toList();

      if (!mounted) return;
      setState(() {
        _popular = popular;
        _latest = latestOnly;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _loadInfo(String channelId) async {
    try {
      final c = await youtube.channels.get(ChannelId(channelId));
      if (!mounted) return;
      setState(() {
        _name = c.title;
        _logo = c.logoUrl;
      });
    } catch (_) {}
  }

  /// Search results from this channel only.
  Future<List<Song>> _loadPopular(String channelId) async {
    try {
      final res = await youtube.search.search(widget.name);
      return res
          .where((v) => v.channelId.value == channelId)
          .map(Song.fromVideo)
          .where(_isSong)
          .take(10)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Newest uploads (a channel's uploads playlist is "UU" + channel id).
  Future<List<Song>> _loadLatest(String channelId) async {
    try {
      if (!channelId.startsWith('UC')) return [];
      final uploads = PlaylistId('UU${channelId.substring(2)}');
      final videos =
          await youtube.playlists.getVideos(uploads).take(40).toList();
      return videos.map(Song.fromVideo).where(_isSong).take(25).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = Builder(builder: _content);
    final logo = _logo;
    // Re-color the page with the artist's picture once it is known.
    return logo == null ? page : ArtTheme(imageUrl: logo, child: page);
  }

  Widget _content(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final popular = _popular;
    final latest = _latest;
    final all = [...?popular, ...?latest];
    final logo = _logo;

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            text,
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        );

    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 230,
            flexibleSpace: FlexibleSpaceBar(
              centerTitle: true,
              title: Text(
                _name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [cs.primaryContainer, cs.surface],
                  ),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 76),
                    child: CircleAvatar(
                      radius: 56,
                      backgroundColor: cs.surfaceContainerHighest,
                      backgroundImage: logo == null ? null : NetworkImage(logo),
                      child: logo == null
                          ? const Icon(Icons.person_rounded, size: 56)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_failed)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load this artist',
                    subtitle: 'Check your connection and try again.',
                  ),
                  FilledButton.tonal(
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            )
          else if (popular == null || latest == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (all.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.music_off_rounded,
                title: 'No songs found',
                subtitle: 'We could not find any songs for this artist.',
              ),
            )
          else
            SliverList(
              delegate: SliverChildListDelegate([
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () => playback.playFrom(all, 0),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Play all'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () => playback.playShuffled(all),
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('Shuffle'),
                      ),
                    ],
                  ),
                ),
                if (popular.isNotEmpty) ...[
                  header('Popular'),
                  for (var i = 0; i < popular.length; i++)
                    SongTile(
                      song: popular[i],
                      onTap: () => playback.playSingle(popular[i]),
                    ),
                ],
                if (latest.isNotEmpty) ...[
                  header('Latest uploads'),
                  for (var i = 0; i < latest.length; i++)
                    SongTile(
                      song: latest[i],
                      onTap: () => playback.playSingle(latest[i]),
                    ),
                ],
                const SizedBox(height: 16),
              ]),
            ),
        ],
      ),
    );
  }
}