import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/song.dart';
import '../pages/artist_page.dart';
import '../utils.dart';
import 'common.dart';
import 'playlist_dialogs.dart';

/// ⋮ menu: Play next / Add to queue / Add to playlist / Go to artist
/// (+ optional Remove).
class SongMenuButton extends StatelessWidget {
  const SongMenuButton(
    this.song, {
    super.key,
    this.onRemove,
    this.removeLabel = 'Remove',
  });

  final Song song;
  final VoidCallback? onRemove;
  final String removeLabel;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'More options',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (v) {
        switch (v) {
          case 'next':
            playback.playNext(song);
          case 'queue':
            playback.addToQueue(song);
          case 'playlist':
            showAddToPlaylistSheet(context, song);
          case 'artist':
            openArtist(context, song);
          case 'remove':
            onRemove?.call();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'next',
          child: Row(children: [
            Icon(Icons.playlist_play_rounded),
            SizedBox(width: 12),
            Text('Play next'),
          ]),
        ),
        const PopupMenuItem(
          value: 'queue',
          child: Row(children: [
            Icon(Icons.queue_rounded),
            SizedBox(width: 12),
            Text('Add to queue'),
          ]),
        ),
        const PopupMenuItem(
          value: 'playlist',
          child: Row(children: [
            Icon(Icons.playlist_add_rounded),
            SizedBox(width: 12),
            Text('Add to playlist'),
          ]),
        ),
        const PopupMenuItem(
          value: 'artist',
          child: Row(children: [
            Icon(Icons.person_outline_rounded),
            SizedBox(width: 12),
            Text('Go to artist'),
          ]),
        ),
        if (onRemove != null)
          PopupMenuItem(
            value: 'remove',
            child: Row(children: [
              const Icon(Icons.delete_outline_rounded),
              const SizedBox(width: 12),
              Text(removeLabel),
            ]),
          ),
      ],
    );
  }
}

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.trailing,
  });

  final Song song;
  final VoidCallback onTap;

  /// Replaces the default [heart + menu] buttons.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Rebuilds only when the current song changes (not on every player event).
    return ValueListenableBuilder<String?>(
      valueListenable: playback.currentIdNotifier,
      builder: (context, currentId, _) {
        final isCurrent = currentId == song.id;
        return ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
          leading: SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SongThumb(song.squareThumb, width: 56, height: 56, radius: 6),
                if (isCurrent) const _PlayingOverlay(),
              ],
            ),
          ),
          title: Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isCurrent ? cs.secondary : null,
            ),
          ),
          subtitle: Text(
            song.seconds > 0
                ? '${song.author} • ${fmt(song.duration)}'
                : song.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: trailing ??
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [FavButton(song), SongMenuButton(song)],
              ),
        );
      },
    );
  }
}

class _PlayingOverlay extends StatelessWidget {
  const _PlayingOverlay();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ColoredBox(
          color: Colors.black54,
          child: Center(
            child: playback.busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    playback.playing
                        ? Icons.graphic_eq_rounded
                        : Icons.pause_rounded,
                    color: Colors.white,
                  ),
          ),
        ),
      ),
    );
  }
}