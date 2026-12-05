import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/song.dart';
import 'common.dart';
import 'playlist_dialogs.dart';

class SongCard extends StatelessWidget {
  const SongCard({super.key, required this.song, required this.onTap});

  final Song song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      width: 200,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: () => showAddToPlaylistSheet(context, song),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: SongThumb(song.thumb, width: 200, radius: 12),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String?>(
              valueListenable: playback.currentIdNotifier,
              builder: (context, id, _) => Text(
                song.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tt.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: id == song.id ? cs.secondary : null,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              song.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontally scrolling row of [SongCard]s.
class SongCardRow extends StatelessWidget {
  const SongCardRow({super.key, required this.songs});

  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: songs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SongCard(
          song: songs[i],
          onTap: () => playback.playSingle(songs[i]),
        ),
      ),
    );
  }
}