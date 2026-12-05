import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

class PlayEntry {
  PlayEntry(this.song, this.at);

  final Song song;
  final DateTime at;
}

class HistoryController extends ChangeNotifier {
  SharedPreferences? _prefs;

  /// Newest first, max 20 different songs (used by Home).
  List<Song> recent = [];

  /// Every play, newest first, max 100 (used by the Play history page).
  List<PlayEntry> log = [];

  final Map<String, int> _counts = {};
  final Map<String, Song> _songs = {};

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    for (final raw in _prefs!.getStringList('recent_songs') ?? const <String>[]) {
      try {
        recent.add(Song.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList('play_stats') ?? const <String>[]) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final song = Song.fromJson(m['song'] as Map<String, dynamic>);
        _songs[song.id] = song;
        _counts[song.id] = (m['count'] as num).toInt();
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList('play_log') ?? const <String>[]) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        log.add(PlayEntry(
          Song.fromJson(m['song'] as Map<String, dynamic>),
          DateTime.fromMillisecondsSinceEpoch((m['at'] as num).toInt()),
        ));
      } catch (_) {}
    }
  }

  /// Most played songs first.
  List<Song> get topSongs {
    final ids = _counts.keys.toList()
      ..sort((a, b) => _counts[b]!.compareTo(_counts[a]!));
    return ids.take(10).map((id) => _songs[id]!).toList();
  }

  int countOf(String id) => _counts[id] ?? 0;

  /// Called every time a song starts playing.
  void recordPlay(Song s) {
    recent.removeWhere((x) => x.id == s.id);
    recent.insert(0, s);
    if (recent.length > 20) recent = recent.sublist(0, 20);

    final now = DateTime.now();
    final repeated = log.isNotEmpty &&
        log.first.song.id == s.id &&
        now.difference(log.first.at) < const Duration(seconds: 10);
    if (!repeated) {
      log.insert(0, PlayEntry(s, now));
      if (log.length > 100) log = log.sublist(0, 100);
    }

    _counts[s.id] = (_counts[s.id] ?? 0) + 1;
    _songs[s.id] = s;
    _trimStats();

    notifyListeners();
    _save();
  }

  void clear() {
    recent = [];
    log = [];
    _counts.clear();
    _songs.clear();
    notifyListeners();
    _save();
  }

  // ───────────── Backup ─────────────

  Map<String, dynamic> toBackup() => {
        'recent': recent.map((s) => s.toJson()).toList(),
        'stats': _counts.keys
            .where(_songs.containsKey)
            .map((id) => {'song': _songs[id]!.toJson(), 'count': _counts[id]})
            .toList(),
        'log': log
            .map((e) => {
                  'song': e.song.toJson(),
                  'at': e.at.millisecondsSinceEpoch,
                })
            .toList(),
      };

  /// Adds the history of a backup file. Nothing that is already here is lost.
  void importBackup(Map<String, dynamic>? m) {
    if (m == null) return;

    final seen = {
      for (final e in log) '${e.song.id}@${e.at.millisecondsSinceEpoch}',
    };
    for (final raw in (m['log'] as List? ?? const [])) {
      try {
        final item = raw as Map<String, dynamic>;
        final song = Song.fromJson(item['song'] as Map<String, dynamic>);
        final at =
            DateTime.fromMillisecondsSinceEpoch((item['at'] as num).toInt());
        if (seen.add('${song.id}@${at.millisecondsSinceEpoch}')) {
          log.add(PlayEntry(song, at));
        }
      } catch (_) {}
    }
    log.sort((a, b) => b.at.compareTo(a.at));
    if (log.length > 100) log = log.sublist(0, 100);

    for (final raw in (m['stats'] as List? ?? const [])) {
      try {
        final item = raw as Map<String, dynamic>;
        final song = Song.fromJson(item['song'] as Map<String, dynamic>);
        final count = (item['count'] as num).toInt();
        if (count > (_counts[song.id] ?? 0)) _counts[song.id] = count;
        _songs[song.id] = song;
      } catch (_) {}
    }
    _trimStats();

    final backupRecent = <Song>[];
    for (final raw in (m['recent'] as List? ?? const [])) {
      try {
        backupRecent.add(Song.fromJson(raw as Map<String, dynamic>));
      } catch (_) {}
    }
    final out = <Song>[];
    final ids = <String>{};
    for (final e in log) {
      if (out.length >= 20) break;
      if (ids.add(e.song.id)) out.add(e.song);
    }
    for (final s in [...backupRecent, ...recent]) {
      if (out.length >= 20) break;
      if (ids.add(s.id)) out.add(s);
    }
    recent = out;

    notifyListeners();
    _save();
  }

  /// Keep the stored stats small: at most 200 songs.
  void _trimStats() {
    if (_counts.length <= 200) return;
    final ids = _counts.keys.toList()
      ..sort((a, b) => _counts[a]!.compareTo(_counts[b]!));
    for (final id in ids.take(_counts.length - 200)) {
      _counts.remove(id);
      _songs.remove(id);
    }
  }

  Future<void> _save() async {
    await _prefs?.setStringList(
      'recent_songs',
      recent.map((s) => jsonEncode(s.toJson())).toList(),
    );
    await _prefs?.setStringList(
      'play_stats',
      _counts.keys
          .where(_songs.containsKey)
          .map((id) => jsonEncode({
                'song': _songs[id]!.toJson(),
                'count': _counts[id],
              }))
          .toList(),
    );
    await _prefs?.setStringList(
      'play_log',
      log
          .map((e) => jsonEncode({
                'song': e.song.toJson(),
                'at': e.at.millisecondsSinceEpoch,
              }))
          .toList(),
    );
  }
}