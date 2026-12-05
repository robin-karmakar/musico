import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/home_sections.dart';
import '../data/moods.dart';
import '../widgets/feed_section.dart';
import '../widgets/quick_picks.dart';
import '../widgets/song_card.dart';
import 'mood_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear listening history?'),
        content: const Text(
          'Your recently played and top songs will be removed. '
          'Favorites and playlists are not affected.',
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
    return ListenableBuilder(
      listenable: history,
      builder: (context, _) {
        final recent = history.recent;

        // Built lazily: a section starts loading only when it scrolls near.
        final entries = <Widget Function(BuildContext)>[
          (c) => _Header(onClear: () => _confirmClear(c)),
          (c) => const QuickPicksSection(),
          if (recent.isNotEmpty)
            (c) => HomeSection(
                  title: 'Listen again',
                  child: SongCardRow(songs: recent),
                ),
          for (final s in feedSections) (c) => FeedSectionRow(section: s),
        ];

        return RefreshIndicator(
          onRefresh: homeFeed.refreshAll,
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: entries.length,
            itemBuilder: (c, i) => entries[i](c),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4B3A5E), Color(0xFF1B2733), Colors.black],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top + 8, bottom: 20),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/app_icon.png',
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Image.asset(
                        'assets/images/wordmark.png',
                        height: 30,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Search',
                    icon: const Icon(Icons.search_rounded),
                    iconSize: 28,
                    onPressed: () => rootTab.value = 1,
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'clear') onClear();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'clear',
                        child: Text('Clear listening history'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: moods.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final m = moods[i];
                  return ActionChip(
                    label: Text(m.name),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MoodPage(mood: m),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}