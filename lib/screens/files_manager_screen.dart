import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/strings.dart';
import '../services/app_files_service.dart';
import 'folder_view_screen.dart';

class FilesManagerScreen extends StatefulWidget {
  const FilesManagerScreen({super.key});

  @override
  State<FilesManagerScreen> createState() => _FilesManagerScreenState();
}

class _FilesManagerScreenState extends State<FilesManagerScreen> with LocaleAware<FilesManagerScreen> {
  Map<String, int> _counts = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await AppFilesService.initCategories();
    await _loadCounts();
  }

  Future<void> _loadCounts() async {
    if (mounted) setState(() => _loading = true);
    final counts = <String, int>{};
    for (final key in kCategories.keys) {
      try {
        final dir   = await AppFilesService.getCategoryDir(key);
        final count = dir
            .listSync(recursive: true)
            .whereType<File>()
            .length;
        counts[key] = count;
      } catch (_) {
        counts[key] = 0;
      }
    }
    if (mounted) setState(() { _counts = counts; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: const Color(0xFFE8904A),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            S.isAr ? 'مدير الملفات' : 'File Manager',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadCounts,
            ),
          ],
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE8904A)))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: kCategories.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final key  = kCategories.keys.elementAt(i);
                  final meta = kCategories[key]!;
                  return _buildCategoryCard(key, meta);
                },
              ),
      ),
    );
  }

  Widget _buildCategoryCard(String key, dynamic meta) {
    final isAr  = S.isAr;
    final name  = isAr ? meta.nameAr : meta.nameEn;
    final count = _counts[key] ?? 0;

    return GestureDetector(
      onTap: () async {
        final dir = await AppFilesService.getCategoryDir(key);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FolderViewScreen(
              directory: dir,
              title: name,
              isRoot: true,
            ),
          ),
        );
        _loadCounts();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: meta.color.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              color: meta.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(meta.icon, color: meta.color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.w700, fontSize: 16,
                        color: Colors.black87)),
                const SizedBox(height: 2),
                Text(
                  '$count ${isAr ? 'ملف' : 'files'}',
                  style: GoogleFonts.cairo(
                      color: Colors.black45, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: meta.color),
        ]),
      ),
    );
  }
}
