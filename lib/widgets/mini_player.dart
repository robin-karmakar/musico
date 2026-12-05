import 'package:flutter/material.dart';

import '../app_state.dart';
import '../pages/now_playing_page.dart';
import 'common.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        final song = playback.current;
        if (song == null) return const SizedBox.shrink();
        final tt = Theme.of(context).textTheme;

        return Material(
          color: const Color(0xFF1F1F1F),
          child: InkWell(
            onTap: () => openNowPlaying(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    children: [
                      SongThumb(
                        song.squareThumb,
                        width: 48,
                        height: 48,
                        radius: 6,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              song.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodySmall
                                  ?.copyWith(color: const Color(0xFFAAAAAA)),
                            ),
                          ],
                        ),
                      ),
                      const PlayPauseButton(size: 30),
                      IconButton(
                        tooltip: 'Next',
                        icon: const Icon(Icons.skip_next_rounded),
                        iconSize: 30,
                        onPressed: playback.next,
                      ),
                    ],
                  ),
                ),
                RepaintBoundary(
                  child: StreamBuilder<Duration>(
                    stream: playback.player.positionStream,
                    builder: (context, snap) {
                      final total = playback.player.duration ?? song.duration;
                      // After a restore, show where the song was left off.
                      final pos =
                          playback.resumePosition ?? playback.player.position;
                      final v = total.inMilliseconds > 0
                          ? (pos.inMilliseconds / total.inMilliseconds)
                              .clamp(0.0, 1.0)
                          : 0.0;
                      return LinearProgressIndicator(
                        value: v,
                        minHeight: 2,
                        color: Colors.white,
                        backgroundColor: Colors.white12,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}