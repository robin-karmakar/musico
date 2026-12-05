import 'package:flutter/material.dart';

final Map<String, Color> _colorCache = {};

/// Top-to-bottom gradient tinted with the dominant color of [imageUrl].
/// Only the gradient animates; [child] is not rebuilt.
class ArtGradient extends StatefulWidget {
  const ArtGradient({super.key, required this.imageUrl, required this.child});

  final String imageUrl;
  final Widget child;

  @override
  State<ArtGradient> createState() => _ArtGradientState();
}

class _ArtGradientState extends State<ArtGradient> {
  Color _color = const Color(0xFF2A2A2A);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ArtGradient oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) _load();
  }

  String get _url => widget.imageUrl.replaceFirst('hqdefault', 'mqdefault');

  Future<void> _load() async {
    final url = _url;
    final cached = _colorCache[url];
    if (cached != null) {
      _color = cached;
      return;
    }
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: ResizeImage(NetworkImage(url), width: 80),
        brightness: Brightness.dark,
      );
      final c = scheme.primaryContainer;
      if (_colorCache.length > 80) _colorCache.remove(_colorCache.keys.first);
      _colorCache[url] = c;
      if (!mounted || _url != url) return;
      setState(() => _color = c);
    } catch (_) {
      // keep the current color
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: _color),
      duration: const Duration(milliseconds: 600),
      child: widget.child,
      builder: (context, color, child) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color ?? _color, Colors.black],
          ),
        ),
        child: child,
      ),
    );
  }
}