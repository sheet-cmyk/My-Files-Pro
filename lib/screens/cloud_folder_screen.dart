import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../l10n/strings.dart';
import '../services/drive_upload_service.dart';
import '../services/file_ops_service.dart';
import '../services/mega_service.dart';
import 'mega_login_screen.dart';
import '../services/storage_service.dart';

// ─── Cloud folder type ────────────────────────────────────────────────────────

enum CloudFolderType { drive, mega }

extension CloudFolderTypeX on CloudFolderType {
  String get dirName   => this == CloudFolderType.drive ? 'Google Drive' : 'MEGA';
  String get label     => this == CloudFolderType.drive ? 'Google Drive' : 'MEGA';
  Color  get color     => this == CloudFolderType.drive
      ? const Color(0xFF4285F4) : const Color(0xFFD90007);
}

// ─── Upload status ────────────────────────────────────────────────────────────

enum _UpStatus { uploading, done, error }

// ─── Screen ───────────────────────────────────────────────────────────────────

class CloudFolderScreen extends StatefulWidget {
  final CloudFolderType type;
  const CloudFolderScreen({super.key, required this.type});

  @override
  State<CloudFolderScreen> createState() => _CloudFolderScreenState();

  /// Trigger upload for a file that was moved/copied into a cloud dir externally.
  static Future<void> uploadFile(CloudFolderType type, File file) async {
    if (type == CloudFolderType.drive) {
      DriveUploadService.uploadFile(file); // fire and forget
    } else {
      try {
        await const MethodChannel('com.example.file_manager_app/storage')
            .invokeMethod('shareFileToMega', {'path': file.path});
      } catch (_) {}
    }
  }
}

class _CloudFolderScreenState extends State<CloudFolderScreen> with LocaleAware<CloudFolderScreen> {
List<File> _files   = [];
  bool _loading       = true;
  bool _authOk        = false;
  bool _checkingAuth  = true;
  // Restore progress: null = not restoring, 0..n = in progress
  int? _restoreDone;
  int  _restoreTotal  = 0;

  late Directory _dir;

  final Map<String, _UpStatus> _status = {};
  final Set<String> _selected = {};
  bool get _selectionMode => _selected.isNotEmpty;

