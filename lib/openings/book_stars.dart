import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Book moves the player pinned to the top of the move cards, keyed by the
/// UCI path of the position they lead to.
class BookStars extends ChangeNotifier {
  BookStars._();

  static final BookStars instance = BookStars._();

  Set<String> _paths = {};
  bool _persist = false;

  Set<String> get paths => _paths;

  bool isStarred(String path) => _paths.contains(path);

  void toggle(String path) {
    _paths = {..._paths};
    if (!_paths.remove(path)) _paths.add(path);
    notifyListeners();
    _save();
  }

  /// Reads the file and starts persisting changes. Safe to skip (tests).
  Future<void> load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final list = jsonDecode(await file.readAsString()) as List<dynamic>;
        _paths = {for (final e in list) e.toString()};
      }
      _persist = true;
      notifyListeners();
    } catch (e) {
      debugPrint('book stars load failed: $e');
    }
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_paths.toList()..sort()));
    } catch (e) {
      debugPrint('book stars save failed: $e');
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chessdex', 'book_stars.json'));
  }
}
