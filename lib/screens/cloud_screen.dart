import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import '../l10n/strings.dart';
import '../services/cloud_service.dart';

class CloudScreen extends StatefulWidget {
  const CloudScreen({super.key});

  @override
  State<CloudScreen> createState() => _CloudScreenState();
}

class _CloudScreenState extends State<CloudScreen> {
  bool _loading = true;
  List<Reference> _files = [];
  String? _uploading;
  double _uploadProgress = 0;

  @override
  void initState() {
    super.initState();
    if (CloudService.isSignedIn) {
      _refresh();
    } else {
      _loading = false;
    }
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    _files = await CloudService.listFiles();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _signIn() async {
    setState(() => _loading = true);
    final user = await CloudService.signInWithGoogle();
    if (user != null) {
      await _refresh();
    } else if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(S.authFailed, style: GoogleFonts.cairo()),
          backgroundColor: Colors.red.shade400,
        ),
      );
    }
  }

  Future<void> _signOut() async {
    await CloudService.signOut();
    if (mounted) setState(() => _files = []);
  }

  Future<void> _upload() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null) return;

    setState(() {
      _uploading = picked.name;
      _uploadProgress = 0;
    });

    await CloudService.uploadFile(
      File(picked.path!),
      picked.name,
      onProgress: (p) {
        if (mounted) setState(() => _uploadProgress = p);
      },
    );

    setState(() => _uploading = null);
    await _refresh();
  }

  Future<void> _download(Reference ref) async {
    final dir = await getTemporaryDirectory();
    final file = await CloudService.downloadFile(ref, '${dir.path}/${ref.name}');
    if (file != null) await OpenFile.open(file.path);
  }

  Future<void> _delete(Reference ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.deleteConfirm, style: GoogleFonts.cairo()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(S.cancel, style: GoogleFonts.cairo()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete,
                style: GoogleFonts.cairo(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await CloudService.deleteFile(ref.name);
      _refresh();
    }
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
          title: Text(S.cloudStorage,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
          actions: [
            if (CloudService.isSignedIn)
              IconButton(
                icon: const Icon(Icons.logout_rounded),
                tooltip: S.signOut,
                onPressed: _signOut,
              ),
          ],
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE8904A)))
            : CloudService.isSignedIn
                ? _buildFileList()
                : _buildSignIn(),
        floatingActionButton:
            CloudService.isSignedIn && _uploading == null
                ? FloatingActionButton.extended(
                    backgroundColor: const Color(0xFFE8904A),
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: Text(S.uploadFile,
                        style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                    onPressed: _upload,
                  )
                : null,
      ),
    );
  }

  Widget _buildSignIn() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('☁️', style: TextStyle(fontSize: 80)),
            const SizedBox(height: 24),
            Text(S.cloudStorage,
                style: GoogleFonts.cairo(
                    fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text(S.cloudSignInDesc,
                style: GoogleFonts.cairo(
                    fontSize: 14, color: Colors.black54),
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
                padding: const EdgeInsets.symmetric(
                    horizontal: 32, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                elevation: 4,
              ),
              onPressed: _signIn,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileList() {
    if (_uploading != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                value: _uploadProgress,
                color: const Color(0xFFE8904A),
                strokeWidth: 6,
              ),
              const SizedBox(height: 24),
              Text('${S.uploading} $_uploading',
                  style: GoogleFonts.cairo(fontSize: 14),
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('${(_uploadProgress * 100).toInt()}%',
                  style: GoogleFonts.cairo(
                      fontSize: 32, fontWeight: FontWeight.w800,
                      color: const Color(0xFFE8904A))),
            ],
          ),
        ),
      );
    }

    if (_files.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📂', style: TextStyle(fontSize: 72)),
            const SizedBox(height: 16),
            Text(S.cloudEmpty,
                style: GoogleFonts.cairo(
                    fontSize: 16, color: Colors.black54)),
          ],
        ),
      );
    }

    final user = CloudService.currentUser;
    return RefreshIndicator(
      onRefresh: _refresh,
      color: const Color(0xFFE8904A),
      child: CustomScrollView(
        slivers: [
          if (user != null)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.8), width: 1.5),
                ),
                child: Row(children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundImage: user.photoURL != null
                        ? NetworkImage(user.photoURL!)
                        : null,
                    backgroundColor: const Color(0xFFE8904A),
                    child: user.photoURL == null
                        ? const Icon(Icons.person_rounded,
                            color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.displayName ?? '',
                            style: GoogleFonts.cairo(
                                fontWeight: FontWeight.w700, fontSize: 14)),
                        Text(user.email ?? '',
                            style: GoogleFonts.cairo(
                                fontSize: 12, color: Colors.black54)),
                      ],
                    ),
                  ),
                  Text('${_files.length} ${S.filesUnit}',
                      style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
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
      ),
    );
  }

  Widget _buildFileItem(Reference ref) {
    final name = ref.name;
    final isPdf = name.toLowerCase().endsWith('.pdf');
    final isImage = RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false)
        .hasMatch(name);

    IconData icon;
    Color iconColor;
    Color iconBg;
    if (isPdf) {
      icon = Icons.picture_as_pdf_rounded;
      iconColor = Colors.red.shade600;
      iconBg = Colors.red.withValues(alpha: 0.12);
    } else if (isImage) {
      icon = Icons.image_rounded;
      iconColor = Colors.purple.shade600;
      iconBg = Colors.purple.withValues(alpha: 0.12);
    } else {
      icon = Icons.insert_drive_file_rounded;
      iconColor = Colors.blue.shade600;
      iconBg = Colors.blue.withValues(alpha: 0.12);
    }

    return Container(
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
          decoration:
              BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(name,
            style: GoogleFonts.cairo(
                fontWeight: FontWeight.w600, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon:
                  const Icon(Icons.download_rounded, color: Color(0xFF4A90D9)),
              tooltip: S.downloadFile,
              onPressed: () => _download(ref),
            ),
            IconButton(
              icon: Icon(Icons.delete_rounded, color: Colors.red.shade300),
              tooltip: S.delete,
              onPressed: () => _delete(ref),
            ),
          ],
        ),
      ),
    );
  }
}
