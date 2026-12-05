import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/song.dart';

class LocalArt {
  static const scheme = Song.localArtScheme;
  static const _channel = MethodChannel('my_music/local');
  static final Map<String, Future<Uint8List?>> _cache = {};

  static Future<Uint8List?> load(int mediaId, int albumId, int size) {
    final key = '$mediaId:$size';
    if (_cache.length > 150) _cache.remove(_cache.keys.first);
    return _cache.putIfAbsent(key, () async {
      try {
        return await _channel.invokeMethod<Uint8List>('getArtwork', {
          'mediaId': mediaId,
          'albumId': albumId,
          'size': size,
        });
      } catch (_) {
        return null;
      }
    });
  }
}

/// Picture of a song stored on the phone. [url] is a `localart://` address
/// (see [Song.thumb]).
class LocalArtThumb extends StatelessWidget {
  const LocalArtThumb(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.radius = 12,
  });

  final String url;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final parts = url.substring(LocalArt.scheme.length).split('/');
    final mediaId = int.tryParse(parts.first) ?? 0;
    final albumId = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final size = (width != null && width! <= 120) ? 256 : 512;

    const placeholder = ColoredBox(
      color: Color(0xFF1E1E1E),
      child: Center(child: Icon(Icons.music_note_rounded)),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: FutureBuilder<Uint8List?>(
          future: LocalArt.load(mediaId, albumId, size),
          builder: (context, snap) {
            final bytes = snap.data;
            if (bytes == null) return placeholder;
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            );
          },
        ),
      ),
    );
  }
}
