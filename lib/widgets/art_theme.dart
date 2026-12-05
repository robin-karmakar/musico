import 'package:flutter/material.dart';

/// Re-themes [child] with colors taken from the album art at [imageUrl].
class ArtTheme extends StatefulWidget {
  const ArtTheme({super.key, required this.imageUrl, required this.child});

  final String imageUrl;
  final Widget child;

  @override
  State<ArtTheme> createState() => _ArtThemeState();
}

class _ArtThemeState extends State<ArtTheme> {
  static final Map<String, ColorScheme> _cache = {};

  ColorScheme? _scheme;
  String? _requestedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(ArtTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) _load();
  }

  Future<void> _load() async {
    final brightness = Theme.of(context).brightness;
    final key = '${widget.imageUrl}|${brightness.name}';
    _requestedKey = key;

    final cached = _cache[key];
    if (cached != null) {
      _scheme = cached;
      return;
    }

    try {
      // The medium-quality thumbnail has no black bars and is smaller.
      final url = widget.imageUrl.replaceFirst('hqdefault', 'mqdefault');
      final scheme = await ColorScheme.fromImageProvider(
        provider: NetworkImage(url),
        brightness: brightness,
      );
      if (_cache.length > 60) _cache.remove(_cache.keys.first);
      _cache[key] = scheme;
      if (!mounted || _requestedKey != key) return;
      setState(() => _scheme = scheme);
    } catch (_) {
      // Keep the current colors if the image can't be read.
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = _scheme;
    final data = scheme == null
        ? base
        : base.copyWith(
            colorScheme: scheme,
            scaffoldBackgroundColor: scheme.surface,
          );
    return AnimatedTheme(
      data: data,
      duration: const Duration(milliseconds: 500),
      child: widget.child,
    );
  }
}