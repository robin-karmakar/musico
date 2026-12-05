import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/home_sections.dart';
import '../models/song.dart';
import 'common.dart';
import 'song_tile.dart';

class QuickPicksSection extends StatefulWidget {
  const QuickPicksSection({super.key});

  @override
  State<QuickPicksSection> createState() => _QuickPicksSectionState();
}

class _QuickPicksSectionState extends State<QuickPicksSection> {
  final _pages = PageController(viewportFraction: 0.92);

  @override
  void initState() {
    super.initState();
    final first = feedSections.first;
    homeFeed.ensure(first.key, first.query);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<Song> _build() {
    final seen = <String>{};
    final out = <Song>[];
    void add(Iterable<Song> list) {
      for (final s in list) {
        if (out.length >= 12) return;
        if (seen.add(s.id)) out.add(s);
      }
    }

    add(history.topSongs.take(6));
    add(history.recent.take(6));
    add(homeFeed.songsFor(feedSections.first.key));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([history, homeFeed]),
      builder: (context, _) {
        final songs = _build();
        if (songs.isEmpty) {
          return homeFeed.isLoading(feedSections.first.key)
              ? const _QuickSkeleton()
              : const SizedBox.shrink();
        }
        final pageCount = (songs.length / 4).ceil();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick picks',
                      style: tt.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => playback.playFrom(songs, 0),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Play all'),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 4 * 64 + 8,
              child: PageView.builder(
                controller: _pages,
                padEnds: false,
                itemCount: pageCount,
                itemBuilder: (context, p) {
                  final start = p * 4;
                  final end = min(start + 4, songs.length);
                  return Column(
                    children: [
                      for (var i = start; i < end; i++)
                        _QuickRow(
                          song: songs[i],
                          onTap: () => playback.playSingle(songs[i]),
                        ),
                    ],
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

class _QuickRow extends StatelessWidget {
  const _QuickRow({required this.song, required this.onTap});

  final Song song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 64,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              SongThumb(song.squareThumb, width: 52, height: 52, radius: 6),
              const SizedBox(width: 14),
              Expanded(
                child: ValueListenableBuilder<String?>(
                  valueListenable: playback.currentIdNotifier,
                  builder: (context, id, _) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: id == song.id ? cs.secondary : null,
                        ),
                      ),
                      Text(
                        song.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SongMenuButton(song),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickSkeleton extends StatelessWidget {
  const _QuickSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        children: [
          for (var i = 0; i < 4; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  _Box(width: 52, height: 52, radius: 6),
                  SizedBox(width: 14),
                  Expanded(child: _Box(width: double.infinity, height: 36)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.width, required this.height, this.radius = 8});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}