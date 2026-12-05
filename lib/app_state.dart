import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'controllers/history_controller.dart';
import 'controllers/home_feed.dart';
import 'controllers/library_controller.dart';
import 'controllers/local_library.dart';
import 'controllers/playback_controller.dart';
import 'controllers/search_state.dart';
import 'controllers/sleep_timer.dart';
import 'services/audio_handler.dart';

/// Shared YouTube client. Replaced by [resetYoutube] when YouTube starts
/// refusing requests (a fresh client often fixes it).
YoutubeExplode youtube = YoutubeExplode();

void resetYoutube() {
  try {
    youtube.close();
  } catch (_) {}
  youtube = YoutubeExplode();
}

/// App-wide objects, created in main().
late final LibraryController userLibrary;
late final HistoryController history;
late final HomeFeed homeFeed;
late final PlaybackController playback;
late final SearchState searchState;
late final SleepTimer sleepTimer;
late final MusicAudioHandler audioHandler;
late final LocalLibrary localLibrary;

/// Selected bottom tab: 0 = Home, 1 = Search, 2 = Library.
final rootTab = ValueNotifier<int>(0);

/// Short messages shown as snack bars by RootPage.
final _messages = StreamController<String>.broadcast();
Stream<String> get messageStream => _messages.stream;

void showMessage(String text) {
  if (!_messages.isClosed) _messages.add(text);
}
