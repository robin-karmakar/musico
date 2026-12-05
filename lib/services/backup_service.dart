import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';

class RestoreResult {
  RestoreResult(this.favorites, this.playlists) : error = null;
  RestoreResult.failed(this.error)
      : favorites = 0,
        playlists = 0;

  final int favorites;
  final int playlists;
  final String? error;
}

class BackupService {
  static const _channel = MethodChannel('my_music/backup');
  static const _lastKey = 'last_backup_ms';

  static Future<DateTime?> lastBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_lastKey);
      return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  static Future<String> _build() async {
    final data = <String, dynamic>{
      'app': 'MUSICO',
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      ...userLibrary.toBackup(),
      'history': history.toBackup(),
      'localOrder': await localLibrary.orderIds(),
    };
    return jsonEncode(data);
  }

  /// Opens Android's "save file" screen. Returns true if the file was saved.
  static Future<bool> save() async {
    try {
      final d = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final name = 'musico_backup_${d.year}-${two(d.month)}-${two(d.day)}.json';
      final ok = await _channel.invokeMethod<bool>('saveFile', {
            'name': name,
            'text': await _build(),
          }) ??
          false;
      if (ok) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_lastKey, DateTime.now().millisecondsSinceEpoch);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android's "choose file" screen and merges the backup into the app.
  /// Returns null if no file was chosen.
  static Future<RestoreResult?> restore() async {
    String? text;
    try {
      text = await _channel.invokeMethod<String>('openFile');
    } catch (_) {
      return RestoreResult.failed('Could not open the file chooser.');
    }
    if (text == null) return null;

    try {
      final data = jsonDecode(text) as Map<String, dynamic>;
      if (data['app'] != 'MUSICO') {
        return RestoreResult.failed('This is not a MUSICO backup file.');
      }
      final r = userLibrary.importBackup(data);
      history.importBackup(data['history'] as Map<String, dynamic>?);
      await localLibrary.importOrder(
        (data['localOrder'] as List?)?.whereType<String>().toList(),
      );
      return RestoreResult(r.favorites, r.playlists);
    } catch (_) {
      return RestoreResult.failed('This file could not be read.');
    }
  }
}