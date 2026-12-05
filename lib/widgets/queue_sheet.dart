import 'package:flutter/material.dart';

import '../app_state.dart';
import '../utils.dart';
import 'common.dart';

void showQueueSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      builder: (context, scroll) => _QueueView(scroll: scroll),
    ),
  );
}

class _QueueView extends StatelessWidget {
  const _QueueView({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        final current = playback.current;
        final queued = playback.queued;
        final rest = playback.restCount;
        final base = playback.index + 1;
        final listName = playback.sourcePlaylist?.name ?? 'the current list';

        return ReorderableListView.builder(
          scrollController: scroll,
          buildDefaultDragHandles: false,
          itemCount: queued.length,
          onReorder: playback.reorderUpcoming,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Now playing', style: tt.titleMedium),
              ),
              if (current != null)
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  leading:
                      SongThumb(current.thumb, width: 72, height: 42, radius: 8),
                  title: Text(
                    current.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: cs.secondary,
                    ),
                  ),
                  subtitle: Text(current.author, maxLines: 1),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your queue (${queued.length})',
                        style: tt.titleMedium,
                      ),
                    ),
                    if (queued.isNotEmpty)
                      TextButton(
                        onPressed: playback.clearQueued,
                        child: const Text('Clear'),
                      ),
                  ],
                ),
              ),
              if (queued.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Text(
                    'Nothing queued. Use the ⋮ menu on any song and choose '
                    '"Play next" or "Add to queue".',
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          footer: rest > 0
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Text(
                    'After your queue, $rest more songs from $listName will play.',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                )
              : null,
          itemBuilder: (context, i) {
            final item = queued[i];
            return ListTile(
              key: ObjectKey(item),
              contentPadding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
              onTap: () => playback.playAt(base + i),
              leading:
                  SongThumb(item.song.thumb, width: 72, height: 42, radius: 8),
              title: Text(
                item.song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                item.song.seconds > 0
                    ? '${item.song.author} • ${fmt(item.song.duration)}'
                    : item.song.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Remove from queue',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => playback.removeFromQueue(base + i),
                  ),
                  ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.drag_handle_rounded),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}