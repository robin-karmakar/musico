import 'package:flutter/material.dart';

import '../app_state.dart';
import '../controllers/history_controller.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

String _dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear play history?'),
        content: const Text(
          'Your play history, recently played and most played songs will be '
          'removed. Favorites and playlists are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) history.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Play history'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'clear') _confirmClear(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'clear', child: Text('Clear history')),
            ],
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: ListenableBuilder(
        listenable: history,
        builder: (context, _) {
          final log = history.log;
          if (log.isEmpty) {
            return const EmptyState(
              icon: Icons.history_rounded,
              title: 'Nothing played yet',
              subtitle: 'The last 100 songs you play will be listed here.',
            );
          }

          final rows = <Object>[];
          String? lastLabel;
          for (final e in log) {
            final label = _dayLabel(e.at);
            if (label != lastLabel) {
              rows.add(label);
              lastLabel = label;
            }
            rows.add(e);
          }

          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final row = rows[i];
              if (row is String) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(
                    row,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                );
              }
              final e = row as PlayEntry;
              return SongTile(
                song: e.song,
                onTap: () => playback.playSingle(e.song),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TimeOfDay.fromDateTime(e.at).format(context),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    SongMenuButton(e.song),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}