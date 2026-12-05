import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../models/song.dart';

class SearchState extends ChangeNotifier {
  List<Song> results = [];
  bool searching = false;
  bool searched = false;

  /// Autocomplete suggestions for the text being typed.
  List<String> suggestions = [];
  Timer? _debounce;
  String _lastQuery = '';

  /// Call this whenever the search text changes.
  void onQueryChanged(String text) {
    final q = text.trim();
    _lastQuery = q;
    _debounce?.cancel();
    if (q.isEmpty) {
      if (suggestions.isNotEmpty) {
        suggestions = [];
        notifyListeners();
      }
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => _fetchSuggestions(q),
    );
  }

  Future<void> _fetchSuggestions(String q) async {
    try {
      final list = await youtube.search.getQuerySuggestions(q);
      if (q != _lastQuery) return; // the text changed meanwhile
      suggestions = list.take(8).toList();
      notifyListeners();
    } catch (_) {
      // suggestions are optional, ignore errors
    }
  }

  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _debounce?.cancel();
    searching = true;
    searched = true;
    notifyListeners();
    try {
      final res = await youtube.search.search(q);
      results = res.map(Song.fromVideo).toList();
      userLibrary.addRecent(q);
    } catch (_) {
      showMessage('Search failed. Check your connection and try again.');
    } finally {
      searching = false;
      notifyListeners();
    }
  }

  void reset() {
    searched = false;
    results = [];
    notifyListeners();
  }
}