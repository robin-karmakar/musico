import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class Song {
  const Song({
    required this.id,
    required this.title,
    required this.author,
    required this.seconds,
    this.channelId = '',
    this.localUri = '',
    this.album = '',
    this.albumId = 0,
  });

  final String id;
  final String title;
  final String author;
  final int seconds;

  /// YouTube channel of the uploader (empty for older saved songs).
  final String channelId;

  /// For songs stored on the phone: where the audio file is (content://...).
  final String localUri;
  final String album;
  final int albumId;

  static const localArtScheme = 'localart://';

  bool get isLocal => localUri.isNotEmpty;

  /// Android media id of a phone song (its id is "local:<mediaId>").
  int get mediaId => int.tryParse(id.replaceFirst('local:', '')) ?? 0;

  String get thumb => isLocal
      ? '$localArtScheme$mediaId/$albumId'
      : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

  /// 16:9 thumbnail without black bars; cropped square it shows the art well.
  String get squareThumb =>
      isLocal ? thumb : 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  /// Picture shown in the system notification.
  String get artUri =>
      isLocal ? 'content://media/external/audio/albumart/$albumId' : thumb;

  Duration get duration => Duration(seconds: seconds);

  /// Rejects clearly non-song videos (very short clips, long mixes/streams).
  /// Videos with unknown length are kept.
  bool get looksLikeSong => seconds == 0 || (seconds >= 45 && seconds <= 1200);

  factory Song.fromVideo(Video v) => Song(
    id: v.id.value,
    title: v.title,
    author: v.author,
    seconds: v.duration?.inSeconds ?? 0,
    channelId: v.channelId.value,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'seconds': seconds,
    'channelId': channelId,
    'localUri': localUri,
    'album': album,
    'albumId': albumId,
  };

  factory Song.fromJson(Map<String, dynamic> j) => Song(
    id: j['id'] as String,
    title: j['title'] as String,
    author: j['author'] as String,
    seconds: (j['seconds'] as num?)?.toInt() ?? 0,
    channelId: (j['channelId'] as String?) ?? '',
    localUri: (j['localUri'] as String?) ?? '',
    album: (j['album'] as String?) ?? '',
    albumId: (j['albumId'] as num?)?.toInt() ?? 0,
  );
}

class Playlist {
  Playlist({required this.id, required this.name, List<Song>? songs})
    : songs = songs ?? [];

  final String id;
  String name;
  final List<Song> songs;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'songs': songs.map((s) => s.toJson()).toList(),
  };

  factory Playlist.fromJson(Map<String, dynamic> j) => Playlist(
    id: j['id'] as String,
    name: j['name'] as String,
    songs: (j['songs'] as List)
        .map((e) => Song.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
