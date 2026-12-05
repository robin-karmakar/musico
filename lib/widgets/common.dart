import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/song.dart';

class SongThumb extends StatelessWidget {
  const SongThumb(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.radius = 12,
  });

  final String url;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF1E1E1E);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          // Decode at the size we show it, not the full image: less memory.
          memCacheWidth: width == null ? null : (width! * dpr).round(),
          fadeInDuration: const Duration(milliseconds: 120),
          placeholder: (_, __) => const ColoredBox(color: bg),
          errorWidget: (_, __, ___) => const ColoredBox(
            color: bg,
            child: Center(child: Icon(Icons.music_note_rounded)),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: cs.primaryContainer,
              child: Icon(icon, size: 44, color: cs.onPrimaryContainer),
            ),
            const SizedBox(height: 20),
            Text(title, style: tt.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton({super.key, required this.size, this.filled = false});

  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        if (playback.busy) {
          return SizedBox(
            width: size + 20,
            height: size + 20,
            child: Padding(
              padding: EdgeInsets.all(size * 0.35),
              child: const CircularProgressIndicator(strokeWidth: 3),
            ),
          );
        }
        final icon = Icon(
          playback.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        );
        final tip = playback.playing ? 'Pause' : 'Play';
        if (filled) {
          return IconButton.filled(
            iconSize: size,
            tooltip: tip,
            onPressed: playback.togglePlay,
            icon: icon,
            style: IconButton.styleFrom(padding: EdgeInsets.all(size * 0.3)),
          );
        }
        return IconButton(
          iconSize: size,
          tooltip: tip,
          onPressed: playback.togglePlay,
          icon: icon,
        );
      },
    );
  }
}

class FavButton extends StatelessWidget {
  const FavButton(this.song, {super.key, this.size = 24});

  final Song song;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: userLibrary,
      builder: (context, _) {
        final fav = userLibrary.isFav(song);
        return IconButton(
          iconSize: size,
          tooltip: fav ? 'Remove from favorites' : 'Add to favorites',
          icon: Icon(
            fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: fav ? Colors.redAccent : null,
          ),
          onPressed: () => userLibrary.toggleFav(song),
        );
      },
    );
  }
}