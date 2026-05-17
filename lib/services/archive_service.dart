import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

class ArchiveService {
  // ── Create ZIP ────────────────────────────────────────────────────────────

  static Future<File?> createZip(
      List<File> files, String outputPath) async {
    try {
      final encoder = ZipFileEncoder();
      encoder.create(outputPath);
      for (final file in files) {
        encoder.addFile(file);
      }
      encoder.closeSync();
      return File(outputPath);
    } catch (_) {
      return null;
    }
  }

  // ── List ZIP contents ─────────────────────────────────────────────────────

  static Future<List<({String name, int size, bool isFile})>> listZip(
      File zipFile) async {
    try {
      final bytes   = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      return archive.files
          .map((f) => (name: f.name, size: f.size, isFile: f.isFile))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ── Extract ZIP ───────────────────────────────────────────────────────────

  static Future<bool> extractZip(File zipFile, Directory dest) async {
    try {
      final bytes   = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      if (!dest.existsSync()) await dest.create(recursive: true);
      for (final file in archive) {
        if (file.isFile) {
          final out = File(p.join(dest.path, file.name));
          await out.create(recursive: true);
          await out.writeAsBytes(file.content as List<int>);
        } else {
          await Directory(p.join(dest.path, file.name))
              .create(recursive: true);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
