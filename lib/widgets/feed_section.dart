import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/home_sections.dart';
import 'song_card.dart';

/// Section title + any content below it.
class HomeSection extends StatelessWidget {
  const HomeSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// A Home section that loads its songs (one at a time) when it first appears.
class FeedSectionRow extends StatefulWidget {
  const FeedSectionRow({super.key, required this.section});

  final FeedSection section;

  @override
  State<FeedSectionRow> createState() => _FeedSectionRowState();
}

class _FeedSectionRowState extends State<FeedSectionRow> {
  @override
  void initState() {
    super.initState();
    homeFeed.ensure(widget.section.key, widget.section.query);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: homeFeed,
      builder: (context, _) {
        final songs = homeFeed.songsFor(widget.section.key);
        if (songs.isEmpty) {
          return homeFeed.isLoading(widget.section.key)
              ? const _SectionSkeleton()
              : const SizedBox.shrink();
        }
        return HomeSection(
          title: widget.section.title,
          child: SongCardRow(songs: songs),
        );
      },
    );
  }
}

class _SectionSkeleton extends StatelessWidget {
  const _SectionSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget box(double w, double h) => SizedBox(
          width: w,
          height: h,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          box(180, 24),
          const SizedBox(height: 12),
          Row(
            children: [
              box(200, 112),
              const SizedBox(width: 12),
              box(120, 112),
            ],
          ),
        ],
      ),
    );
  }
}