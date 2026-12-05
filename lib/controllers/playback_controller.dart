import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The library also has a class called Playlist; ours (models/song.dart) is used.
import 'package:youtube_explode_dart/youtube_explode_dart.dart' hide Playlist;

import '../app_state.dart';
import '../models/song.dart';

enum Repeat { off, all, one }

/// One entry of the play queue.
/// [manual] = added by the user via "Play next" / "Add to queue".
class QueueItem {
  QueueItem(this.song, {this.manual = false});

  final Song song;
  final bool manual;
}

/// Stream links resolved in advance for a song that is about to play.
class _Prefetched {
  _Prefetched(this.urls) : at = DateTime.now();

  final List<Uri> urls;
  final DateTime at;

  /// YouTube links expire after a few hours; keep ours for 20 minutes only.
  bool get fresh => DateTime.now().difference(at) < const Duration(minutes: 20);
}

class PlaybackController extends ChangeNotifier {
  PlaybackController() {
    player.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      _buffering =
          s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed &&
          !_completedHandled &&
          !loading) {
        _completedHandled = true;
        _onCompleted();
      }
      // Remember the position whenever playback is paused.
      if (_wasPlaying && !playing) _saveSoon();
      _wasPlaying = playing;
      notifyListeners();
    });
    player.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace st) {
        if (!_resolving) {
          showMessage('Playback problem. Please try again.');
        }
      },
    );
    // While playing, save the position every few seconds.
    Timer.periodic(const Duration(seconds: 8), (_) {
      if (playing) _saveNow();
    });
  }

  // Smaller start buffer = playback begins sooner.
  final player = AudioPlayer(
    audioLoadConfiguration: AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        bufferForPlaybackDuration: const Duration(milliseconds: 500),
        bufferForPlaybackAfterRebufferDuration: const Duration(seconds: 2),
      ),
    ),
  );

  final _rng = Random();

  /// Id of the song being played; lists use it to highlight the current song
  /// without rebuilding on every player event.
  final currentIdNotifier = ValueNotifier<String?>(null);

  /// YouTube clients to try, in order.
  final _clients = <YoutubeApiClient>[
    YoutubeApiClient.androidSdkless,
    YoutubeApiClient.androidVr,
  ];

  // Queue
  List<QueueItem> _queue = [];
  int _index = -1;
  final List<QueueItem> _history = [];

  /// Set while playing from a playlist. Playback then stays inside that
  /// playlist: no autoplay of other songs when it ends.
  String? _sourcePlaylistId;
  String? _syncKey;

  /// With shuffle on, the next song is chosen in advance (so it can be
  /// prepared) and "Next" then plays exactly that song.
  int? _shufflePick;

  // Modes / state
  bool shuffle = false;
  Repeat repeat = Repeat.off;
  bool playing = false;
  bool loading = false;
  bool _buffering = false;
  bool _resolving = false;
  bool _completedHandled = false;
  bool _wasPlaying = false;
  int _playToken = 0;

  // Saved session (resume where you left off)
  SharedPreferences? _prefs;
  Timer? _saveTimer;

  /// True after a restore: the song is shown but not loaded into the player
  /// yet. Pressing play loads it and jumps to [_restoredPosition].
  bool _needsLoad = false;
  Duration _restoredPosition = Duration.zero;
  Duration? _startAt;

  // Prefetch of the next song's stream links
  final Map<String, _Prefetched> _prefetched = {};
  String? _prefetching;
  Future<void>? _prefetchFuture;

  // Suggestions ("More like this") - loaded only when needed.
  List<Song> suggestions = [];
  bool loadingSuggestions = false;
  bool _suggestionsWanted = false; // true while "More like this" is visible
  String? _suggestionsFor; // id of the song the list belongs to
  int _suggestToken = 0;
  final Map<String, List<Song>> _suggestionCache = {};

  List<QueueItem> get queue => _queue;
  int get index => _index;
  Song? get current =>
      (_index >= 0 && _index < _queue.length) ? _queue[_index].song : null;
  List<QueueItem> get upcoming => (_index >= 0 && _index + 1 <= _queue.length)
      ? _queue.sublist(_index + 1)
      : <QueueItem>[];
  bool get busy => loading || _buffering;

  /// Songs the user queued ("Play next" / "Add to queue"). They always sit
  /// right after the current song.
  List<QueueItem> get queued => upcoming.takeWhile((q) => q.manual).toList();

  /// How many more songs of the current list follow the queued ones.
  int get restCount => upcoming.length - queued.length;

  /// The playlist being played, if playback was started from one.
  Playlist? get sourcePlaylist {
    final id = _sourcePlaylistId;
    if (id == null) return null;
    for (final p in userLibrary.playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Where a restored (not yet loaded) song was left off, or where a resumed
  /// song is about to start. Null in all other cases.
  Duration? get resumePosition {
    if (_needsLoad) return _restoredPosition;
    return loading ? _startAt : null;
  }

  /// Seeks. Before the first play after a restore it only moves the saved
  /// position (the song is not loaded yet).
  Future<void> seekTo(Duration position) async {
    if (_needsLoad) {
      _restoredPosition = position;
      notifyListeners();
      _saveSoon();
      return;
    }
    await player.seek(position);
  }

  // ───────────── Saved session ─────────────

  /// Restores the queue, current song, position, shuffle and repeat from the
  /// last run. Playback does NOT start by itself.
  Future<void> restoreSession() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString('session');
      if (raw == null) return;
      final m = jsonDecode(raw) as Map<String, dynamic>;

      final items = (m['queue'] as List).map((e) {
        final item = e as Map<String, dynamic>;
        return QueueItem(
          Song.fromJson(item['song'] as Map<String, dynamic>),
          manual: item['manual'] as bool? ?? false,
        );
      }).toList();
      final idx = (m['index'] as num).toInt();
      if (items.isEmpty || idx < 0 || idx >= items.length) return;

      _queue = items;
      _index = idx;
      shuffle = m['shuffle'] as bool? ?? false;
      final r = (m['repeat'] as num?)?.toInt() ?? 0;
      repeat = Repeat.values[max(0, min(r, Repeat.values.length - 1))];

      // Still playing from the same playlist (if it still exists)?
      final pid = m['playlistId'] as String?;
      _sourcePlaylistId =
          (pid != null && userLibrary.playlists.any((p) => p.id == pid))
          ? pid
          : null;
      _syncKey = m['syncKey'] as String?;
      var pos = Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0);
      final song = items[idx].song;
      // Nearly finished or just started: begin from the start.
      if (pos < const Duration(seconds: 2) ||
          (song.seconds > 0 &&
              pos > song.duration - const Duration(seconds: 5))) {
        pos = Duration.zero;
      }
      _restoredPosition = pos;
      _needsLoad = true;
      currentIdNotifier.value = song.id;
      notifyListeners();
    } catch (e) {
      debugPrint('[mm] restore failed: $e');
    }
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () => _saveNow());
  }

  Future<void> _saveNow({Duration? position}) async {
    final prefs = _prefs;
    if (prefs == null || _queue.isEmpty || _index < 0) return;

    final pos =
        position ??
        (_needsLoad
            ? _restoredPosition
            : (loading ? Duration.zero : player.position));

    // Very long queues: keep a window of 200 songs around the current one.
    var start = 0;
    if (_queue.length > 200) start = max(0, _index - 20);
    final end = min(_queue.length, start + 200);

    final data = {
      'queue': _queue
          .sublist(start, end)
          .map((q) => {'song': q.song.toJson(), 'manual': q.manual})
          .toList(),
      'index': _index - start,
      'positionMs': pos.inMilliseconds,
      'shuffle': shuffle,
      'repeat': repeat.index,
      'playlistId': _sourcePlaylistId,
      'syncKey': _syncKey,
    };
    try {
      await prefs.setString('session', jsonEncode(data));
    } catch (_) {}
  }

  // ───────────── Start playback ─────────────

  Future<void> _start(
    List<Song> list,
    int index, {
    String? playlistId,
    String? syncKey,
    required bool shuffleMode,
  }) async {
    // Songs the user queued ("Play next" / "Add to queue") are kept: they play
    // right after the song that is started now, then the rest of the list.
    final queued = <QueueItem>[];
    if (_index >= 0 && _index < _queue.length) {
      final startId = list[index].id;
      for (final q in _queue.sublist(_index + 1)) {
        if (q.manual && q.song.id != startId) queued.add(q);
      }
    }

    final items = list.map((s) => QueueItem(s)).toList();
    items.insertAll(index + 1, queued);

    _queue = items;
    _index = index;
    _sourcePlaylistId = playlistId;
    _syncKey = syncKey;
    shuffle = shuffleMode;
    _shufflePick = null;
    _history.clear();
    await _loadAndPlay();
  }

  /// Plays [list] in order, starting at [index]. [syncKey] ('fav' or 'dev')
  /// makes the queue follow that list if the user reorders it later.
  Future<void> playFrom(List<Song> list, int index, {String? syncKey}) =>
      _start(list, index, shuffleMode: false, syncKey: syncKey);

  Future<void> playSingle(Song song) => playFrom([song], 0);

  Future<void> playShuffled(List<Song> list, {String? syncKey}) async {
    if (list.isEmpty) return;
    await _start(
      list,
      _rng.nextInt(list.length),
      shuffleMode: true,
      syncKey: syncKey,
    );
  }

  /// Plays a playlist. Playback stays inside the playlist, and the queue
  /// follows the playlist's order (also when it is changed later).
  /// [shuffle] null = keep the current shuffle setting.
  Future<void> playPlaylist(Playlist p, int index, {bool? shuffle}) async {
    if (p.songs.isEmpty) return;
    final i = max(0, min(index, p.songs.length - 1));
    await _start(
      p.songs,
      i,
      playlistId: p.id,
      shuffleMode: shuffle ?? this.shuffle,
    );
  }

  Future<void> playPlaylistShuffled(Playlist p) async {
    if (p.songs.isEmpty) return;
    await playPlaylist(p, _rng.nextInt(p.songs.length), shuffle: true);
  }

  /// Play a song suggested under the current one: it is inserted right
  /// after the current song, so the rest of the queue stays intact.
  Future<void> playSuggestion(Song song) async {
    final item = QueueItem(song);
    if (_queue.isEmpty || _index < 0) {
      _queue = [item];
      _index = 0;
    } else {
      _history.add(_queue[_index]);
      _queue.insert(_index + 1, item);
      _index++;
    }
    _shufflePick = null;
    await _loadAndPlay();
  }

  Future<void> playAt(int i) async {
    if (i < 0 || i >= _queue.length) return;
    if (_index >= 0 && _index < _queue.length) _history.add(_queue[_index]);
    _index = i;
    _shufflePick = null;
    await _loadAndPlay();
  }

  // ───────────── Playlist changes ─────────────

  /// Called when a playlist is edited. If it is the one being played, the
  /// songs still to come follow its new order straight away.
  void _rebuildQueueFrom(
    List<Song> songs, {
    required bool keepCurrentIfMissing,
  }) {
    if (_queue.isEmpty || _index < 0) return;

    final curItem = _queue[_index];
    // Songs the user added with "Play next" / "Add to queue" stay where they are.
    final manualUpcoming = _queue
        .sublist(_index + 1)
        .where((q) => q.manual)
        .toList();

    final items = songs.map((s) => QueueItem(s)).toList();
    var i = items.indexWhere((q) => q.song.id == curItem.song.id);
    if (i < 0) {
      if (!keepCurrentIfMissing) return;
      // The playing song was removed from the list: let it finish first.
      items.insert(0, curItem);
      i = 0;
    } else {
      items[i] = curItem;
    }
    items.insertAll(i + 1, manualUpcoming);

    _queue = items;
    _index = i;
    _shufflePick = null;
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  /// Called when a playlist is edited. If it is the one being played, the
  /// songs still to come follow its new order straight away.
  void onPlaylistChanged(Playlist p) {
    if (_sourcePlaylistId != p.id) return;
    _rebuildQueueFrom(p.songs, keepCurrentIfMissing: true);
  }

  /// Called when Favorites ('fav') or the phone's songs ('dev') are reordered.
  void onListChanged(String key) {
    if (_syncKey != key) return;
    final songs = key == 'fav'
        ? userLibrary.favorites
        : key == 'dev'
        ? localLibrary.songs
        : null;
    if (songs == null) return;
    _rebuildQueueFrom(songs, keepCurrentIfMissing: false);
  }

  void onPlaylistDeleted(String id) {
    if (_sourcePlaylistId != id) return;
    _sourcePlaylistId = null;
    notifyListeners();
    _saveSoon();
  }

  // ───────────── Queue editing ─────────────

  /// Insert right after the current song.
  void playNext(Song song) {
    if (_queue.isEmpty || _index < 0) {
      playFrom([song], 0);
      return;
    }
    _queue.insert(_index + 1, QueueItem(song, manual: true));
    _shufflePick = null;
    showMessage('Will play next');
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  /// Insert after the songs the user already queued (before the rest).
  void addToQueue(Song song) {
    if (_queue.isEmpty || _index < 0) {
      playFrom([song], 0);
      return;
    }
    var i = _index + 1;
    while (i < _queue.length && _queue[i].manual) {
      i++;
    }
    _queue.insert(i, QueueItem(song, manual: true));
    _shufflePick = null;
    showMessage('Added to queue');
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  void removeFromQueue(int absoluteIndex) {
    if (absoluteIndex <= _index || absoluteIndex >= _queue.length) return;
    _queue.removeAt(absoluteIndex);
    _shufflePick = null;
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  /// Indexes are relative to the "up next" list (the songs after the current).
  void reorderUpcoming(int oldIndex, int newIndex) {
    final base = _index + 1;
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _queue.removeAt(base + oldIndex);
    _queue.insert(base + newIndex, item);
    _shufflePick = null;
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  void clearUpcoming() {
    if (_index + 1 < _queue.length) {
      _queue.removeRange(_index + 1, _queue.length);
      _shufflePick = null;
      notifyListeners();
      _saveSoon();
    }
  }

  /// Removes only the songs the user queued; the rest of the list stays.
  void clearQueued() {
    final n = queued.length;
    if (n == 0) return;
    _queue.removeRange(_index + 1, _index + 1 + n);
    _shufflePick = null;
    notifyListeners();
    _saveSoon();
  }

  // ───────────── Controls ─────────────

  void togglePlay() {
    // First play after a restore: load the saved song and jump to where
    // it stopped.
    if (_needsLoad) {
      _loadAndPlay(
        startAt: _restoredPosition > Duration.zero ? _restoredPosition : null,
      );
      return;
    }
    if (player.processingState == ProcessingState.completed) {
      _completedHandled = false;
      player.seek(Duration.zero);
      player.play();
    } else if (player.playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  /// Which queue index plays after the current song (null = queue is over).
  int? _computeNextIndex() {
    if (_queue.isEmpty || _index < 0) return null;
    // Songs chosen by the user always come first.
    if (_index + 1 < _queue.length && _queue[_index + 1].manual) {
      return _index + 1;
    }
    if (shuffle && _queue.length > 1) {
      final p = _shufflePick;
      if (p != null && p != _index && p >= 0 && p < _queue.length) return p;
      int n;
      do {
        n = _rng.nextInt(_queue.length);
      } while (n == _index);
      _shufflePick = n;
      return n;
    }
    if (_index + 1 < _queue.length) return _index + 1;
    if (repeat == Repeat.all) return 0;
    return null;
  }

  /// The song that will play next, if it is already known.
  Song? _peekNextSong() {
    final cur = current;
    if (cur == null) return null;
    final i = _computeNextIndex();
    if (i != null) return _queue[i].song;
    // Autoplay continues with a suggestion (never when playing a playlist).
    if (_sourcePlaylistId == null &&
        !cur.isLocal &&
        _suggestionsFor == cur.id &&
        suggestions.isNotEmpty) {
      return suggestions.first;
    }
    return null;
  }

  Future<void> next() async {
    if (_queue.isEmpty || _index < 0) return;
    final n = _computeNextIndex();
    if (n == null) {
      // Playing a playlist or songs from the phone: stay inside the list.
      if (_sourcePlaylistId != null || (current?.isLocal ?? false)) {
        showMessage(
          _sourcePlaylistId != null ? 'End of playlist' : 'End of list',
        );
        return;
      }
      // Queue finished: autoplay a suggested song.
      final cur = current;
      if (cur == null) return;
      if (_suggestionsFor != cur.id) await _loadSuggestions(cur);
      if (suggestions.isNotEmpty) await playSuggestion(suggestions.first);
      return;
    }
    _history.add(_queue[_index]);
    _index = n;
    _shufflePick = null;
    await _loadAndPlay();
  }

  Future<void> previous() async {
    if (_queue.isEmpty || _index < 0) return;
    if (!_needsLoad && player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
      return;
    }
    if (shuffle && _history.isNotEmpty) {
      final item = _history.removeLast();
      final i = _queue.indexOf(item);
      if (i >= 0) {
        _index = i;
      } else {
        await _loadAndPlay();
        return;
      }
    } else if (_index > 0) {
      _index--;
    } else if (repeat == Repeat.all) {
      _index = _queue.length - 1;
    } else {
      await _loadAndPlay(); // first song: start it again from the beginning
      return;
    }
    _shufflePick = null;
    await _loadAndPlay();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    _shufflePick = null;
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  void cycleRepeat() {
    repeat = Repeat.values[(repeat.index + 1) % Repeat.values.length];
    notifyListeners();
    _saveSoon();
    _schedulePrefetch();
  }

  void _onCompleted() {
    // Sleep timer "End of this song": stop here instead of continuing.
    if (sleepTimer.consumeEndOfSong()) return;
    if (repeat == Repeat.one) {
      _completedHandled = false;
      player.seek(Duration.zero);
      player.play();
    } else {
      next();
    }
  }

  // ───────────── Notification / headset buttons ─────────────

  MediaItem _mediaItem(Song song) => MediaItem(
    id: song.id,
    title: song.title,
    artist: song.author,
    duration: song.seconds > 0 ? song.duration : null,
    artUri: Uri.parse(song.artUri),
  );

  /// Play button of the notification / headset.
  void resume() {
    if (!player.playing) togglePlay();
  }

  /// Pause button of the notification / headset.
  void pausePlayback() => player.pause();

  /// The notification's close button was pressed: unload the song but
  /// remember where it stopped, so pressing play in the app continues from
  /// there. The position is saved immediately because the app window is
  /// closed right after this.
  Future<void> stopForNotification() async {
    if (_needsLoad || current == null) return;
    _restoredPosition = player.position;
    _needsLoad = true;
    await _saveNow(position: _restoredPosition);
    await player.stop();
    notifyListeners();
  }

  // ───────────── Loading a song ─────────────

  Future<void> _loadAndPlay({Duration? startAt}) async {
    final song = current;
    if (song == null) return;
    sleepTimer.onSongChanged(song.id);
    currentIdNotifier.value = song.id;
    final token = ++_playToken;
    _needsLoad = false;
    _startAt = startAt;
    loading = true;
    _resolving = true;
    audioHandler.mediaItem.add(_mediaItem(song)); // notification: new title
    notifyListeners();
    player.pause();
    audioHandler.refreshState();
    // Remember this song (and queue) right away.
    _saveNow(position: startAt ?? Duration.zero);
    try {
      final ok = await _resolveAndPlay(song, token);
      if (!ok && token == _playToken) {
        showMessage('Could not play this song. Try another one.');
      }
      // Suggestions are fetched only AFTER the song started, and only while
      // "More like this" is visible, so they never compete with playback.
      if (ok && token == _playToken && _suggestionsWanted) {
        _loadSuggestions(song);
      }
    } finally {
      if (token == _playToken) {
        loading = false;
        _resolving = false;
        _startAt = null;
        notifyListeners();
        audioHandler.refreshState();
      }
    }
  }

  /// Returns true on success (or when a newer request replaced this one).
  Future<bool> _resolveAndPlay(Song song, int token) async {
    final tag = _mediaItem(song);
    // Songs from the phone play straight from their file.
    if (song.isLocal) {
      return _playUrls([Uri.parse(song.localUri)], song, token, tag);
    }

    // 1) Links prepared in advance: the song starts almost instantly.
    if (_prefetching == song.id) {
      await _prefetchFuture; // already being prepared: just wait for it
      if (token != _playToken) return true;
    }
    final pre = _takePrefetched(song.id);
    if (pre != null) {
      if (await _playUrls(pre, song, token, tag)) return true;
      if (token != _playToken) return true;
      // The prepared links did not work (expired?): use the normal way.
    }

    // 2) Normal way.
    for (var attempt = 0; attempt < 2; attempt++) {
      if (await _tryClients(song, token, tag)) return true;
      if (token != _playToken) return true;
      // Everything failed: YouTube may be throttling this client. Start fresh.
      debugPrint('[mm] all clients failed for ${song.id}; resetting client');
      resetYoutube();
    }
    return false;
  }

  Future<bool> _tryClients(Song song, int token, MediaItem tag) async {
    for (final client in _clients) {
      final urls = await _candidateUrls(song, client);
      if (token != _playToken) return true;
      if (urls.isEmpty) continue;
      if (await _playUrls(urls, song, token, tag)) return true;
      if (token != _playToken) return true;
    }
    return false;
  }

  /// Tries each link until one plays. Muxed first (audio-only currently
  /// returns 403 on this setup).
  Future<bool> _playUrls(
    List<Uri> urls,
    Song song,
    int token,
    MediaItem tag,
  ) async {
    for (final url in urls) {
      if (token != _playToken) return true;
      try {
        await player.setAudioSource(
          AudioSource.uri(url, tag: tag),
          initialPosition: _startAt, // resume position after a restore
        );
        if (token != _playToken) return true;
        _completedHandled = false;
        final resuming = _startAt != null;
        player.play(); // don't await: completes only when the song ends
        if (!resuming) {
          try {
            history.recordPlay(song); // for Home; must never break playback
          } catch (_) {}
        }
        _schedulePrefetch(); // prepare the NEXT song in the background
        return true;
      } catch (e) {
        debugPrint('[mm] stream failed: $e');
      }
    }
    return false;
  }

  /// Stream links for [song] using one YouTube client (empty if it failed).
  Future<List<Uri>> _candidateUrls(Song song, YoutubeApiClient client) async {
    try {
      // Stream links expire, so they are fetched right before use.
      final manifest = await youtube.videos.streamsClient.getManifest(
        VideoId(song.id),
        ytClients: [client],
      );
      return <Uri>[
        if (manifest.muxed.isNotEmpty) manifest.muxed.withHighestBitrate().url,
        if (manifest.audioOnly.isNotEmpty)
          manifest.audioOnly.withHighestBitrate().url,
      ];
    } catch (e) {
      debugPrint('[mm] manifest failed: $e');
      return const <Uri>[];
    }
  }

  // ───────────── Preparing the next song ─────────────

  List<Uri>? _takePrefetched(String id) {
    final p = _prefetched.remove(id);
    return (p != null && p.fresh) ? p.urls : null;
  }

  /// Waits a few seconds (so the current song starts first), then prepares
  /// the next song.
  void _schedulePrefetch() {
    final token = _playToken;
    Future<void>.delayed(
      const Duration(seconds: 3),
      () => _prefetchNext(token),
    );
  }

  Future<void> _prefetchNext(int token) async {
    // Skip if the song changed meanwhile, or nothing needs preparing.
    if (token != _playToken || loading || _needsLoad || repeat == Repeat.one) {
      return;
    }
    final song = _peekNextSong();
    if (song == null || song.isLocal) return;
    final existing = _prefetched[song.id];
    if ((existing != null && existing.fresh) || _prefetching == song.id) return;

    _prefetching = song.id;
    final f = _doPrefetch(song);
    _prefetchFuture = f;
    await f;
  }

  Future<void> _doPrefetch(Song song) async {
    try {
      for (final client in _clients) {
        final urls = await _candidateUrls(song, client);
        if (urls.isEmpty) continue;
        _prefetched[song.id] = _Prefetched(urls);
        while (_prefetched.length > 4) {
          _prefetched.remove(_prefetched.keys.first);
        }
        debugPrint('[mm] prepared next song: ${song.title}');
        break;
      }
    } finally {
      _prefetching = null;
    }
  }

  // ───────────── Suggestions ─────────────

  /// Called by the Now Playing screen: true while "More like this" is visible.
  void setSuggestionsWanted(bool wanted) {
    _suggestionsWanted = wanted;
    if (wanted) ensureSuggestions();
  }

  void ensureSuggestions() {
    final song = current;
    if (song == null || _suggestionsFor == song.id) return;
    _loadSuggestions(song);
  }

  void retrySuggestions() {
    final song = current;
    if (song == null) return;
    _suggestionCache.remove(song.id);
    _loadSuggestions(song);
  }

  Future<void> _loadSuggestions(Song song) async {
    final token = ++_suggestToken;
    _suggestionsFor = song.id;

    if (song.isLocal) {
      suggestions = [];
      loadingSuggestions = false;
      notifyListeners();
      return;
    }

    final cached = _suggestionCache[song.id];
    if (cached != null) {
      suggestions = cached;
      loadingSuggestions = false;
      notifyListeners();
      _schedulePrefetch();
      return;
    }

    suggestions = [];
    loadingSuggestions = true;
    notifyListeners();

    var found = <Song>[];
    try {
      final video = await youtube.videos.get(VideoId(song.id));
      final related = await youtube.videos.getRelatedVideos(video);
      if (related != null) {
        found = related.map(Song.fromVideo).toList();
      }
    } catch (e) {
      debugPrint('[mm] related videos failed: $e');
    }

    if (found.isEmpty) {
      try {
        final res = await youtube.search.search('${song.author} songs');
        found = res.map(Song.fromVideo).toList();
      } catch (e) {
        debugPrint('[mm] suggestion search failed: $e');
      }
    }

    found = found
        .where((s) => s.id != song.id && s.looksLikeSong)
        .take(20)
        .toList();

    if (token != _suggestToken) return; // a newer song replaced this one
    if (found.isNotEmpty) _suggestionCache[song.id] = found;
    suggestions = found;
    loadingSuggestions = false;
    notifyListeners();
    _schedulePrefetch(); // autoplay may continue with a suggestion
  }
}
