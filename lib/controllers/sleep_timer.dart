import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_state.dart';

class SleepTimer extends ChangeNotifier {
  Timer? _timer;
  Timer? _ticker;
  DateTime? _endsAt;
  bool _endOfSong = false;
  String? _songId;

  bool get active => _endsAt != null || _endOfSong;
  bool get isEndOfSong => _endOfSong;

  Duration get remaining {
    final end = _endsAt;
    if (end == null) return Duration.zero;
    final d = end.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  /// Stop playback after [d].
  void startAfter(Duration d) {
    _clear();
    _endsAt = DateTime.now().add(d);
    _timer = Timer(d, _fire);
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => notifyListeners(),
    );
    notifyListeners();
    showMessage('Sleep timer set for ${d.inMinutes} minutes');
  }

  /// Stop playback when the current song ends.
  void startEndOfSong() {
    final song = playback.current;
    if (song == null) {
      showMessage('Play a song first');
      return;
    }
    _clear();
    _endOfSong = true;
    _songId = song.id;
    notifyListeners();
    showMessage('Playback will stop after this song');
  }

  void cancel() {
    if (!active) return;
    _clear();
    notifyListeners();
    showMessage('Sleep timer turned off');
  }

  /// Called by the player when a different song starts.
  void onSongChanged(String id) {
    if (_endOfSong && id != _songId) {
      _clear();
      notifyListeners();
    }
  }

  /// Called by the player when a song finishes.
  /// Returns true if playback should stop instead of continuing.
  bool consumeEndOfSong() {
    if (!_endOfSong) return false;
    _clear();
    notifyListeners();
    showMessage('Sleep timer: playback stopped');
    return true;
  }

  Future<void> _fire() async {
    _clear();
    notifyListeners();
    final p = playback.player;
    // Fade out over ~3 seconds, then pause.
    for (var i = 9; i >= 0; i--) {
      await p.setVolume(i / 10);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await p.pause();
    await p.setVolume(1);
    showMessage('Sleep timer: playback stopped');
  }

  void _clear() {
    _timer?.cancel();
    _ticker?.cancel();
    _timer = null;
    _ticker = null;
    _endsAt = null;
    _endOfSong = false;
    _songId = null;
  }
}