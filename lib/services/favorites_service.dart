import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  static const _key = 'favorites';

  static Future<List<String>> _loadPaths() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? [];
  }

  static Future<void> _savePaths(List<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, paths);
  }

  static Future<bool> isFavorite(File file) async {
    final paths = await _loadPaths();
    return paths.contains(file.path);
  }

  static Future<void> add(File file) async {
    final paths = await _loadPaths();
    if (!paths.contains(file.path)) {
      paths.add(file.path);
      await _savePaths(paths);
    }
  }

  static Future<void> remove(File file) async {
    final paths = await _loadPaths();
    paths.remove(file.path);
    await _savePaths(paths);
  }

  static Future<void> toggle(File file) async {
    if (await isFavorite(file)) {
      await remove(file);
    } else {
      await add(file);
    }
  }

  static Future<List<File>> getFavorites() async {
    final paths = await _loadPaths();
    final files = paths.map((p) => File(p)).where((f) => f.existsSync()).toList();
    if (files.length != paths.length) {
      await _savePaths(files.map((f) => f.path).toList());
    }
    return files;
  }
}