  // ── Init ──────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _prepareDir();
    await _checkAuth();
    // Restore from MEGA only when the local folder is empty (fresh install).
    // Skipping restore when files exist prevents re-downloading intentionally
    // deleted files on every screen open.
    if (widget.type == CloudFolderType.mega && _authOk) {
      final localFiles = _dir.listSync().whereType<File>().toList();
      if (localFiles.isEmpty) {
        await _restoreFromMega();
      }
    }
    await _loadFiles();
  }

  Future<void> _restoreFromMega() async {
    if (mounted) setState(() { _restoreDone = 0; _restoreTotal = 0; });
    final count = await MegaService.instance.syncToDirectory(
      _dir,
      onProgress: (done, total) {
        if (mounted) setState(() { _restoreDone = done; _restoreTotal = total; });
      },
    );
    if (mounted) setState(() => _restoreDone = null);
    if (count > 0) {
      _snack(S.isAr ? 'تم استرجاع $count ملف من MEGA' : 'Restored $count file(s) from MEGA');
    }
  }

  Future<void> _prepareDir() async {
    final root = await StorageService.getRootDir();
    _dir = Directory('${root.path}/${widget.type.dirName}');
    if (!await _dir.exists()) await _dir.create(recursive: true);
  }

  Future<void> _checkAuth() async {
    setState(() => _checkingAuth = true);
    bool ok;
    if (widget.type == CloudFolderType.drive) {
      ok = await DriveUploadService.isSignedIn();
    } else {
      // MEGA: check if user has saved credentials then restore session
      ok = await MegaService.instance.isLoggedIn();
      if (ok) ok = await MegaService.instance.restoreSession();
    }
    if (mounted) setState(() { _authOk = ok; _checkingAuth = false; });
  }

  Future<void> _loadFiles() async {
    setState(() => _loading = true);
    try {
      final list = _dir
          .listSync()
          .whereType<File>()
          .where((f) => !p.basename(f.path).startsWith('.'))
          .toList()
        ..sort((a, b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
      if (mounted) {
        setState(() { _files = list; _loading = false; });
        // Auto-upload any file that has no status (added externally via move/copy)
        for (final f in list) {
          if (!_status.containsKey(f.path) && _authOk) {
            _autoUpload(f);
          }
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _autoUpload(File file) async {
    if (!mounted) return;
    setState(() => _status[file.path] = _UpStatus.uploading);
    final ok = widget.type == CloudFolderType.drive
        ? await DriveUploadService.uploadFile(file)
        : await _sendToMega(file);
    if (mounted) {
      setState(() => _status[file.path] = ok ? _UpStatus.done : _UpStatus.error);
    }
  }

  // ── Add file ──────────────────────────────────────────────────────────────

  Future<void> _showAddOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Center(child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            )),
            const SizedBox(height: 16),
            Text(S.isAr ? 'إضافة ملف' : 'Add File',
                style: GoogleFonts.cairo(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _addOptionTile(
              icon: Icons.camera_alt_rounded,
              color: const Color(0xFFE8904A),
              label: S.isAr ? 'التقاط صورة' : 'Take Photo',
              value: 'camera',
            ),
            const SizedBox(height: 10),
            _addOptionTile(
              icon: Icons.folder_open_rounded,
              color: const Color(0xFF4A90D9),
              label: S.isAr ? 'اختيار ملف' : 'Pick File',
              value: 'pick',
            ),
          ]),
        ),
      ),
    );

    if (choice == null || !mounted) return;

    File? src;
    if (choice == 'camera') {
      final img = await ImagePicker()
          .pickImage(source: ImageSource.camera, imageQuality: 92);
      if (img == null) return;
      src = File(img.path);
    } else {
      final res = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (res?.files.single.path == null) return;
      src = File(res!.files.single.path!);
    }

    await _processFile(src);
  }

  Widget _addOptionTile({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return GestureDetector(
      onTap: () => Navigator.pop(context, value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Text(label, style: GoogleFonts.cairo(
              fontSize: 15, fontWeight: FontWeight.w700, color: color)),
        ]),
      ),
    );
  }

  Future<void> _processFile(File src) async {
    // 1. For Drive: ensure signed in before we even copy the file
    if (widget.type == CloudFolderType.drive && !_authOk) {
      final signedIn = await DriveUploadService.signIn();
      if (!mounted) return;
      setState(() => _authOk = signedIn);
      if (!signedIn) {
        _snack(S.isAr ? 'فشل تسجيل الدخول — تعذّر الرفع' : 'Sign-in failed — upload skipped');
        return;
      }
    }

    // 2. Save locally
    final ext  = p.extension(src.path).replaceFirst('.', '');
    final base = p.basenameWithoutExtension(src.path);
    final name = StorageService.generateName(base.isNotEmpty ? base : 'file', ext.isNotEmpty ? ext : 'bin');
    final dest = File('${_dir.path}/$name');
    final local = await src.copy(dest.path);

    // 3. Show in list immediately with uploading status
    setState(() {
      _files.insert(0, local);
      _status[local.path] = _UpStatus.uploading;
    });

    // 4. Upload
    bool ok;
    if (widget.type == CloudFolderType.drive) {
      ok = await DriveUploadService.uploadFile(local);
    } else {
      ok = await _sendToMega(local);
      // MEGA requires one confirmation tap inside the MEGA app
      if (ok && mounted) {
        _snack(S.isAr ? 'أكمل الرفع داخل تطبيق MEGA' : 'Complete upload inside MEGA app');
      }
    }

    if (mounted) {
      setState(() => _status[local.path] = ok ? _UpStatus.done : _UpStatus.error);
    }
  }

  // ── Paste from clipboard ─────────────────────────────────────────────────

  Future<void> _paste() async {
    final isCut = FileClipboard.isCut;
    final items = FileClipboard.items.whereType<File>().toList();
    FileClipboard.clear();
    setState(() {}); // hide paste button immediately
    for (final src in items) {
      await _processFile(src);
      if (isCut) {
        try { await src.delete(); } catch (_) {}
      }
    }
  }

  // ── MEGA upload via MegaService ──────────────────────────────────────────

  Future<bool> _sendToMega(File file) =>
      MegaService.instance.uploadFile(file);

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, style: GoogleFonts.cairo()),
          duration: const Duration(seconds: 3)),
    );
  }

  // ── Auth helpers ──────────────────────────────────────────────────────────

  Future<void> _signInDrive() async {
    final ok = await DriveUploadService.signIn();
    if (mounted) {
      setState(() => _authOk = ok);
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(S.isAr ? 'فشل تسجيل الدخول' : 'Sign-in failed',
              style: GoogleFonts.cairo()),
          backgroundColor: Colors.red,
        ));
      } else {
        // retry pending uploads
        for (final f in _files) {
          if (_status[f.path] == _UpStatus.error) _retryUpload(f);
        }
      }
    }
  }

  Future<void> _retryUpload(File file) async {
    setState(() => _status[file.path] = _UpStatus.uploading);
    final ok = widget.type == CloudFolderType.drive
        ? await DriveUploadService.uploadFile(file)
        : await _sendToMega(file);
    if (mounted) {
      setState(() => _status[file.path] =
          ok ? _UpStatus.done : _UpStatus.error);
    }
  }

  Future<void> _deleteFile(File file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(S.isAr ? 'حذف الملف' : 'Delete File',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
        content: Text(
            S.isAr ? 'هل تريد حذف "${p.basename(file.path)}"؟' : 'Delete "${p.basename(file.path)}"?',
            style: GoogleFonts.cairo()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: Text(S.cancel, style: GoogleFonts.cairo())),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete, style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = p.basename(file.path);
    await file.delete();
    setState(() {
      _files.remove(file);
      _status.remove(file.path);
    });
    if (widget.type == CloudFolderType.mega && _authOk) {
      final deleted = await MegaService.instance.deleteFileByName(name);
      if (mounted) {
        _snack(deleted
            ? (S.isAr ? 'تم الحذف من MEGA' : 'Deleted from MEGA')
            : (S.isAr ? 'تعذّر الحذف من MEGA' : 'Could not delete from MEGA'));
      }
    }
  }

  // ── Selection mode ───────────────────────────────────────────────────────

  void _toggleSelect(File file) {
    setState(() {
      if (_selected.contains(file.path)) {
        _selected.remove(file.path);
      } else {
        _selected.add(file.path);
      }
    });
  }

  void _copySelected() {
    final files = _files.where((f) => _selected.contains(f.path)).toList();
    FileClipboard.copy(files);
    setState(() => _selected.clear());
    _snack(S.isAr ? 'تم نسخ ${files.length} ملف' : '${files.length} file(s) copied');
  }

  void _cutSelected() {
    final files = _files.where((f) => _selected.contains(f.path)).toList();
    FileClipboard.cut(files);
    setState(() => _selected.clear());
    _snack(S.isAr ? 'تم قص ${files.length} ملف' : '${files.length} file(s) cut');
  }

  Future<void> _deleteSelected() async {
    final count = _selected.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(S.isAr ? 'حذف الملفات' : 'Delete Files',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
        content: Text(
            S.isAr ? 'حذف $count ملف؟' : 'Delete $count file(s)?',
            style: GoogleFonts.cairo()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(S.cancel, style: GoogleFonts.cairo())),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete, style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final toDelete = _files.where((f) => _selected.contains(f.path)).toList();
    int cloudDeleted = 0;
    for (final file in toDelete) {
      try { await file.delete(); } catch (_) {}
      if (widget.type == CloudFolderType.mega && _authOk) {
        final ok = await MegaService.instance.deleteFileByName(p.basename(file.path));
        if (ok) cloudDeleted++;
      }
    }
    if (widget.type == CloudFolderType.mega && _authOk && mounted) {
      _snack(cloudDeleted == toDelete.length
          ? (S.isAr ? 'تم حذف ${toDelete.length} ملف من MEGA' : 'Deleted ${toDelete.length} file(s) from MEGA')
          : (S.isAr ? 'حُذف $cloudDeleted من أصل ${toDelete.length} من MEGA' : 'Deleted $cloudDeleted/${toDelete.length} from MEGA'));
    }
    if (mounted) {
      setState(() {
        _files.removeWhere((f) => _selected.contains(f.path));
        _status.removeWhere((k, _) => _selected.contains(k));
        _selected.clear();
      });
    }
  }

  Future<void> _moveSelected() async {
    final selectedFiles = _files.where((f) => _selected.contains(f.path)).toList();
    if (selectedFiles.isEmpty) return;

    final destDir = await showModalBottomSheet<Directory>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MoveDestPicker(currentType: widget.type),
    );
    if (destDir == null || !mounted) return;

    setState(() => _selected.clear());

    final destName = p.basename(destDir.path);
    CloudFolderType? destCloud;
    if (destName == 'Google Drive') destCloud = CloudFolderType.drive;
    if (destName == 'MEGA') destCloud = CloudFolderType.mega;

    for (final src in selectedFiles) {
      final name = p.basename(src.path);
      final dest = File('${destDir.path}/$name');
      try {
        await src.rename(dest.path);
        if (destCloud != null) CloudFolderScreen.uploadFile(destCloud, dest);
      } catch (_) {}
    }

    await _loadFiles();
    if (mounted) {
      _snack(S.isAr
          ? 'تم نقل ${selectedFiles.length} ملف'
          : 'Moved ${selectedFiles.length} file(s)');
    }
  }

  Widget _buildSelectionBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _selBarBtn(Icons.copy_rounded,
                S.isAr ? 'نسخ' : 'Copy', _copySelected),
            _selBarBtn(Icons.content_cut_rounded,
                S.isAr ? 'قص' : 'Cut', _cutSelected),
            _selBarBtn(Icons.drive_file_move_rounded,
                S.isAr ? 'نقل' : 'Move', _moveSelected),
            _selBarBtn(Icons.delete_outline_rounded,
                S.isAr ? 'حذف' : 'Delete', _deleteSelected,
                isDestructive: true),
          ],
        ),
      ),
    );
  }

  Widget _selBarBtn(IconData icon, String label, VoidCallback onTap,
      {bool isDestructive = false}) {
    final btnColor = isDestructive ? Colors.red : widget.type.color;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: btnColor, size: 24),
          const SizedBox(height: 4),
          Text(label,
              style: GoogleFonts.cairo(
                  fontSize: 11,
                  color: btnColor,
                  fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDrive = widget.type == CloudFolderType.drive;
    final color   = widget.type.color;

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected.clear());
      },
      child: Directionality(
        textDirection: S.textDir,
        child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: _selectionMode ? Colors.black87 : color,
          foregroundColor: Colors.white,
          leading: _selectionMode
              ? IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _selected.clear()),
                )
              : null,
          title: _selectionMode
              ? Text(
                  '${_selected.length} ${S.isAr ? 'محدد' : 'selected'}',
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w800, color: Colors.white),
                )
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  isDrive ? _driveIcon(22) : _megaIcon(22),
                  const SizedBox(width: 8),
                  Text(widget.type.label,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
          actions: _selectionMode
              ? [
                  IconButton(
                    icon: const Icon(Icons.select_all_rounded),
                    tooltip: S.isAr ? 'تحديد الكل' : 'Select all',
                    onPressed: () => setState(
                        () => _selected.addAll(_files.map((f) => f.path))),
                  ),
                ]
              : [
                  if (FileClipboard.hasContent)
                    IconButton(
                      icon: const Icon(Icons.content_paste_rounded),
                      tooltip: S.isAr ? 'لصق' : 'Paste',
                      onPressed: _paste,
                    ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _loadFiles,
                  ),
                  if (isDrive && _authOk)
                    IconButton(
                      icon: const Icon(Icons.logout_rounded),
                      tooltip: S.isAr ? 'تسجيل الخروج' : 'Sign out',
                      onPressed: () async {
                        await DriveUploadService.signOut();
                        if (mounted) setState(() => _authOk = false);
                      },
                    ),
                ],
        ),
        body: Column(children: [
          // Auth banner
          if (!_checkingAuth && !_authOk) _buildAuthBanner(),
          // Restore progress banner
          if (_restoreDone != null) _buildRestoreBanner(),
          // File list
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFE8904A)))
                : _files.isEmpty
                    ? _buildEmpty()
                    : RefreshIndicator(
                        onRefresh: _loadFiles,
                        color: color,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                          itemCount: _files.length,
                          itemBuilder: (_, i) => _buildFileTile(_files[i]),
                        ),
                      ),
          ),
        ]),
        bottomNavigationBar: _selectionMode ? _buildSelectionBar() : null,
        floatingActionButton: _selectionMode
            ? null
            : FloatingActionButton.extended(
                backgroundColor: color,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_rounded),
                label: Text(S.isAr ? 'إضافة ملف' : 'Add File',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
                onPressed: _showAddOptions,
              ),
      ),
      ),
    );
  }

  Widget _buildRestoreBanner() {
    final done  = _restoreDone ?? 0;
    final total = _restoreTotal;
    final pct   = total > 0 ? done / total : null;
    return Container(
      color: const Color(0xFFD90007).withValues(alpha: 0.10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        SizedBox(
          width: 18, height: 18,
          child: CircularProgressIndicator(
            value: pct,
            strokeWidth: 2,
            color: const Color(0xFFD90007),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            total > 0
                ? (S.isAr
                    ? 'جاري استرجاع الملفات... $done / $total'
                    : 'Restoring files... $done / $total')
                : (S.isAr ? 'جاري التحقق من MEGA...' : 'Checking MEGA...'),
            style: GoogleFonts.cairo(
                fontSize: 12,
                color: const Color(0xFFD90007),
                fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }

  Widget _buildAuthBanner() {
    final isDrive = widget.type == CloudFolderType.drive;
    final color   = widget.type.color;
    return Container(
      color: color.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Icon(Icons.account_circle_rounded, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            S.isAr
                ? 'سجّل دخولك لتفعيل الحفظ التلقائي'
                : 'Sign in to enable auto-upload',
            style: GoogleFonts.cairo(
                fontSize: 12, color: color, fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: isDrive ? _signInDrive : _signInMega,
          child: Text(S.isAr ? 'دخول' : 'Sign in',
              style: GoogleFonts.cairo(color: color, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }

  Future<void> _signInMega() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const MegaLoginScreen()),
    );
    if (ok == true && mounted) {
      setState(() => _authOk = true);
      await _restoreFromMega();
      await _loadFiles();
    }
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.cloud_upload_outlined,
            size: 72, color: widget.type.color.withValues(alpha: 0.4)),
        const SizedBox(height: 12),
        Text(
          S.isAr ? 'لا توجد ملفات بعد' : 'No files yet',
          style: GoogleFonts.cairo(
              fontSize: 17, fontWeight: FontWeight.w700,
              color: Colors.black54),
        ),
        const SizedBox(height: 6),
        Text(
          S.isAr
              ? 'أي ملف تضيفه يُرفع تلقائياً إلى ${widget.type.label}'
              : 'Files are auto-uploaded to ${widget.type.label}',
          style: GoogleFonts.cairo(fontSize: 12, color: Colors.black38),
          textAlign: TextAlign.center,
        ),
      ]),
    );
  }

  Widget _buildFileTile(File file) {
    final name       = p.basename(file.path);
    final ext        = p.extension(name).toLowerCase();
    final status     = _status[file.path];
    final isSelected = _selected.contains(file.path);

    return GestureDetector(
      onTap: _selectionMode
          ? () => _toggleSelect(file)
          : () => OpenFile.open(file.path),
      onLongPress: () => _toggleSelect(file),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? widget.type.color.withValues(alpha: 0.13)
              : Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? widget.type.color : _borderColor(status),
            width: isSelected ? 2 : 1.5,
          ),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.07),
              blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Row(children: [
          // File icon with selection badge
          Stack(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: _fileColor(ext).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _isImage(ext)
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(file, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Icon(Icons.broken_image_rounded,
                                  color: _fileColor(ext))),
                    )
                  : Icon(_fileIcon(ext), color: _fileColor(ext), size: 24),
            ),
            if (isSelected)
              Positioned(
                top: 0, right: 0,
                child: Container(
                  width: 16, height: 16,
                  decoration: BoxDecoration(
                    color: widget.type.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 10),
                ),
              ),
          ]),
          const SizedBox(width: 12),
          // Name + size
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.cairo(
                        fontSize: 13, fontWeight: FontWeight.w700,
                        color: Colors.black87),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(_fileSize(file),
                    style: GoogleFonts.cairo(
                        fontSize: 11, color: Colors.black45)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Upload status
          _buildStatusIcon(status),
        ]),
      ),
    );
  }

  Widget _buildStatusIcon(_UpStatus? status) {
    if (status == null) {
      // File exists locally but has never been uploaded yet
      return Icon(Icons.cloud_upload_outlined,
          color: Colors.grey.shade400, size: 20);
    }
    switch (status) {
      case _UpStatus.uploading:
        return SizedBox(
          width: 20, height: 20,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: widget.type.color),
        );
      case _UpStatus.done:
        return Icon(Icons.cloud_done_rounded,
            color: widget.type.color, size: 22);
      case _UpStatus.error:
        return GestureDetector(
          onTap: () => _retryUpload(_files.firstWhere(
              (f) => _status[f.path] == _UpStatus.error, orElse: () => _files.first)),
          child: const Icon(Icons.cloud_off_rounded,
              color: Colors.red, size: 22),
        );
    }
  }

  Color _borderColor(_UpStatus? s) {
    if (s == null) return Colors.transparent;
    switch (s) {
      case _UpStatus.uploading: return widget.type.color.withValues(alpha: 0.4);
      case _UpStatus.done:      return Colors.green.withValues(alpha: 0.4);
      case _UpStatus.error:     return Colors.red.withValues(alpha: 0.4);
    }
  }

  // ── Icon helpers ──────────────────────────────────────────────────────────

  bool _isImage(String ext) =>
      ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic']
          .contains(ext);

  IconData _fileIcon(String ext) {
    if (ext == '.pdf') return Icons.picture_as_pdf_rounded;
    if (['.doc', '.docx'].contains(ext)) return Icons.article_rounded;
    if (['.xls', '.xlsx'].contains(ext)) return Icons.table_chart_rounded;
    if (['.mp4', '.mov', '.avi'].contains(ext)) return Icons.videocam_rounded;
    if (['.mp3', '.aac', '.m4a'].contains(ext)) return Icons.music_note_rounded;
    if (_isImage(ext)) return Icons.image_rounded;
    return Icons.insert_drive_file_rounded;
  }

  Color _fileColor(String ext) {
    if (ext == '.pdf') return Colors.red;
    if (['.doc', '.docx'].contains(ext)) return const Color(0xFF2563EB);
    if (['.xls', '.xlsx'].contains(ext)) return Colors.green;
    if (['.mp4', '.mov', '.avi'].contains(ext)) return Colors.purple;
    if (['.mp3', '.aac', '.m4a'].contains(ext)) return Colors.orange;
    if (_isImage(ext)) return const Color(0xFF42A5F5);
    return Colors.blueGrey;
  }

  String _fileSize(File f) {
    try {
      final b = f.lengthSync();
      if (b < 1024)       return '$b B';
      if (b < 1048576)    return '${(b / 1024).toStringAsFixed(1)} KB';
      return '${(b / 1048576).toStringAsFixed(1)} MB';
    } catch (_) {
      return '';
    }
  }

  // ── Brand icons ───────────────────────────────────────────────────────────

  Widget _driveIcon(double size) => SizedBox(
        width: size, height: size,
        child: CustomPaint(painter: DriveIconPainter()),
      );

  Widget _megaIcon(double size) => Container(
        width: size, height: size,
        decoration: const BoxDecoration(
            color: Color(0xFFD90007), shape: BoxShape.circle),
        child: Center(
          child: Text('M',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.65,
                  fontWeight: FontWeight.w900,
                  height: 1.0)),
        ),
      );
}

