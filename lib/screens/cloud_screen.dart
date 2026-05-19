import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../l10n/strings.dart';
import '../services/cloud_service.dart';

enum _Sort { nameAsc, nameDesc }

class CloudScreen extends StatefulWidget {
  const CloudScreen({super.key});

  @override
  State<CloudScreen> createState() => _CloudScreenState();
}

class _CloudScreenState extends State<CloudScreen> with LocaleAware<CloudScreen> {
  bool _loading = true;

  // null = root level
  Reference? _currentFolder;
  String     _currentFolderName = '';

  List<Reference>      _folders     = [];
  List<Reference>      _files       = [];
  Map<String, String>  _folderNames = {};

  String? _uploading;
  double  _uploadProgress = 0;
  _Sort   _sort = _Sort.nameAsc;

  // ── Life-cycle ───────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    if (CloudService.isSignedIn) _refresh();
    else setState(() => _loading = false);
  }

  // ── Data ─────────────────────────────────────────────────────────────────────

  Future<void> _refresh() async {
    setState(() => _loading = true);
    if (_currentFolder == null) {
      final result = await CloudService.listRoot();
      _folders = result.folders;
      _files   = result.files;
      final names = <String, String>{};
      for (final f in _folders) {
        names[f.fullPath] = await CloudService.getFolderDisplayName(f);
      }
      _folderNames = names;
    } else {
      _files   = await CloudService.listFilesInFolder(_currentFolder!);
      _folders = [];
    }
    _applySort();
    if (mounted) setState(() => _loading = false);
  }

  void _applySort() {
    final asc = _sort == _Sort.nameAsc;
    _folders.sort((a, b) {
      final na = _folderNames[a.fullPath] ?? a.name;
      final nb = _folderNames[b.fullPath] ?? b.name;
      return asc ? na.compareTo(nb) : nb.compareTo(na);
    });
    _files.sort((a, b) => asc ? a.name.compareTo(b.name) : b.name.compareTo(a.name));
  }

  // ── Auth ─────────────────────────────────────────────────────────────────────

  Future<void> _signIn() async {
    setState(() => _loading = true);
    final user = await CloudService.signInWithGoogle();
    if (user != null) {
      await _refresh();
    } else if (mounted) {
      setState(() => _loading = false);
      _snack(S.authFailed, error: true);
    }
  }

  Future<void> _signOut() async {
    await CloudService.signOut();
    if (mounted) {
      setState(() {
        _folders = [];
        _files   = [];
        _currentFolder     = null;
        _currentFolderName = '';
      });
    }
  }

  // ── Navigation ───────────────────────────────────────────────────────────────

  void _openFolder(Reference ref) {
    setState(() {
      _currentFolder     = ref;
      _currentFolderName = _folderNames[ref.fullPath] ?? ref.name;
    });
    _refresh();
  }

  void _goBack() {
    setState(() {
      _currentFolder     = null;
      _currentFolderName = '';
    });
    _refresh();
  }

  // ── Folder operations ────────────────────────────────────────────────────────

  Future<void> _createFolder() async {
    final name = await _inputDialog(title: S.createFolder, hint: S.folderNameHint);
    if (name == null || name.trim().isEmpty) return;
    setState(() => _loading = true);
    final err = await CloudService.createFolder(name.trim());
    if (err == null) {
      await _refresh();
    } else if (mounted) {
      setState(() => _loading = false);
      _snack('${S.cloudError}: $err', error: true);
    }
  }

  Future<void> _renameFolder(Reference ref) async {
    final current = _folderNames[ref.fullPath] ?? ref.name;
    final name = await _inputDialog(
      title:   S.renameFolder,
      hint:    S.folderNameHint,
      initial: current,
    );
    if (name == null || name.trim().isEmpty || name.trim() == current) return;

    // try server-side rename; falls back to display-name only on error
    setState(() => _loading = true);
    final ok = await CloudService.renameFolder(ref, name.trim());
    if (ok) {
      await _refresh();
    } else {
      // keep local display name as fallback
      await CloudService.setFolderDisplayName(ref, name.trim());
      setState(() {
        _folderNames[ref.fullPath] = name.trim();
        _loading = false;
      });
    }
  }

  Future<void> _deleteFolder(Reference ref) async {
    if (!await _confirm(S.deleteConfirm)) return;
    setState(() => _loading = true);
    await CloudService.deleteFolderWithContents(ref);
    await _refresh();
  }

  // ── File operations ──────────────────────────────────────────────────────────

  Future<void> _uploadFile() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null) return;

    final uid  = CloudService.currentUser!.uid;
    final dest = _currentFolder != null
        ? '${_currentFolder!.fullPath}/${picked.name}'
        : 'users/$uid/${picked.name}';

    setState(() { _uploading = picked.name; _uploadProgress = 0; });

    await CloudService.uploadFileToPath(
      File(picked.path!),
      dest,
      onProgress: (p) { if (mounted) setState(() => _uploadProgress = p); },
    );

    setState(() => _uploading = null);
    await _refresh();
  }

  Future<void> _shareFile(Reference ref) async {
    final url = await CloudService.getDownloadUrl(ref);
    if (url == null) { _snack(S.cloudError, error: true); return; }
    await Share.share(url, subject: ref.name);
  }

  Future<void> _downloadAndOpen(Reference ref) async {
    final dir  = await getTemporaryDirectory();
    final file = await CloudService.downloadFile(ref, '${dir.path}/${ref.name}');
    if (file != null) await OpenFile.open(file.path);
  }

  Future<void> _moveFile(Reference ref) async {
    if (_folders.isEmpty && _currentFolder == null) {
      _snack(S.cloudEmpty, error: false);
      return;
    }
    // let user pick destination folder from a bottom sheet
    final dest = await _pickFolderSheet(ref);
    if (dest == null) return;
    setState(() => _loading = true);
    await CloudService.moveFile(ref, dest);
    await _refresh();
  }

  Future<String?> _pickFolderSheet(Reference fileRef) async {
    // refresh root folders first if we're inside a folder
    final rootResult = await CloudService.listRoot();
    final choices = rootResult.folders
        .where((f) => f.fullPath != _currentFolder?.fullPath)
        .toList();

    if (!mounted) return null;
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFF5C88A),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(S.moveToFolder,
                  style: GoogleFonts.cairo(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            // root option
            ListTile(
              leading: const Icon(Icons.folder_special_rounded,
                  color: Color(0xFFE8904A)),
              title: Text(S.rootFolder, style: GoogleFonts.cairo()),
              onTap: () => Navigator.pop(
                  context, 'users/${CloudService.currentUser!.uid}'),
            ),
            for (final f in choices)
              ListTile(
                leading:
                    const Icon(Icons.folder_rounded, color: Color(0xFFE8904A)),
                title: Text(_folderNames[f.fullPath] ?? f.name,
                    style: GoogleFonts.cairo()),
                onTap: () => Navigator.pop(context, f.fullPath),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteFile(Reference ref) async {
    if (!await _confirm(S.deleteConfirm)) return;
    await CloudService.deleteRef(ref);
    _refresh();
  }

  // ── Action sheets ────────────────────────────────────────────────────────────

  void _showAddMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFF5C88A),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_currentFolder == null)
              ListTile(
                leading: const Icon(Icons.create_new_folder_rounded,
                    color: Color(0xFFE8904A)),
                title: Text(S.createFolder,
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                onTap: () { Navigator.pop(context); _createFolder(); },
              ),
            ListTile(
              leading: const Icon(Icons.upload_file_rounded,
                  color: Color(0xFFE8904A)),
              title: Text(S.uploadFile,
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
              onTap: () { Navigator.pop(context); _uploadFile(); },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  void _showFolderOptions(Reference ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFF5C88A),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_folderNames[ref.fullPath] ?? ref.name,
                  style: GoogleFonts.cairo(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline_rounded,
                  color: Color(0xFF4A90D9)),
              title: Text(S.renameFolder, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _renameFolder(ref); },
            ),
            ListTile(
              leading:
                  Icon(Icons.delete_rounded, color: Colors.red.shade400),
              title: Text(S.delete,
                  style: GoogleFonts.cairo(color: Colors.red.shade400)),
              onTap: () { Navigator.pop(context); _deleteFolder(ref); },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  void _showFileOptions(Reference ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFF5C88A),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(ref.name,
                  style: GoogleFonts.cairo(
                      fontSize: 14, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded,
                  color: Color(0xFF4A90D9)),
              title: Text(S.openCloudFile, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _downloadAndOpen(ref); },
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded,
                  color: Color(0xFF26A69A)),
              title: Text(S.downloadFile, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _downloadAndOpen(ref); },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded,
                  color: Color(0xFF7B4FDB)),
              title: Text(S.shareLink, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _shareFile(ref); },
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_rounded,
                  color: Color(0xFFE8904A)),
              title: Text(S.moveToFolder, style: GoogleFonts.cairo()),
              onTap: () { Navigator.pop(context); _moveFile(ref); },
            ),
            ListTile(
              leading: Icon(Icons.delete_rounded, color: Colors.red.shade400),
              title: Text(S.delete,
                  style: GoogleFonts.cairo(color: Colors.red.shade400)),
              onTap: () { Navigator.pop(context); _deleteFile(ref); },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  void _snack(String msg, {required bool error}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      backgroundColor: error ? Colors.red.shade400 : Colors.green.shade600,
    ));
  }

  Future<bool> _confirm(String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => Directionality(
            textDirection: S.textDir,
            child: AlertDialog(
              title: Text(message, style: GoogleFonts.cairo()),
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
          ),
        ) ??
        false;
  }

  Future<String?> _inputDialog(
      {required String title, required String hint, String? initial}) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (_) => Directionality(
        textDirection: S.textDir,
        child: AlertDialog(
          title: Text(title, style: GoogleFonts.cairo()),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: GoogleFonts.cairo(),
            decoration: InputDecoration(
                hintText: hint, hintStyle: GoogleFonts.cairo()),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(S.cancel, style: GoogleFonts.cairo())),
            TextButton(
                onPressed: () => Navigator.pop(context, ctrl.text),
                child: Text(S.create, style: GoogleFonts.cairo())),
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: PopScope(
        canPop: _currentFolder == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _currentFolder != null) _goBack();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF5C88A),
          appBar: _buildAppBar(),
          body: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFFE8904A)))
              : CloudService.isSignedIn
                  ? _buildBody()
                  : _buildSignIn(),
          floatingActionButton:
              CloudService.isSignedIn && _uploading == null
                  ? FloatingActionButton(
                      backgroundColor: const Color(0xFFE8904A),
                      foregroundColor: Colors.white,
                      onPressed: _showAddMenu,
                      child: const Icon(Icons.add_rounded, size: 28),
                    )
                  : null,
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xFFE8904A),
      foregroundColor: Colors.white,
      elevation: 0,
      leading: _currentFolder != null
          ? IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _goBack)
          : null,
      title: Text(
        _currentFolder != null ? _currentFolderName : S.cloudStorage,
        style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
      actions: [
        if (CloudService.isSignedIn)
          PopupMenuButton<_Sort>(
            icon: const Icon(Icons.sort_rounded),
            color: const Color(0xFFF5C88A),
            onSelected: (s) {
              setState(() => _sort = s);
              _applySort();
              setState(() {});
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: _Sort.nameAsc,
                  child: Text(S.sortNameAsc, style: GoogleFonts.cairo())),
              PopupMenuItem(
                  value: _Sort.nameDesc,
                  child: Text(S.sortNameDesc, style: GoogleFonts.cairo())),
            ],
          ),
        if (CloudService.isSignedIn && _currentFolder == null)
          IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: S.signOut,
              onPressed: _signOut),
      ],
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────────

  Widget _buildBody() {
    if (_uploading != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircularProgressIndicator(
                value: _uploadProgress,
                color: const Color(0xFFE8904A),
                strokeWidth: 6),
            const SizedBox(height: 24),
            Text('${S.uploading} $_uploading',
                style: GoogleFonts.cairo(fontSize: 14),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('${(_uploadProgress * 100).toInt()}%',
                style: GoogleFonts.cairo(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFE8904A))),
          ]),
        ),
      );
    }

    if (_folders.isEmpty && _files.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('📂', style: TextStyle(fontSize: 72)),
          const SizedBox(height: 16),
          Text(S.cloudEmpty,
              style: GoogleFonts.cairo(fontSize: 16, color: Colors.black54)),
          const SizedBox(height: 8),
          Text('+  ${S.uploadFile}',
              style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: const Color(0xFFE8904A),
                  fontWeight: FontWeight.w600)),
        ]),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: const Color(0xFFE8904A),
      child: CustomScrollView(
        slivers: [
          // user card (root only)
          if (_currentFolder == null && CloudService.currentUser != null)
            SliverToBoxAdapter(child: _buildUserCard()),

          // folders grid
          if (_folders.isNotEmpty) ...[
            SliverToBoxAdapter(child: _sectionTitle(S.folders)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 2.4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _buildFolderCard(_folders[i]),
                  childCount: _folders.length,
                ),
              ),
            ),
          ],

          // files list
          if (_files.isNotEmpty) ...[
            SliverToBoxAdapter(
                child: _sectionTitle(
                    _currentFolder != null ? S.navFiles : S.navFiles)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _buildFileItem(_files[i]),
                  childCount: _files.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Sub-widgets ───────────────────────────────────────────────────────────────

  Widget _buildUserCard() {
    final user = CloudService.currentUser!;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 22,
          backgroundImage:
              user.photoURL != null ? NetworkImage(user.photoURL!) : null,
          backgroundColor: const Color(0xFFE8904A),
          child: user.photoURL == null
              ? const Icon(Icons.person_rounded, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.displayName ?? '',
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 14)),
            Text(user.email ?? '',
                style:
                    GoogleFonts.cairo(fontSize: 11, color: Colors.black54)),
          ]),
        ),
        Text(
          '${_folders.length} ${S.folders}  •  ${_files.length} ${S.filesUnit}',
          style: GoogleFonts.cairo(fontSize: 11, color: Colors.black45),
        ),
      ]),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(title,
          style: GoogleFonts.cairo(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.black54)),
    );
  }

  Widget _buildFolderCard(Reference ref) {
    final name = _folderNames[ref.fullPath] ?? ref.name;
    return GestureDetector(
      onTap: () => _openFolder(ref),
      onLongPress: () => _showFolderOptions(ref),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.7), width: 1.2),
          boxShadow: [
            BoxShadow(
                color: Colors.orange.withValues(alpha: 0.12),
                blurRadius: 8,
                offset: const Offset(0, 4))
          ],
        ),
        child: Row(children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.folder_rounded,
                color: Color(0xFFE8904A), size: 32),
          ),
          Expanded(
            child: Text(name,
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded,
                size: 18, color: Colors.black45),
            onPressed: () => _showFolderOptions(ref),
          ),
        ]),
      ),
    );
  }

  Widget _buildFileItem(Reference ref) {
    final name   = ref.name;
    final isPdf  = name.toLowerCase().endsWith('.pdf');
    final isImg  = RegExp(r'\.(jpg|jpeg|png|webp|gif)$', caseSensitive: false)
        .hasMatch(name);

    final IconData icon;
    final Color    iconColor;
    final Color    iconBg;
    if (isPdf) {
      icon      = Icons.picture_as_pdf_rounded;
      iconColor = Colors.red.shade600;
      iconBg    = Colors.red.withValues(alpha: 0.12);
    } else if (isImg) {
      icon      = Icons.image_rounded;
      iconColor = Colors.purple.shade600;
      iconBg    = Colors.purple.withValues(alpha: 0.12);
    } else {
      icon      = Icons.insert_drive_file_rounded;
      iconColor = Colors.blue.shade600;
      iconBg    = Colors.blue.withValues(alpha: 0.12);
    }

    return GestureDetector(
      onTap: () => _downloadAndOpen(ref),
      onLongPress: () => _showFileOptions(ref),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.6), width: 1.2),
        ),
        child: ListTile(
          leading: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: iconColor),
          ),
          title: Text(name,
              style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w600, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.more_vert_rounded,
                size: 20, color: Colors.black45),
            onPressed: () => _showFileOptions(ref),
          ),
        ),
      ),
    );
  }

  Widget _buildSignIn() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('☁️', style: TextStyle(fontSize: 80)),
          const SizedBox(height: 24),
          Text(S.cloudStorage,
              style: GoogleFonts.cairo(
                  fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(S.cloudSignInDesc,
              style: GoogleFonts.cairo(fontSize: 14, color: Colors.black54),
              textAlign: TextAlign.center),
          const SizedBox(height: 36),
          ElevatedButton.icon(
            icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
            label: Text(S.signInWithGoogle,
                style: GoogleFonts.cairo(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              elevation: 4,
            ),
            onPressed: _signIn,
          ),
        ]),
      ),
    );
  }
}
