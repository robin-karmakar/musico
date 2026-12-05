import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' show VideoId;

import '../app_state.dart';
import '../controllers/playlist_import.dart';
import '../models/song.dart';

final _urlRe = RegExp(r'https?://\S+');
final _idRe = RegExp(r'^[A-Za-z0-9_-]{11}$');

String? _lastText;
DateTime _lastAt = DateTime(2000);

/// First YouTube link found in [text] (shared text often has a title too).
Uri? _youtubeUri(String text) {
  for (final m in _urlRe.allMatches(text)) {
    final uri = Uri.tryParse(m.group(0)!);
    if (uri == null) continue;
    final host = uri.host.toLowerCase();
    if (host == 'youtu.be' || host.endsWith('youtube.com')) return uri;
  }
  return null;
}

String? videoIdFromText(String text) {
  final uri = _youtubeUri(text);
  if (uri == null) return null;
  String? id;
  if (uri.host.toLowerCase() == 'youtu.be') {
    id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
  } else {
    id = uri.queryParameters['v'];
    if (id == null &&
        uri.pathSegments.length >= 2 &&
        const ['shorts', 'embed', 'live', 'v'].contains(uri.pathSegments.first)) {
      id = uri.pathSegments[1];
    }
  }
  return (id != null && _idRe.hasMatch(id)) ? id : null;
}

bool _hasPlaylist(String text) {
  final list = _youtubeUri(text)?.queryParameters['list'];
  return list != null && list.isNotEmpty;
}

/// True if [text] contains a YouTube video or playlist link.
bool looksLikeYoutubeLink(String text) =>
    videoIdFromText(text) != null || _hasPlaylist(text);

/// Song details for a shared video. Playback only needs the video id, so if
/// the details cannot be loaded the song still plays (with a generic title).
Future<Song> _loadSong(String id) async {
  try {
    final video = await youtube.videos
        .get(VideoId(id))
        .timeout(const Duration(seconds: 6));
    return Song.fromVideo(video);
  } catch (e) {
    debugPrint('[mm] shared video details failed ($e); playing anyway');
    return Song(id: id, title: 'YouTube video', author: 'YouTube', seconds: 0);
  }
}

/// Plays the shared song, or imports the shared playlist.
Future<void> handleSharedText(String? text) async {
  if (text == null || text.trim().isEmpty) return;

  // The same link can arrive twice (e.g. on a cold start): ignore the repeat.
  final now = DateTime.now();
  if (text == _lastText && now.difference(_lastAt) < const Duration(seconds: 10)) {
    return;
  }
  _lastText = text;
  _lastAt = now;
  debugPrint('[mm] shared text: $text');

  final videoId = videoIdFromText(text);
  if (videoId != null) {
    showMessage('Opening shared song...');
    final song = await _loadSong(videoId);
    await playback.playSingle(song);
    return;
  }

  if (_hasPlaylist(text)) {
    showMessage('Importing shared playlist...');
    try {
      final link = _youtubeUri(text).toString();
      final r = await importYoutubePlaylist(link, job: ImportJob());
      if (r != null) {
        showMessage('Imported ${r.imported} songs into "${r.playlist.name}"');
      }
    } on ImportException catch (e) {
      showMessage(e.message);
    } catch (_) {
      showMessage('Could not import this playlist.');
    }
    return;
  }

  showMessage('No YouTube link found in the shared text.');
}

/// Connects to the Android side (MainActivity) that receives shared links.
class LinkIntake {
  static const _channel = MethodChannel('my_music/share');
  static bool _started = false;

  static Future<void> init() async {
    if (_started) return;
    _started = true;

    // Link shared while the app is already running.
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShared') {
        await handleSharedText(call.arguments as String?);
      }
      return null;
    });

    // Link that started the app.
    try {
      final text = await _channel.invokeMethod<String>('getInitialText');
      await handleSharedText(text);
    } catch (e) {
      debugPrint('[mm] no initial shared text ($e)');
    }
  }
}