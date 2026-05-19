import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../l10n/strings.dart';
import '../services/mega_share_service.dart';
import '../services/app_files_service.dart';
import '../services/favorites_service.dart';
import 'archive_viewer_screen.dart';
import 'pdf_viewer_screen.dart';
import 'txt_editor_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> with LocaleAware<FavoritesScreen> {
  List<File> _favorites = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final files = await FavoritesService.getFavorites();
    if (!mounted) return;
    setState(() { _favorites = files; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final isAr = S.isAr;
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: const Color(0xFFE8904A),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            isAr ? 'المفضلة' : 'Favorites',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _load,
            ),
          ],
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE8904A)))
            : _favorites.isEmpty
                ? _buildEmpty(isAr)
                : _buildList(),
      ),
    );
  }

  Widget _buildEmpty(bool isAr) => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.star_outline_rounded, size: 72, color: Colors.black26),
          const SizedBox(height: 12),
          Text(
            isAr ? 'لا توجد ملفات مفضلة' : 'No favorites yet',
            style: GoogleFonts.cairo(color: Colors.black45, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            isAr ? 'اضغط مطولاً على أي ملف لإضافته' : 'Long-press any file to add it',
            style: GoogleFonts.cairo(color: Colors.black38, fontSize: 13),
          ),
        ]),
      );

  Widget _buildList() => ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _favorites.length,
        itemBuilder: (_, i) {
          final file = _favorites[i];
          final name = p.basename(file.path);
          final size = file.existsSync() ? file.statSync().size : 0;
          return GestureDetector(
            onTap: () => _openFile(file),
            onLongPress: () => _showMenu(file),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(
                    color: Colors.orange.withValues(alpha: 0.08),
                    blurRadius: 6, offset: const Offset(0, 3))],
              ),
              child: Row(children: [
                _fileIcon(file, 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: GoogleFonts.cairo(
                              fontWeight: FontWeight.w600, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(_fmtSize(size),
                          style: GoogleFonts.cairo(
                              fontSize: 11, color: Colors.black45)),
                    ],
                  ),
                ),
                const Icon(Icons.star_rounded,
                    color: Color(0xFFFFB300), size: 20),
              ]),
            ),
          );
        },
      );

  void _openFile(File file) {
    if (!file.existsSync()) { _load(); return; }
    final type = AppFilesService.typeOf(file);
    switch (type) {
      case AppFileType.pdf:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => PdfViewerScreen(file: file)));
      case AppFileType.txt:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => TxtEditorScreen(file: file)));
      case AppFileType.archive:
        Navigator.push(context,
            MaterialPageRoute(
              builder: (_) => ArchiveViewerScreen(
                  file: file, parentDir: Directory(p.dirname(file.path))),
            )).then((_) => _load());
      default:
        OpenFile.open(file.path);
    }
  }

  void _showMenu(File file) async {
    final isFav = await FavoritesService.isFavorite(file);
    if (!mounted) return;
    final name = p.basename(file.path);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Text(name,
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 14),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded,
                  color: Color(0xFFE8904A)),
              title: Text(S.isAr ? 'فتح' : 'Open',
                  style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _openFile(file); },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded,
                  color: Color(0xFF4A90D9)),
              title: Text(S.isAr ? 'مشاركة' : 'Share',
                  style: GoogleFonts.cairo()),
              onTap: () {
                Navigator.pop(context);
                MegaShareHelper.shareFile(context, file.path);
              },
            ),
            ListTile(
              leading: Icon(
                isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                color: Colors.amber,
              ),
              title: Text(
                isFav
                    ? (S.isAr ? 'إزالة من المفضلة' : 'Remove from favorites')
                    : (S.isAr ? 'إضافة للمفضلة' : 'Add to favorites'),
                style: GoogleFonts.cairo(),
              ),
              onTap: () async {
                Navigator.pop(context);
                await FavoritesService.toggle(file);
                _load();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                      isFav
                          ? (S.isAr ? 'تم الإزالة من المفضلة' : 'Removed from favorites')
                          : (S.isAr ? 'تمت الإضافة للمفضلة' : 'Added to favorites'),
                      style: GoogleFonts.cairo(),
                    ),
                    duration: const Duration(seconds: 1),
                  ));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.red),
              title: Text(S.isAr ? 'حذف الملف' : 'Delete file',
                  style: GoogleFonts.cairo()),
              onTap: () async {
                Navigator.pop(context);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(S.isAr ? 'حذف؟' : 'Delete?',
                        style: GoogleFonts.cairo()),
                    content: Text(name, style: GoogleFonts.cairo()),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(S.cancel, style: GoogleFonts.cairo())),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(S.isAr ? 'حذف' : 'Delete',
                              style: GoogleFonts.cairo(color: Colors.red))),
                    ],
                  ),
                );
                if (ok == true) {
                  await FavoritesService.remove(file);
                  await file.delete();
                  _load();
                }
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _fileIcon(File file, double size) {
    final type = AppFilesService.typeOf(file);
    final ext  = p.extension(file.path).toLowerCase();
    switch (type) {
      case AppFileType.image:
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(file,
              width: size, height: size, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  _badge('IMG', const Color(0xFF42A5F5), size)),
        );
      case AppFileType.pdf:
        return _badge('PDF', const Color(0xFFE53935), size);
      case AppFileType.txt:
        return _badge('TXT', const Color(0xFF607D8B), size);
      case AppFileType.document:
        final (lbl, col) = switch (ext) {
          '.xls' || '.xlsx' => ('XLS', const Color(0xFF217346)),
          '.ppt' || '.pptx' => ('PPT', const Color(0xFFD24726)),
          _ => ('DOC', const Color(0xFF2A5EBF)),
        };
        return _badge(lbl, col, size);
      case AppFileType.archive:
        return _badge('ZIP', const Color(0xFF7B4FDB), size);
      case AppFileType.other:
        return Icon(Icons.insert_drive_file_rounded,
            size: size, color: Colors.blueGrey);
    }
  }

  Widget _badge(String label, Color color, double size) => Container(
        width: size, height: size,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Center(
          child: Text(label,
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: size * 0.27,
                  height: 1.0)),
        ),
      );

  String _fmtSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }
}
