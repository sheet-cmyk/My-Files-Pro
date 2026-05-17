import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

enum AppFileType { image, pdf, txt, document, archive, other }

// ── Fixed categories (cannot be deleted) ─────────────────────────────────────

class CatMeta {
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final Color color;
  const CatMeta(this.nameAr, this.nameEn, this.icon, this.color);
}

const Map<String, CatMeta> kCategories = {
  'photos':               CatMeta('صور',              'Photos',               Icons.photo_library_rounded,    Color(0xFFFF9800)),
  'bills':                CatMeta('فواتير',            'Bills',                Icons.receipt_long_rounded,     Color(0xFF4CAF50)),
  'private_appointments': CatMeta('مواعيد خاصة',      'Private Appointments', Icons.calendar_today_rounded,   Color(0xFF2196F3)),
  'workpapers':           CatMeta('أوراق عمل',        'Work Papers',          Icons.work_rounded,             Color(0xFF9C27B0)),
  'doctor_appointments':  CatMeta('مواعيد طبيب',      'Doctor Appointments',  Icons.local_hospital_rounded,   Color(0xFFF44336)),
  'miscellaneous':        CatMeta('منوعات',            'Miscellaneous',        Icons.category_rounded,         Color(0xFF009688)),
};

class AppFilesService {
  static Future<Directory> _root() async =>
      getApplicationDocumentsDirectory();

  // ── Categories ────────────────────────────────────────────────────────────

  static Future<void> initCategories() async {
    final root = await _root();
    for (final key in kCategories.keys) {
      final d = Directory(p.join(root.path, key));
      if (!d.existsSync()) await d.create(recursive: true);
    }
  }

  static Future<Directory> getCategoryDir(String key) async {
    final root = await _root();
    final d = Directory(p.join(root.path, key));
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  static Future<List<({String key, Directory dir})>> getCategoryDirs() async {
    return [
      for (final key in kCategories.keys)
        (key: key, dir: await getCategoryDir(key)),
    ];
  }

  // ── All app files (flat scan across all categories) ───────────────────────

  static Future<List<File>> getAllFiles() async {
    try {
      await initCategories();
      final root = await _root();
      if (!root.existsSync()) return [];
      return root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) {
            final name = p.basename(f.path);
            return !name.startsWith('.') && name != '.keep';
          })
          .toList()
        ..sort((a, b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
    } catch (_) {
      return [];
    }
  }

  // ── File type detection ───────────────────────────────────────────────────

  static AppFileType typeOf(File file) {
    final ext = p.extension(file.path).toLowerCase();
    const images = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.heic'};
    const docs   = {'.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.odt'};
    const arcs   = {'.zip', '.rar', '.7z', '.tar', '.gz'};
    if (images.contains(ext)) return AppFileType.image;
    if (ext == '.pdf')        return AppFileType.pdf;
    if (ext == '.txt')        return AppFileType.txt;
    if (docs.contains(ext))   return AppFileType.document;
    if (arcs.contains(ext))   return AppFileType.archive;
    return AppFileType.other;
  }

  static bool isRootCategory(Directory dir) =>
      kCategories.keys.any((k) => p.basename(dir.path) == k);
}
