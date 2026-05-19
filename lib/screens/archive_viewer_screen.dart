import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import '../l10n/strings.dart';
import '../services/archive_service.dart';

class ArchiveViewerScreen extends StatefulWidget {
  final File file;
  final Directory parentDir;

  const ArchiveViewerScreen({
    super.key,
    required this.file,
    required this.parentDir,
  });

  @override
  State<ArchiveViewerScreen> createState() => _ArchiveViewerScreenState();
}

class _ArchiveViewerScreenState extends State<ArchiveViewerScreen> with LocaleAware<ArchiveViewerScreen> {
  List<({String name, int size, bool isFile})> _contents = [];
  bool _loading   = true;
  bool _extracting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ArchiveService.listZip(widget.file);
    if (!mounted) return;
    setState(() { _contents = list; _loading = false; });
  }

  Future<void> _extract() async {
    setState(() => _extracting = true);
    final name = p.basenameWithoutExtension(widget.file.path);
    final dest = Directory(p.join(widget.parentDir.path, name));
    final ok   = await ArchiveService.extractZip(widget.file, dest);
    if (!mounted) return;
    setState(() => _extracting = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          ok
              ? (S.isAr ? 'تم الاستخراج بنجاح في "$name"' : 'Extracted to "$name"')
              : (S.isAr ? 'فشل الاستخراج' : 'Extraction failed'),
          style: GoogleFonts.cairo()),
      backgroundColor: ok ? Colors.green : Colors.red,
    ));
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF7B4FDB),
          foregroundColor: Colors.white,
          title: Text(
            p.basename(widget.file.path),
            style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (_extracting)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                ),
              )
            else
              TextButton.icon(
                onPressed: _extract,
                icon: const Icon(Icons.unarchive_rounded, color: Colors.white),
                label: Text(S.isAr ? 'استخراج' : 'Extract',
                    style: GoogleFonts.cairo(color: Colors.white)),
              ),
          ],
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF7B4FDB)))
            : _contents.isEmpty
                ? Center(
                    child: Text(S.isAr ? 'الأرشيف فارغ' : 'Archive is empty',
                        style: GoogleFonts.cairo(color: Colors.black45)))
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _contents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final item = _contents[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          Icon(
                            item.isFile
                                ? Icons.insert_drive_file_rounded
                                : Icons.folder_rounded,
                            color: item.isFile
                                ? const Color(0xFF7B4FDB)
                                : const Color(0xFFE8904A),
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name,
                                    style: GoogleFonts.cairo(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                if (item.isFile)
                                  Text(_fmtSize(item.size),
                                      style: GoogleFonts.cairo(
                                          fontSize: 11, color: Colors.black45)),
                              ],
                            ),
                          ),
                        ]),
                      );
                    },
                  ),
      ),
    );
  }

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }
}