// ─── Google Drive icon painter ────────────────────────────────────────────────

class DriveIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
        Path()..moveTo(0,h)..lineTo(w*.35,h)..lineTo(w*.175,h*.65)..close(),
        Paint()..color = const Color(0xFF0F9D58));
    canvas.drawPath(
        Path()..moveTo(w*.35,h)..lineTo(w,h)..lineTo(w*.65,h*.35)
            ..lineTo(w*.5,h*.65)..close(),
        Paint()..color = const Color(0xFF4285F4));
    canvas.drawPath(
        Path()..moveTo(w*.175,h*.65)..lineTo(w*.35,h)..lineTo(w*.5,h*.65)
            ..lineTo(w*.65,h*.35)..lineTo(w*.5,0)..close(),
        Paint()..color = const Color(0xFFFBBC04));
  }
  @override bool shouldRepaint(_) => false;
}

// ─── Public card widget used in folders_screen ───────────────────────────────

class CloudFolderCard extends StatelessWidget {
  final CloudFolderType type;
  final int fileCount;
  final VoidCallback onTap;

  const CloudFolderCard({
    super.key,
    required this.type,
    required this.fileCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDrive = type == CloudFolderType.drive;
    final color   = type.color;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDrive
                ? [const Color(0xFFE8F0FE), const Color(0xFFC5D7F5)]
                : [const Color(0xFFFFE9E9), const Color(0xFFFFCCCC)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: color.withValues(alpha: 0.35), width: 1.5),
          boxShadow: [BoxShadow(
              color: color.withValues(alpha: 0.15),
              blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // File count badge
                  Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text('$fileCount',
                          style: GoogleFonts.cairo(
                              fontSize: 12, fontWeight: FontWeight.w800,
                              color: color)),
                    ),
                  ),
                  // Brand icon
                  Container(
                    width: 50, height: 50,
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.7),
                        shape: BoxShape.circle),
                    child: Center(
                      child: isDrive
                          ? SizedBox(
                              width: 28, height: 28,
                              child: CustomPaint(painter: DriveIconPainter()))
                          : Text('M',
                              style: TextStyle(
                                  color: color,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0)),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              // Auto-sync badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.sync_rounded, size: 11, color: color),
                  const SizedBox(width: 3),
                  Text(S.isAr ? 'مزامنة تلقائية' : 'Auto-sync',
                      style: GoogleFonts.cairo(
                          fontSize: 9, color: color,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(height: 4),
              Text(type.label,
                  style: GoogleFonts.cairo(
                      fontSize: 15, fontWeight: FontWeight.w800, color: color),
                  textAlign: TextAlign.right),
              const SizedBox(height: 2),
              Text('$fileCount ${S.filesUnit}',
                  style: GoogleFonts.cairo(
                      fontSize: 11, color: color.withValues(alpha: 0.7))),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Move destination picker ──────────────────────────────────────────────────

class _MoveDestPicker extends StatefulWidget {
  final CloudFolderType currentType;
  const _MoveDestPicker({required this.currentType});

  @override
  State<_MoveDestPicker> createState() => _MoveDestPickerState();
}

class _MoveDestPickerState extends State<_MoveDestPicker> {
  List<Directory> _folders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await StorageService.getFolders();
    final regular = all.where((d) {
      final n = StorageService.basename(d.path);
      return n != 'Google Drive' && n != 'MEGA';
    }).toList();

    final root = await StorageService.getRootDir();
    final otherType = widget.currentType == CloudFolderType.drive
        ? CloudFolderType.mega
        : CloudFolderType.drive;
    final otherDir = Directory('${root.path}/${otherType.dirName}');

    if (mounted) {
      setState(() {
        _folders = [otherDir, ...regular];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text(
            S.isAr ? 'اختر وجهة النقل' : 'Choose destination',
            style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: Color(0xFFE8904A)),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: _folders.length,
                itemBuilder: (_, i) {
                  final dir  = _folders[i];
                  final name = StorageService.basename(dir.path);
                  final isDriveDir = name == 'Google Drive';
                  final isMegaDir  = name == 'MEGA';
                  final isCloud    = isDriveDir || isMegaDir;
                  return ListTile(
                    leading: isCloud
                        ? (isDriveDir
                            ? SizedBox(
                                width: 28, height: 28,
                                child: CustomPaint(painter: DriveIconPainter()))
                            : Container(
                                width: 28, height: 28,
                                decoration: const BoxDecoration(
                                    color: Color(0xFFD90007),
                                    shape: BoxShape.circle),
                                child: const Center(
                                  child: Text('M',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                          height: 1.0)),
                                ),
                              ))
                        : Text(
                            StorageService.folderEmojis[name] ?? '📁',
                            style: const TextStyle(fontSize: 22),
                          ),
                    title: Text(name,
                        style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                    onTap: () => Navigator.pop(context, dir),
                  );
                },
              ),
            ),
        ]),
      ),
    );
  }
}
