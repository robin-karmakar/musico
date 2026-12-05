import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../models/song.dart';

class LibraryController extends ChangeNotifier {
  SharedPreferences? _prefs;

  List<Song> favorites = [];
  List<String> recents = [];
  List<Playlist> playlists = [];

  // ── Storage ──

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    recents = _prefs!.getStringList('recents') ?? [];
    favorites = _decode(_prefs!.getStringList('favorites'), Song.fromJson);
    playlists = _decode(_prefs!.getStringList('playlists'), Playlist.fromJson);
  }

  List<T> _decode<T>(
    List<String>? raw,
    T Function(Map<String, dynamic>) parse,
  ) {
    final out = <T>[];
    for (final item in raw ?? const <String>[]) {
      try {
        out.add(parse(jsonDecode(item) as Map<String, dynamic>));
      } catch (_) {
        // skip corrupt entries
      }
    }
    return out;
  }

  Future<void> _save(String key, List<String> value) async {
    await _prefs?.setStringList(key, value);
  }

  Future<void> _saveFavorites() => _save(
        'favorites',
        favorites.map((e) => jsonEncode(e.toJson())).toList(),
      );

  Future<void> _savePlaylists() => _save(
        'playlists',
        playlists.map((e) => jsonEncode(e.toJson())).toList(),
      );

  // ── Favorites ──

  bool isFav(Song s) => favorites.any((f) => f.id == s.id);

  void toggleFav(Song s) {
    if (isFav(s)) {
      favorites.removeWhere((f) => f.id == s.id);
      showMessage('Removed from favorites');
    } else {
      favorites.insert(0, s);
      showMessage('Added to favorites');
    }
    notifyListeners();
    _saveFavorites();
  }
  void reorderFavorites(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = favorites.removeAt(oldIndex);
    favorites.insert(newIndex, item);
    notifyListeners();
    _saveFavorites();
    playback.onListChanged('fav');
  } 

  // ── Recent searches ──

  void addRecent(String q) {
    recents.remove(q);
    recents.insert(0, q);
    if (recents.length > 8) recents = recents.sublist(0, 8);
    _save('recents', recents);
    notifyListeners();
  }

  void removeRecent(String q) {
    recents.remove(q);
    _save('recents', recents);
    notifyListeners();
  }

  void clearRecents() {
    recents = [];
    _save('recents', recents);
    notifyListeners();
  }

  // ── Playlists ──

  Playlist createPlaylist(String name) {
    final p = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
    );
    playlists.insert(0, p);
    notifyListeners();
    _savePlaylists();
    return p;
  }

  /// Creates a playlist that already contains [songs] (used by the importer).
  Playlist importPlaylist(String name, List<Song> songs) {
    final p = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      songs: List.of(songs),
    );
    playlists.insert(0, p);
    notifyListeners();
    _savePlaylists();
    return p;
  }

  void renamePlaylist(Playlist p, String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    p.name = n;
    notifyListeners();
    _savePlaylists();
  }

  void deletePlaylist(Playlist p) {
    playlists.removeWhere((x) => x.id == p.id);
    notifyListeners();
    _savePlaylists();
    playback.onPlaylistDeleted(p.id);
    showMessage('Playlist deleted');
  }

  bool addToPlaylist(Playlist p, Song s) {
    if (p.songs.any((x) => x.id == s.id)) {
      showMessage('Already in "${p.name}"');
      return false;
    }
    p.songs.add(s);
    notifyListeners();
    _savePlaylists();
    playback.onPlaylistChanged(p);
    showMessage('Added to "${p.name}"');
    return true;
  }

  void removeFromPlaylist(Playlist p, Song s) {
    p.songs.removeWhere((x) => x.id == s.id);
    notifyListeners();
    _savePlaylists();
    playback.onPlaylistChanged(p);
    showMessage('Removed from "${p.name}"');
  }

  void reorderPlaylist(Playlist p, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = p.songs.removeAt(oldIndex);
    p.songs.insert(newIndex, item);
    notifyListeners();
    _savePlaylists();
    // If this playlist is playing, the songs still to come follow the new order.
    playback.onPlaylistChanged(p);
  }
  
  // ── Backup ──

  Map<String, dynamic> toBackup() => {
        'favorites': favorites.map((e) => e.toJson()).toList(),
        'playlists': playlists.map((e) => e.toJson()).toList(),
        'searches': recents,
      };

  List<T> _parseMaps<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) parse,
  ) {
    final out = <T>[];
    for (final item in (raw as List? ?? const [])) {
      try {
        out.add(parse(item as Map<String, dynamic>));
      } catch (_) {}
    }
    return out;
  }

  /// Adds the contents of a backup file. Nothing that is already here is removed.
  ({int favorites, int playlists}) importBackup(Map<String, dynamic> m) {
    final favBefore = favorites.length;
    final backupFavs = _parseMaps(m['favorites'], Song.fromJson);
    final favIds = backupFavs.map((s) => s.id).toSet();
    favorites = [
      ...backupFavs,
      ...favorites.where((s) => !favIds.contains(s.id)),
    ];

    var playlistsAdded = 0;
    for (final bp in _parseMaps(m['playlists'], Playlist.fromJson)) {
      final i = playlists.indexWhere((p) => p.id == bp.id);
      if (i < 0) {
        playlists.add(bp);
        playlistsAdded++;
      } else {
        final have = playlists[i].songs.map((s) => s.id).toSet();
        for (final s in bp.songs) {
          if (have.add(s.id)) playlists[i].songs.add(s);
        }
      }
    }

    final searches =
        (m['searches'] as List?)?.whereType<String>().toList() ?? <String>[];
    final merged = <String>[...recents];
    for (final q in searches) {
      if (!merged.contains(q)) merged.add(q);
    }
    recents = merged.take(8).toList();

    notifyListeners();
    _saveFavorites();
    _savePlaylists();
    _save('recents', recents);

    return (
      favorites: favorites.length - favBefore,
      playlists: playlistsAdded,
    );
  }  
}