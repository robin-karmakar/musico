import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../controllers/playback_controller.dart';
import '../models/song.dart';
import '../utils.dart';
import '../widgets/art_color.dart';
import '../widgets/common.dart';
import '../widgets/queue_sheet.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/song_tile.dart';
import 'artist_page.dart';

void openNowPlaying(BuildContext context) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (_, __, ___) => const NowPlayingPage(),
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}

class NowPlayingPage extends StatelessWidget {
  const NowPlayingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        final song = playback.current;
        if (song == null) return const Scaffold();
        return _NowPlayingBody(song: song);
      },
    );
  }
}

class _NowPlayingBody extends StatelessWidget {
  const _NowPlayingBody({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      // Gradient tinted with the colors of this song's artwork.
      body: ArtGradient(
        imageUrl: song.thumb,
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      iconSize: 34,
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        'Now playing',
                        textAlign: TextAlign.center,
                        style: tt.titleMedium,
                      ),
                    ),
                    ListenableBuilder(
                      listenable: sleepTimer,
                      builder: (context, _) => IconButton(
                        icon: Icon(
                          sleepTimer.active
                              ? Icons.bedtime_rounded
                              : Icons.bedtime_outlined,
                        ),
                        color: sleepTimer.active ? cs.secondary : null,
                        tooltip: 'Sleep timer',
                        onPressed: () => showSleepTimerSheet(context),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.queue_music_rounded),
                      tooltip: 'Queue',
                      onPressed: () => showQueueSheet(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: _Player(song: song),
                      ),
                      const SizedBox(height: 16),
                      const _BelowPlayer(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Artwork, title, seek bar and controls.
class _Player extends StatelessWidget {
  const _Player({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      children: [
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 32,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: SongThumb(song.thumb, radius: 24),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => openArtist(context, song),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        song.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FavButton(song, size: 30),
            SongMenuButton(song),
          ],
        ),
        const SizedBox(height: 12),
        const SeekBar(),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              iconSize: 28,
              tooltip: 'Shuffle',
              icon: const Icon(Icons.shuffle_rounded),
              color: playback.shuffle ? cs.secondary : cs.onSurfaceVariant,
              onPressed: playback.toggleShuffle,
            ),
            IconButton(
              iconSize: 42,
              tooltip: 'Previous',
              icon: const Icon(Icons.skip_previous_rounded),
              onPressed: playback.previous,
            ),
            const PlayPauseButton(size: 44, filled: true),
            IconButton(
              iconSize: 42,
              tooltip: 'Next',
              icon: const Icon(Icons.skip_next_rounded),
              onPressed: playback.next,
            ),
            IconButton(
              iconSize: 28,
              tooltip: 'Repeat',
              icon: Icon(
                playback.repeat == Repeat.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
              ),
              color: playback.repeat == Repeat.off
                  ? cs.onSurfaceVariant
                  : cs.secondary,
              onPressed: playback.cycleRepeat,
            ),
          ],
        ),
      ],
    );
  }
}

/// Under the player: when the song is played from a playlist, a bar lets the
/// user choose between the playlist's songs and "More like this".
class _BelowPlayer extends StatefulWidget {
  const _BelowPlayer();

  @override
  State<_BelowPlayer> createState() => _BelowPlayerState();
}

class _BelowPlayerState extends State<_BelowPlayer> {
  /// 0 = playlist, 1 = more like this. Starts on the playlist when the song
  /// is played from one.
  int _choice = playback.sourcePlaylist != null ? 0 : 1;
  int? _applied;

  @override
  void dispose() {
    playback.setSuggestionsWanted(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([playback, userLibrary]),
      builder: (context, _) {
        final playlist = playback.sourcePlaylist;
        final tab = playlist == null ? 1 : _choice;

        // Suggestions are fetched only while "More like this" is visible.
        if (tab != _applied) {
          _applied = tab;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) playback.setSuggestionsWanted(tab == 1);
          });
        }

        return Column(
          children: [
            if (playlist != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.queue_music_rounded),
                        label: Text('Playlist'),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.auto_awesome_rounded),
                        label: Text('More like this'),
                      ),
                    ],
                    selected: {tab},
                    onSelectionChanged: (s) => setState(() => _choice = s.first),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (tab == 0 && playlist != null)
              _PlaylistList(playlist: playlist)
            else
              const _Suggestions(),
          ],
        );
      },
    );
  }
}

/// The songs of the playlist that is playing.
class _PlaylistList extends StatefulWidget {
  const _PlaylistList({required this.playlist});

  final Playlist playlist;

  @override
  State<_PlaylistList> createState() => _PlaylistListState();
}

class _PlaylistListState extends State<_PlaylistList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final songs = widget.playlist.songs;

    // Show a window around the current song (all songs on request).
    final curIdx = songs.indexWhere((s) => s.id == playback.current?.id);
    final start = _all ? 0 : max(0, curIdx - 2);
    final end = _all ? songs.length : min(songs.length, start + 40);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Text(
            '${widget.playlist.name} · ${songs.length} songs',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 2, 24, 4),
          child: Text(
            'Playback stays inside this playlist.',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
        for (var i = start; i < end; i++)
          SongTile(
            song: songs[i],
            // Keeps the current shuffle setting; stays inside the playlist.
            onTap: () => playback.playPlaylist(widget.playlist, i),
          ),
        if (!_all && (start > 0 || end < songs.length))
          Center(
            child: TextButton(
              onPressed: () => setState(() => _all = true),
              child: Text('Show all ${songs.length} songs'),
            ),
          ),
      ],
    );
  }
}

/// "More like this" list shown under the player.
class _Suggestions extends StatelessWidget {
  const _Suggestions();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    'More like this',
                    style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 12),
                  if (playback.loadingSuggestions)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (!playback.loadingSuggestions && playback.suggestions.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'No suggestions found for this song.',
                        style:
                            tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                    TextButton(
                      onPressed: playback.retrySuggestions,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else
              for (final s in playback.suggestions)
                SongTile(song: s, onTap: () => playback.playSuggestion(s)),
          ],
        );
      },
    );
  }
}

class SeekBar extends StatefulWidget {
  const SeekBar({super.key});

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    // Also rebuilds when playback state changes (e.g. after a restore).
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) => StreamBuilder<Duration>(
        stream: playback.player.positionStream,
        builder: (context, snap) {
          final total = playback.player.duration ??
              playback.current?.duration ??
              Duration.zero;
          final maxMs = total.inMilliseconds.toDouble();
          // After a restore, show where the song was left off.
          final pos = playback.resumePosition ?? playback.player.position;
          final posMs = pos.inMilliseconds.toDouble();
          final value =
              (_drag ?? posMs).clamp(0.0, maxMs > 0 ? maxMs : 1.0).toDouble();
          return Column(
            children: [
              Slider(
                value: value,
                max: maxMs > 0 ? maxMs : 1.0,
                onChanged: maxMs > 0 ? (v) => setState(() => _drag = v) : null,
                onChangeEnd: (v) {
                  playback.seekTo(Duration(milliseconds: v.toInt()));
                  setState(() => _drag = null);
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(fmt(Duration(milliseconds: value.toInt()))),
                    Text(fmt(total)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}