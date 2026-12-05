import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_state.dart';
import '../models/song.dart';

/// An album or an artist: a title and its songs.
class LocalGroup {
  LocalGroup(this.title, this.subtitle, this.songs);

  final String title;
  final String subtitle;
  final List<Song> songs;
}

/// Music stored on the phone (found through Android's media database).
class LocalLibrary extends ChangeNotifier {
  static const _channel = MethodChannel('my_music/local');
  static const _orderKey = 'local_order';

  bool granted = false;
  bool loading = false;
  bool scanned = false;
  String? error;

  List<Song> songs = [];
  List<LocalGroup> albums = [];
  List<LocalGroup> artists = [];

  SharedPreferences? _prefs;

  /// Checks the permission (without asking) and scans if it is already given.
  Future<void> check() async {
    try {
      granted = await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      granted = false;
    }
    notifyListeners();
    if (granted && !scanned && !loading) await scan();
  }

  /// Shows Android's permission dialog.
  Future<void> requestAccess() async {
    try {
      granted = await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
    if (granted) await scan();
  }

  Future<void> scan() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final raw =
          await _channel.invokeMethod<List<dynamic>>('querySongs') ?? const [];
      final track = <String, int>{};
      final list = <Song>[];
      for (final e in raw) {
        final m = Map<String, dynamic>.from(e as Map);
        final mediaId = (m['id'] as num).toInt();
        final id = 'local:$mediaId';
        list.add(
          Song(
            id: id,
            title: _clean(m['title'], 'Unknown title'),
            author: _artist(m['artist']),
            seconds: ((m['durationMs'] as num?) ?? 0).toInt() ~/ 1000,
            localUri: m['uri'] as String,
            album: _clean(m['album'], ''),
            albumId: ((m['albumId'] as num?) ?? 0).toInt(),
          ),
        );
        track[id] = ((m['track'] as num?) ?? 0).toInt();
      }
      _sortByTitle(list);
      _group(list, track);

      // The user's own order (if any): saved songs first in that order,
      // new songs after them in A-Z order.
      final saved = _prefs?.getStringList(_orderKey) ?? const <String>[];
      if (saved.isNotEmpty) {
        final pos = {for (var i = 0; i < saved.length; i++) saved[i]: i};
        list.sort((a, b) {
          final pa = pos[a.id];
          final pb = pos[b.id];
          if (pa != null && pb != null) return pa.compareTo(pb);
          if (pa != null) return -1;
          if (pb != null) return 1;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      }
      songs = list;
      scanned = true;
    } catch (e) {
      error = 'Could not read the music on this phone.';
      debugPrint('[mm] local scan failed: $e');
    }
    loading = false;
    notifyListeners();
  }

  /// Moves a song in the "Songs" list and remembers the new order.
  /// Moves a song in the "Songs" list and remembers the new order.
  void reorderSongs(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = songs.removeAt(oldIndex);
    songs.insert(newIndex, item);
    notifyListeners();
    _prefs?.setStringList(_orderKey, songs.map((s) => s.id).toList());
    playback.onListChanged('dev');
  }

  /// Back to A-Z order.
  void resetOrder() {
    _prefs?.remove(_orderKey);
    _sortByTitle(songs);
    notifyListeners();
    playback.onListChanged('dev');
  }

  void _sortByTitle(List<Song> list) {
    list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  }

  String _clean(Object? v, String fallback) {
    final s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? fallback : s;
  }

  String _artist(Object? v) {
    final s = _clean(v, 'Unknown artist');
    return s == '<unknown>' ? 'Unknown artist' : s;
  }

  void _group(List<Song> list, Map<String, int> track) {
    final byAlbum = <int, List<Song>>{};
    final byArtist = <String, List<Song>>{};
    for (final s in list) {
      byAlbum.putIfAbsent(s.albumId, () => []).add(s);
      byArtist.putIfAbsent(s.author, () => []).add(s);
    }

    albums =
        byAlbum.values.map((group) {
          group.sort((a, b) => (track[a.id] ?? 0).compareTo(track[b.id] ?? 0));
          final artistNames = group.map((s) => s.author).toSet();
          return LocalGroup(
            group.first.album.isEmpty ? 'Unknown album' : group.first.album,
            artistNames.length == 1 ? artistNames.first : 'Various artists',
            group,
          );
        }).toList()..sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );

    artists =
        byArtist.entries.map((e) => LocalGroup(e.key, '', e.value)).toList()
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
  }

  Future<List<String>> orderIds() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs?.getStringList(_orderKey) ?? const <String>[];
  }

  Future<void> importOrder(List<String>? ids) async {
    if (ids == null || ids.isEmpty) return;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setStringList(_orderKey, ids);
    if (!scanned) return;
    final pos = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    songs.sort((a, b) {
      final pa = pos[a.id];
      final pb = pos[b.id];
      if (pa != null && pb != null) return pa.compareTo(pb);
      if (pa != null) return -1;
      if (pb != null) return 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    notifyListeners();
  }
}
