import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/moods.dart';
import '../models/song.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

/// Cached results, so reopening a mood is instant.
final _moodCache = <String, List<Song>>{};

class MoodPage extends StatefulWidget {
  const MoodPage({super.key, required this.mood});

  final Mood mood;

  @override
  State<MoodPage> createState() => _MoodPageState();
}

class _MoodPageState extends State<MoodPage> {
  List<Song>? _songs;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _songs = _moodCache[widget.mood.name];
    if (_songs == null) _load();
  }

  void _retry() {
    setState(() {
      _songs = null;
      _failed = false;
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await youtube.search.search(widget.mood.query);
      final list =
          res.map(Song.fromVideo).where((s) => s.looksLikeSong).toList();
      if (!mounted) return;
      if (list.isNotEmpty) _moodCache[widget.mood.name] = list;
      setState(() {
        _songs = list;
        _failed = list.isEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _songs = [];
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mood = widget.mood;
    final songs = _songs;

    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 160,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                mood.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [mood.color, cs.surface],
                  ),
                ),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 72, 24, 0),
                    child: Icon(mood.icon, size: 64, color: Colors.white54),
                  ),
                ),
              ),
            ),
          ),
          if (songs == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_failed)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load songs',
                    subtitle: 'Check your connection and try again.',
                  ),
                  FilledButton.tonal(
                    onPressed: _retry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => SongTile(
                  song: songs[i],
                  onTap: () => playback.playSingle(songs[i]),
                ),
                childCount: songs.length,
              ),
            ),
          ],
        ],
      ),
    );
  }
}