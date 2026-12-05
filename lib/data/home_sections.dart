class FeedSection {
  const FeedSection(this.key, this.title, this.query);

  final String key;
  final String title;
  final String query;
}

/// The first section also feeds "Quick picks" for new users.
const feedSections = <FeedSection>[
  FeedSection('trending', 'Trending songs for you', 'trending songs'),
  FeedSection('bangla', 'Bangla hits', 'bangla hit songs'),
  FeedSection('hindi', 'Hindi hits', 'hindi new songs'),
  FeedSection('chill', 'Chill & lo-fi', 'lofi chill songs'),
  FeedSection('party', 'Party mix', 'party songs'),
];