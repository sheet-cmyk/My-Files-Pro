import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'storage_service.dart';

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

// Maps English category keys → Arabic folder names used by StorageService
const _kCategoryFolderMap = {
  'photos':               'الصور',
  'bills':                'فواتير',
  'private_appointments': 'مواعيدي الخاصة',
  'workpapers':           'أوراق عمل',
  'doctor_appointments':  'مواعيد طبيب',
  'miscellaneous':        'منوعات',
};

class AppFilesService {
  // ── Categories ────────────────────────────────────────────────────────────

  static Future<void> initCategories() async {
    // Ensure hafiza/ subdirs exist (StorageService owns the folder layout)
    await StorageService.initFolders();
  }

  // Returns the hafiza/{arabicName}/ dir for a given category key
  static Future<Directory> getCategoryDir(String key) async {
    final root  = await StorageService.getRootDir();
    final name  = _kCategoryFolderMap[key] ?? key;
    final d     = Directory(p.join(root.path, name));
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  static Future<List<({String key, Directory dir})>> getCategoryDirs() async {
    return [
      for (final key in kCategories.keys)
        (key: key, dir: await getCategoryDir(key)),
    ];
  }

  // ── All app files — scans entire hafiza/ tree ─────────────────────────────

  static Future<List<File>> getAllFiles() async {
    try {
      final root = await StorageService.getRootDir();
      if (!root.existsSync()) return [];
      final files = root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) {
            final name = p.basename(f.path);
            return !name.startsWith('.');
          })
          .toList()
        ..sort((a, b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
      return files;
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
