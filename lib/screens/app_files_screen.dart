import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../l10n/strings.dart';
import '../services/mega_share_service.dart';
import '../services/app_files_service.dart';
import '../services/favorites_service.dart';
import '../services/file_ops_service.dart';
import 'archive_viewer_screen.dart';
import 'pdf_viewer_screen.dart';
import 'txt_editor_screen.dart';

class AppFilesScreen extends StatefulWidget {
  const AppFilesScreen({super.key});

  @override
  State<AppFilesScreen> createState() => _AppFilesScreenState();
}

class _AppFilesScreenState extends State<AppFilesScreen>
    with SingleTickerProviderStateMixin, LocaleAware<AppFilesScreen> {
  late TabController _tabs;
  final _searchCtrl = TextEditingController();

  List<File> _all   = [];
  bool _loading     = true;
  String _query     = '';

  // Tab order: All, Images, PDF, TXT, Archives, Docs
  static const _tabTypes = <AppFileType?>[
    null,
    AppFileType.image,
    AppFileType.pdf,
    AppFileType.txt,
    AppFileType.archive,
    AppFileType.document,
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _tabTypes.length, vsync: this);
    _searchCtrl.addListener(() => setState(() => _query = _searchCtrl.text));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final files = await AppFilesService.getAllFiles();
    if (!mounted) return;
    setState(() { _all = files; _loading = false; });
  }

  List<File> _filesForTab(int idx) {
    final type = _tabTypes[idx];
    var list = type == null
        ? List<File>.from(_all)
        : _all.where((f) => AppFilesService.typeOf(f) == type).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((f) => p.basename(f.path).toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = S.isAr;
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: _buildAppBar(isAr),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE8904A)))
            : Column(children: [
                _buildSearchBar(isAr),
                _buildTabBar(isAr),
                Expanded(child: _buildTabView()),
              ]),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isAr) => AppBar(
        backgroundColor: const Color(0xFFE8904A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          isAr ? 'جميع الملفات' : 'All Files',
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      );

  Widget _buildSearchBar(bool isAr) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.orange.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 3))
            ],
          ),
          child: TextField(
            controller: _searchCtrl,
            textDirection: S.textDir,
            style: GoogleFonts.cairo(fontSize: 14),
            decoration: InputDecoration(
              hintText: isAr ? 'ابحث في الملفات...' : 'Search files...',
              hintStyle: GoogleFonts.cairo(color: Colors.black38),
              prefixIcon: const Icon(Icons.search_rounded,
                  color: Color(0xFFE8904A)),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.black38),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      );

  Widget _buildTabBar(bool isAr) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicator: BoxDecoration(
              color: const Color(0xFFE8904A),
              borderRadius: BorderRadius.circular(10),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.black54,
            labelStyle:
                GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 12),
            unselectedLabelStyle: GoogleFonts.cairo(fontSize: 12),
            dividerColor: Colors.transparent,
            tabs: [
              _tab(isAr ? 'الكل' : 'All',        Icons.folder_rounded),
              _tab(isAr ? 'صور' : 'Photos',       Icons.image_rounded),
              _tab('PDF',                           Icons.picture_as_pdf_rounded),
              _tab('TXT',                           Icons.text_snippet_rounded),
              _tab(isAr ? 'مضغوطة' : 'Archives',  Icons.folder_zip_rounded),
              _tab(isAr ? 'مستندات' : 'Docs',     Icons.description_rounded),
            ],
          ),
        ),
      );

  Tab _tab(String label, IconData icon) => Tab(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(label),
        ]),
      );

  Widget _buildTabView() => TabBarView(
        controller: _tabs,
        children: List.generate(_tabTypes.length, (i) {
          final files = _filesForTab(i);
          if (files.isEmpty) return _buildEmpty();
          return _tabTypes[i] == AppFileType.image
              ? _buildImageGrid(files)
              : _buildFileList(files);
        }),
      );

  Widget _buildEmpty() => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.folder_open_rounded, size: 64, color: Colors.black26),
          const SizedBox(height: 12),
          Text(
            S.isAr ? 'لا توجد ملفات' : 'No files found',
            style: GoogleFonts.cairo(color: Colors.black45, fontSize: 16),
          ),
        ]),
      );

  // ── Image grid ────────────────────────────────────────────────────────────

  Widget _buildImageGrid(List<File> files) => GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: files.length,
        itemBuilder: (_, i) {
          final file = files[i];
          return GestureDetector(
            onTap: () => _openFile(file),
            onLongPress: () => _showMenu(file),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(fit: StackFit.expand, children: [
                Image.file(file,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.broken_image_rounded))),
                Positioned(
                  top: 4, right: 4,
                  child: GestureDetector(
                    onTap: () => _deleteFile(file),
                    child: Container(
                      width: 24, height: 24,
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded,
                          color: Colors.white, size: 14),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0, left: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 4, horizontal: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.6),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Text(p.basename(file.path),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 9),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                ),
              ]),
            ),
          );
        },
      );

  // ── File list ─────────────────────────────────────────────────────────────

  Widget _buildFileList(List<File> files) => ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: files.length,
        itemBuilder: (_, i) {
          final file = files[i];
          final name = p.basename(file.path);
          final size = file.statSync().size;
          return GestureDetector(
            onTap: () => _openFile(file),
            onLongPress: () => _showMenu(file),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: Colors.orange.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 3))
                ],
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
                GestureDetector(
                  onTap: () => _deleteFile(file),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.delete_outline_rounded,
                        color: Colors.red, size: 20),
                  ),
                ),
              ]),
            ),
          );
        },
      );

  Future<void> _deleteFile(File file) async {
    final name = p.basename(file.path);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.isAr ? 'حذف الملف؟' : 'Delete?',
            style: GoogleFonts.cairo()),
        content: Text(name, style: GoogleFonts.cairo()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(S.cancel, style: GoogleFonts.cairo())),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(S.delete,
                  style: GoogleFonts.cairo(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) {
      await file.delete();
      _load();
    }
  }

  // ── File opener ───────────────────────────────────────────────────────────

  void _openFile(File file) {
    final type = AppFilesService.typeOf(file);
    switch (type) {
      case AppFileType.pdf:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => PdfViewerScreen(file: file)));
      case AppFileType.txt:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => TxtEditorScreen(file: file)));
      case AppFileType.archive:
        final parent = Directory(p.dirname(file.path));
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ArchiveViewerScreen(
                file: file, parentDir: parent),
          ),
        ).then((_) => _load());
      default:
        OpenFile.open(file.path);
    }
  }

  // ── Context menu ──────────────────────────────────────────────────────────

  void _showMenu(File file) async {
    final isFav = await FavoritesService.isFavorite(file);
    if (!mounted) return;
    final name = p.basename(file.path);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: SingleChildScrollView(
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded,
                  color: Color(0xFFE8904A)),
              title: Text(S.openFile, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _openFile(file); },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded,
                  color: Color(0xFF4A90D9)),
              title: Text(S.share, style: GoogleFonts.cairo()),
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
              leading: const Icon(Icons.copy_rounded, color: Colors.green),
              title: Text(S.isAr ? 'نسخ' : 'Copy', style: GoogleFonts.cairo()),
              onTap: () {
                Navigator.pop(context);
                FileClipboard.copy([file]);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(S.isAr ? 'تم النسخ' : 'Copied',
                      style: GoogleFonts.cairo()),
                  duration: const Duration(seconds: 1),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.red),
              title: Text(S.delete, style: GoogleFonts.cairo()),
              onTap: () async {
                Navigator.pop(context);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(S.isAr ? 'حذف الملف؟' : 'Delete?',
                        style: GoogleFonts.cairo()),
                    content: Text(name, style: GoogleFonts.cairo()),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(S.cancel, style: GoogleFonts.cairo())),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(S.delete,
                              style: GoogleFonts.cairo(color: Colors.red))),
                    ],
                  ),
                );
                if (ok == true) {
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

  // ── Icon ──────────────────────────────────────────────────────────────────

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
