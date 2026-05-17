import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';

class StorageService {
  static const List<String> defaultFolderNames = [
    'الصور',
    'المستندات',
    'فواتير',
    'مواعيد حكومية',
    'مواعيدي الخاصة',
    'أوراق عمل',
    'منوعات',
    'مواعيد طبيب',
  ];

  static const Map<String, String> folderEmojis = {
    'الصور': '🖼️',
    'المستندات': '📄',
    'فواتير': '🧾',
    'مواعيد حكومية': '🏛️',
    'مواعيدي الخاصة': '📅',
    'أوراق عمل': '📁',
    'منوعات': '📚',
    'مواعيد طبيب': '🩺',
  };

  static Future<Directory> getRootDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final root = Directory('${docs.path}/hafiza');
    if (!await root.exists()) await root.create();
    return root;
  }

  static Future<void> initFolders() async {
    final root = await getRootDir();
    for (final name in defaultFolderNames) {
      final dir = Directory('${root.path}/$name');
      if (!await dir.exists()) await dir.create();
    }
  }

  static Future<List<Directory>> getFolders() async {
    final root = await getRootDir();
    final entities = await root.list().toList();
    final dirs = entities.whereType<Directory>().toList();
    dirs.sort((a, b) {
      final an = basename(a.path);
      final bn = basename(b.path);
      final ai = defaultFolderNames.indexOf(an);
      final bi = defaultFolderNames.indexOf(bn);
      if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
      if (ai >= 0) return -1;
      if (bi >= 0) return 1;
      return an.compareTo(bn);
    });
    return dirs;
  }

  static Future<List<File>> getFilesInDir(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) return [];
    final entities = await dir.list().toList();
    final files = entities.whereType<File>().toList();
    files.sort(
        (a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files;
  }

  static Future<File> saveBytes(
      String dirPath, String name, List<int> bytes) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    final path = _uniquePath('$dirPath/$name');
    final f = File(path);
    await f.writeAsBytes(bytes);
    return f;
  }

  static Future<File> copyFile(String srcPath, String destDir) async {
    final dir = Directory(destDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final name = basename(srcPath);
    final dest = _uniquePath('$destDir/$name');
    return File(srcPath).copy(dest);
  }

  static Future<Directory> createFolder(String name) async {
    final root = await getRootDir();
    final dir = Directory('${root.path}/$name');
    if (!await dir.exists()) await dir.create();
    return dir;
  }

  static Future<void> deleteFile(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  static String generateName(String prefix, String ext) {
    final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return '${prefix}_$ts.$ext';
  }

  static String fileIcon(String path) {
    switch (extOf(path)) {
      case 'pdf':
        return '📄';
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'heic':
      case 'webp':
        return '🖼️';
      case 'doc':
      case 'docx':
        return '📝';
      case 'xls':
      case 'xlsx':
        return '📊';
      case 'ppt':
      case 'pptx':
        return '📑';
      case 'zip':
      case 'rar':
      case '7z':
        return '🗜️';
      case 'txt':
        return '📃';
      default:
        return '📁';
    }
  }

  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1073741824) {
      return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1073741824).toStringAsFixed(2)} GB';
  }

  static String basename(String path) {
    return path.replaceAll('\\', '/').split('/').last;
  }

  static String extOf(String path) => path.split('.').last.toLowerCase();

  static String _uniquePath(String path) {
    if (!File(path).existsSync()) return path;
    final dot = path.lastIndexOf('.');
    final base = dot >= 0 ? path.substring(0, dot) : path;
    final ext = dot >= 0 ? path.substring(dot) : '';
    var i = 1;
    while (File('${base}_$i$ext').existsSync()) {
      i++;
    }
    return '${base}_$i$ext';
  }
}
