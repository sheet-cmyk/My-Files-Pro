import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../l10n/strings.dart';
import '../services/app_files_service.dart';
import '../services/archive_service.dart';
import '../services/favorites_service.dart';
import '../services/file_ops_service.dart';
import 'archive_viewer_screen.dart';
import 'pdf_viewer_screen.dart';
import 'txt_editor_screen.dart';

// ── Folder View ───────────────────────────────────────────────────────────────

class FolderViewScreen extends StatefulWidget {
  final Directory directory;
  final String title;
  final bool isRoot;

  const FolderViewScreen({
    super.key,
    required this.directory,
    required this.title,
    this.isRoot = false,
  });

  @override
  State<FolderViewScreen> createState() => _FolderViewScreenState();
}

class _FolderViewScreenState extends State<FolderViewScreen> {
  List<FileSystemEntity> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() => _loading = true);
    try {
      final raw = widget.directory.listSync().where((e) {
        final name = p.basename(e.path);
        return !name.startsWith('.') && name != '.keep';
      }).toList()
        ..sort((a, b) {
          final aDir = a is Directory;
          final bDir = b is Directory;
          if (aDir != bDir) return aDir ? -1 : 1;
          return p.basename(a.path)
              .toLowerCase()
              .compareTo(p.basename(b.path).toLowerCase());
        });
      setState(() { _items = raw; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: _buildAppBar(),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE8904A)))
            : _items.isEmpty
                ? _buildEmpty()
                : _buildList(),
        floatingActionButton: FileClipboard.hasContent
            ? FloatingActionButton.extended(
                onPressed: _paste,
                backgroundColor: const Color(0xFFE8904A),
                foregroundColor: Colors.white,
                icon: const Icon(Icons.content_paste_rounded),
                label: Text(S.isAr ? 'لصق' : 'Paste',
                    style: GoogleFonts.cairo()),
              )
            : null,
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
        backgroundColor: const Color(0xFFE8904A),
        foregroundColor: Colors.white,
        title: Text(widget.title,
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        actions: [
          if (FileClipboard.hasContent)
            IconButton(
              icon: const Icon(Icons.content_paste_rounded),
              onPressed: _paste,
              tooltip: S.isAr ? 'لصق' : 'Paste',
            ),
          IconButton(
            icon: const Icon(Icons.create_new_folder_rounded),
            onPressed: _createFolder,
            tooltip: S.isAr ? 'مجلد جديد' : 'New Folder',
          ),
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: _importFile,
            tooltip: S.isAr ? 'استيراد ملف' : 'Import',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: _handleMenu,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'compress',
                child: ListTile(
                  leading: const Icon(Icons.compress_rounded, size: 20),
                  title: Text(S.isAr ? 'ضغط كل الملفات' : 'Compress all',
                      style: GoogleFonts.cairo(fontSize: 13)),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildEmpty() => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.folder_open_rounded, size: 72, color: Colors.black26),
          const SizedBox(height: 12),
          Text(S.isAr ? 'المجلد فارغ' : 'Empty folder',
              style: GoogleFonts.cairo(color: Colors.black45, fontSize: 16)),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _importFile,
            icon: const Icon(Icons.add_rounded),
            label: Text(S.isAr ? 'إضافة ملف' : 'Add File',
                style: GoogleFonts.cairo()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE8904A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ]),
      );

  Widget _buildList() => ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _items.length,
        itemBuilder: (_, i) => _buildItem(_items[i]),
      );

  Widget _buildItem(FileSystemEntity entity) {
    final name  = p.basename(entity.path);
    final isDir = entity is Directory;

    return GestureDetector(
      onTap: () => _onTap(entity),
      onLongPress: () => _showMenu(entity),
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
          _entityIcon(entity, 44),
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
                Text(
                  isDir
                      ? '${entity.listSync().where((e) => e is File).length} ${S.isAr ? 'ملف' : 'files'}'
                      : _fmtSize((entity as File).statSync().size),
                  style: GoogleFonts.cairo(
                      fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showMenu(entity),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.more_vert_rounded, color: Colors.black38, size: 20),
            ),
          ),
        ]),
      ),
    );
  }

  // ── Tap handler ───────────────────────────────────────────────────────────

  void _onTap(FileSystemEntity entity) {
    if (entity is Directory) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderViewScreen(
            directory: entity,
            title: p.basename(entity.path),
          ),
        ),
      ).then((_) => _load());
    } else if (entity is File) {
      _openFile(entity);
    }
  }

  void _openFile(File file) {
    final type = AppFilesService.typeOf(file);
    if (type == AppFileType.pdf) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => PdfViewerScreen(file: file)));
    } else if (type == AppFileType.txt) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => TxtEditorScreen(file: file)));
    } else if (type == AppFileType.archive) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ArchiveViewerScreen(
            file: file,
            parentDir: widget.directory,
          ),
        ),
      ).then((_) => _load());
    } else {
      OpenFile.open(file.path);
    }
  }

  // ── Context menu ──────────────────────────────────────────────────────────

  void _showMenu(FileSystemEntity entity) async {
    final name = p.basename(entity.path);
    final file = entity is File ? entity : null;
    final isFav = file != null && await FavoritesService.isFavorite(file);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82),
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Text(name,
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w700, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            const Divider(),
            if (file != null) ...[
              _menuTile(Icons.open_in_new_rounded,
                  S.isAr ? 'فتح' : 'Open',
                  const Color(0xFFE8904A),
                  () { Navigator.pop(context); _openFile(file); }),
              _menuTile(Icons.share_rounded,
                  S.isAr ? 'مشاركة' : 'Share',
                  const Color(0xFF4A90D9),
                  () {
                    Navigator.pop(context);
                    Share.shareXFiles([XFile(file.path)]);
                  }),
              ListTile(
                leading: Icon(
                  isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: Colors.amber, size: 22,
                ),
                title: Text(
                  isFav
                      ? (S.isAr ? 'إزالة من المفضلة' : 'Remove from favorites')
                      : (S.isAr ? 'إضافة للمفضلة' : 'Add to favorites'),
                  style: GoogleFonts.cairo(fontSize: 14),
                ),
                dense: true,
                onTap: () async {
                  Navigator.pop(context);
                  await FavoritesService.toggle(file);
                  _snack(isFav
                      ? (S.isAr ? 'تم الإزالة من المفضلة' : 'Removed from favorites')
                      : (S.isAr ? 'تمت الإضافة للمفضلة' : 'Added to favorites'));
                },
              ),
            ],
            _menuTile(Icons.copy_rounded,
                S.isAr ? 'نسخ' : 'Copy',
                Colors.green,
                () {
                  Navigator.pop(context);
                  FileClipboard.copy([entity]);
                  _snack(S.isAr ? 'تم النسخ' : 'Copied');
                  setState(() {});
                }),
            _menuTile(Icons.content_cut_rounded,
                S.isAr ? 'قص' : 'Cut',
                Colors.orange,
                () {
                  Navigator.pop(context);
                  FileClipboard.cut([entity]);
                  _snack(S.isAr ? 'تم القص' : 'Cut');
                  setState(() {});
                }),
            _menuTile(Icons.drive_file_move_rounded,
                S.isAr ? 'نقل' : 'Move',
                Colors.blue,
                () { Navigator.pop(context); _moveEntity(entity); }),
            _menuTile(Icons.edit_rounded,
                S.isAr ? 'إعادة تسمية' : 'Rename',
                Colors.purple,
                () { Navigator.pop(context); _rename(entity); }),
            if (file != null)
              _menuTile(Icons.compress_rounded,
                  S.isAr ? 'ضغط' : 'Compress to ZIP',
                  const Color(0xFF7B4FDB),
                  () { Navigator.pop(context); _compressFile(file); }),
            if (file != null &&
                AppFilesService.typeOf(file) == AppFileType.archive)
              _menuTile(Icons.folder_zip_rounded,
                  S.isAr ? 'فك الضغط' : 'Extract',
                  const Color(0xFF00897B),
                  () { Navigator.pop(context); _extractFile(file); }),
            _menuTile(Icons.delete_outline_rounded,
                S.isAr ? 'حذف' : 'Delete',
                Colors.red,
                () { Navigator.pop(context); _delete(entity); }),
          ]),
        ),
      ),
    );
  }

  Widget _menuTile(
      IconData icon, String label, Color color, VoidCallback onTap) =>
      ListTile(
        leading: Icon(icon, color: color, size: 22),
        title: Text(label, style: GoogleFonts.cairo(fontSize: 14)),
        onTap: onTap,
        dense: true,
      );

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _createFolder() async {
    final name = await _promptName(S.isAr ? 'اسم المجلد' : 'Folder name');
    if (name == null || name.isEmpty) return;
    final dir = Directory(p.join(widget.directory.path, name));
    if (!dir.existsSync()) await dir.create();
    _load();
  }

  Future<void> _importFile() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null) return;
    for (final f in result.files) {
      if (f.path == null) continue;
      await File(f.path!).copy(p.join(widget.directory.path, f.name));
    }
    _load();
  }

  Future<void> _paste() async {
    await FileClipboard.paste(widget.directory);
    _load();
    _snack(S.isAr ? 'تم اللصق' : 'Pasted');
    setState(() {});
  }

  Future<void> _rename(FileSystemEntity entity) async {
    final old  = p.basename(entity.path);
    final name = await _promptName(
        S.isAr ? 'إعادة تسمية' : 'Rename',
        initial: old);
    if (name == null || name.isEmpty || name == old) return;
    await FileOpsService.rename(entity, name);
    _load();
  }

  Future<void> _delete(FileSystemEntity entity) async {
    final name = p.basename(entity.path);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.isAr ? 'تأكيد الحذف' : 'Delete',
            style: GoogleFonts.cairo()),
        content: Text('"$name"', style: GoogleFonts.cairo()),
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
    if (ok != true) return;
    await FileOpsService.delete(entity);
    _load();
  }

  Future<void> _moveEntity(FileSystemEntity entity) async {
    final dest = await _pickFolder();
    if (dest == null) return;
    await FileOpsService.move(entity, dest);
    _load();
    _snack(S.isAr ? 'تم النقل' : 'Moved');
  }

  Future<void> _compressFile(File file) async {
    final name = p.basenameWithoutExtension(file.path);
    final out  = p.join(widget.directory.path, '$name.zip');
    final zip  = await ArchiveService.createZip([file], out);
    _load();
    _snack(zip != null
        ? (S.isAr ? 'تم الضغط: $name.zip' : 'Compressed: $name.zip')
        : (S.isAr ? 'فشل الضغط' : 'Compression failed'));
  }

  Future<void> _extractFile(File file) async {
    final name = p.basenameWithoutExtension(file.path);
    final dest = Directory(p.join(widget.directory.path, name));
    final ok   = await ArchiveService.extractZip(file, dest);
    _load();
    _snack(ok
        ? (S.isAr ? 'تم فك الضغط في: $name' : 'Extracted to: $name')
        : (S.isAr ? 'فشل فك الضغط' : 'Extraction failed'));
  }

  void _handleMenu(String value) {
    if (value == 'compress') _compressAll();
  }

  Future<void> _compressAll() async {
    final files = _items.whereType<File>().toList();
    if (files.isEmpty) {
      _snack(S.isAr ? 'لا توجد ملفات للضغط' : 'No files to compress');
      return;
    }
    final dirName = p.basename(widget.directory.path);
    final out     = p.join(widget.directory.path, '$dirName.zip');
    final zip     = await ArchiveService.createZip(files, out);
    _load();
    _snack(zip != null
        ? (S.isAr ? 'تم الضغط: $dirName.zip' : 'Compressed: $dirName.zip')
        : (S.isAr ? 'فشل الضغط' : 'Failed'));
  }

  // ── Folder picker (shows categories) ────────────────────────────────────

  Future<Directory?> _pickFolder() async {
    return showModalBottomSheet<Directory>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.9,
          minChildSize: 0.3,
          expand: false,
          builder: (ctx, scroll) => Column(children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Text(S.isAr ? 'اختر الوجهة' : 'Choose destination',
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 16)),
            const Divider(),
            Expanded(
              child: _FolderPickerList(
                currentPath: widget.directory.path,
                onPick: (dir) => Navigator.pop(ctx, dir),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<String?> _promptName(String hint, {String? initial}) =>
      showDialog<String>(
        context: context,
        builder: (_) {
          final ctrl = TextEditingController(text: initial);
          return AlertDialog(
            title: Text(hint, style: GoogleFonts.cairo()),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              textDirection: S.textDir,
              style: GoogleFonts.cairo(),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: GoogleFonts.cairo(color: Colors.black38),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(S.cancel, style: GoogleFonts.cairo())),
              TextButton(
                  onPressed: () => Navigator.pop(context, ctrl.text.trim()),
                  child: Text(
                    S.isAr ? 'حفظ' : 'Save',
                    style: GoogleFonts.cairo(color: const Color(0xFFE8904A)),
                  )),
            ],
          );
        },
      );

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg, style: GoogleFonts.cairo()),
            duration: const Duration(seconds: 2)));
  }

  Widget _entityIcon(FileSystemEntity entity, double size) {
    if (entity is Directory) {
      return Container(
        width: size, height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFE8904A).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.folder_rounded,
            color: const Color(0xFFE8904A), size: size * 0.6),
      );
    }
    if (entity is File) {
      final type = AppFilesService.typeOf(entity);
      final ext  = p.extension(entity.path).toLowerCase();
      switch (type) {
        case AppFileType.image:
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(entity,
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
    return Icon(Icons.help_outline_rounded, size: size);
  }

  Widget _badge(String lbl, Color color, double size) => Container(
        width: size, height: size,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(8)),
        child: Center(
          child: Text(lbl,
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

// ── Folder picker list widget ─────────────────────────────────────────────────

class _FolderPickerList extends StatefulWidget {
  final String currentPath;
  final void Function(Directory) onPick;

  const _FolderPickerList(
      {required this.currentPath, required this.onPick});

  @override
  State<_FolderPickerList> createState() => _FolderPickerListState();
}

class _FolderPickerListState extends State<_FolderPickerList> {
  List<({String key, Directory dir})> _cats = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cats = await AppFilesService.getCategoryDirs();
    if (mounted) setState(() { _cats = cats; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE8904A)));
    }
    return ListView(
      children: [
        for (final cat in _cats) ...[
          _catTile(cat.key, cat.dir),
          // Show subdirectories
          ..._subDirs(cat.dir).map((d) => _subDirTile(d)),
        ],
      ],
    );
  }

  List<Directory> _subDirs(Directory dir) {
    try {
      return dir.listSync().whereType<Directory>().toList();
    } catch (_) {
      return [];
    }
  }

  Widget _catTile(String key, Directory dir) {
    final meta  = kCategories[key]!;
    final isAr  = S.isAr;
    final isCurrent = dir.path == widget.currentPath;
    return ListTile(
      leading: Icon(meta.icon, color: meta.color),
      title: Text(isAr ? meta.nameAr : meta.nameEn,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
      trailing: isCurrent
          ? const Icon(Icons.block_rounded, color: Colors.black26, size: 18)
          : const Icon(Icons.chevron_right_rounded, color: Colors.black38),
      onTap: isCurrent ? null : () => widget.onPick(dir),
    );
  }

  Widget _subDirTile(Directory dir) {
    final name = p.basename(dir.path);
    final isCurrent = dir.path == widget.currentPath;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 40, right: 16),
      leading: Icon(Icons.folder_rounded,
          color: isCurrent ? Colors.black26 : const Color(0xFFE8904A),
          size: 20),
      title: Text(name,
          style: GoogleFonts.cairo(fontSize: 13, color: Colors.black87)),
      onTap: isCurrent ? null : () => widget.onPick(dir),
    );
  }
}
