import 'dart:io';
import 'package:path/path.dart' as p;

// ── Clipboard ─────────────────────────────────────────────────────────────────

class FileClipboard {
  static List<FileSystemEntity> _items = [];
  static bool _isCut = false;

  static bool get hasContent => _items.isNotEmpty;
  static bool get isCut      => _isCut;
  static List<FileSystemEntity> get items => List.unmodifiable(_items);

  static void copy(List<FileSystemEntity> items) {
    _items = List.from(items);
    _isCut = false;
  }

  static void cut(List<FileSystemEntity> items) {
    _items = List.from(items);
    _isCut = true;
  }

  static Future<void> paste(Directory dest) async {
    for (final item in _items) {
      await _pasteOne(item, dest, move: _isCut);
    }
    if (_isCut) _items.clear();
  }

  static Future<void> _pasteOne(
      FileSystemEntity entity, Directory dest, {required bool move}) async {
    final name   = p.basename(entity.path);
    final target = p.join(dest.path, name);
    if (entity is File) {
      if (move) {
        try {
          await entity.rename(target);
        } catch (_) {
          await entity.copy(target);
          await entity.delete();
        }
      } else {
        await entity.copy(target);
      }
    } else if (entity is Directory) {
      await _copyDir(entity, Directory(target));
      if (move) await entity.delete(recursive: true);
    }
  }

  static void clear() => _items.clear();
}

// ── File operations ───────────────────────────────────────────────────────────

class FileOpsService {
  static Future<bool> rename(FileSystemEntity entity, String newName) async {
    try {
      final parent = p.dirname(entity.path);
      await entity.rename(p.join(parent, newName));
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> move(FileSystemEntity entity, Directory dest) async {
    try {
      final target = p.join(dest.path, p.basename(entity.path));
      if (entity is File) {
        try {
          await entity.rename(target);
        } catch (_) {
          await entity.copy(target);
          await entity.delete();
        }
      } else if (entity is Directory) {
        await _copyDir(entity, Directory(target));
        await entity.delete(recursive: true);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> delete(FileSystemEntity entity) async {
    try {
      await entity.delete(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }
}

// ── Shared helper ─────────────────────────────────────────────────────────────

Future<void> _copyDir(Directory src, Directory dest) async {
  if (!dest.existsSync()) await dest.create(recursive: true);
  await for (final e in src.list()) {
    if (e is File) {
      await e.copy(p.join(dest.path, p.basename(e.path)));
    } else if (e is Directory) {
      await _copyDir(e, Directory(p.join(dest.path, p.basename(e.path))));
    }
  }
}
