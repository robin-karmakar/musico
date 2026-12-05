import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../models/song.dart';

class HomeFeed extends ChangeNotifier {
  SharedPreferences? _prefs;

  final Map<String, List<Song>> _sections = {};
  final Map<String, int> _fetchedAt = {};
  final Map<String, String> _queries = {};
  final Set<String> _requested = {};
  final Set<String> _loading = {};

  /// Sections are fetched one at a time, never in parallel.
  Future<void> _queue = Future<void>.value();

  static const _maxAge = Duration(hours: 6);

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    const prefix = 'feed_songs_';
    for (final k in _prefs!.getKeys().where((k) => k.startsWith(prefix))) {
      final key = k.substring(prefix.length);
      final list = <Song>[];
      for (final raw in _prefs!.getStringList(k) ?? const <String>[]) {
        try {
          list.add(Song.fromJson(jsonDecode(raw) as Map<String, dynamic>));
        } catch (_) {}
      }
      if (list.isNotEmpty) _sections[key] = list;
      _fetchedAt[key] = _prefs!.getInt('feed_time_$key') ?? 0;
    }
  }

  List<Song> songsFor(String key) => _sections[key] ?? const <Song>[];
  bool isLoading(String key) => _loading.contains(key);

  /// Loads a section if it is missing or older than 6 hours.
  void ensure(String key, String query) {
    _queries[key] = query;
    if (!_requested.add(key)) return;
    final age = DateTime.now().millisecondsSinceEpoch - (_fetchedAt[key] ?? 0);
    if (_sections.containsKey(key) && age < _maxAge.inMilliseconds) return;
    _loading.add(key);
    _queue = _queue.then((_) => _fetch(key, query));
  }

  /// Pull-to-refresh: reload every section that is on screen.
  Future<void> refreshAll() async {
    for (final e in _queries.entries) {
      _requested.add(e.key);
      _loading.add(e.key);
      _queue = _queue.then((_) => _fetch(e.key, e.value));
    }
    notifyListeners();
    await _queue;
  }

  Future<void> _fetch(String key, String query) async {
    try {
      final res = await youtube.search.search(query);
      final list = res
          .map(Song.fromVideo)
          .where((s) => s.looksLikeSong)
          .take(20)
          .toList();
      if (list.isNotEmpty) {
        _sections[key] = list;
        _fetchedAt[key] = DateTime.now().millisecondsSinceEpoch;
        await _prefs?.setStringList(
          'feed_songs_$key',
          list.map((s) => jsonEncode(s.toJson())).toList(),
        );
        await _prefs?.setInt('feed_time_$key', _fetchedAt[key]!);
      }
    } catch (e) {
      debugPrint('[mm] feed $key failed: $e');
    }
    _loading.remove(key);
    notifyListeners();
    // Be gentle with YouTube between requests.
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}